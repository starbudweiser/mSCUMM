import Foundation

/// Lecteur/éditeur du fichier INI compatible ScummVM (`mscumm.ini`).
public struct ScummIniDocument: Sendable {
    public var sectionOrder: [String]
    public var sections: [String: [String: String]]

    public init(sectionOrder: [String] = ["scummvm"], sections: [String: [String: String]] = ["scummvm": [:]]) {
        self.sectionOrder = sectionOrder
        self.sections = sections
    }

    public static func parse(_ text: String) -> ScummIniDocument {
        var order: [String] = []
        var map: [String: [String: String]] = [:]
        var current = ""

        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix(";") { continue }
            if line.hasPrefix("[") && line.hasSuffix("]") {
                current = String(line.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
                if !order.contains(current) { order.append(current) }
                if map[current] == nil { map[current] = [:] }
            } else if !current.isEmpty, let eq = line.firstIndex(of: "=") {
                let key = line[..<eq].trimmingCharacters(in: .whitespaces)
                let val = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
                if !key.isEmpty {
                    map[current, default: [:]][key] = val
                }
            }
        }
        if !order.contains("scummvm") {
            order.insert("scummvm", at: 0)
            map["scummvm"] = map["scummvm"] ?? [:]
        }
        return ScummIniDocument(sectionOrder: order, sections: map)
    }

    /// Une valeur ne peut jamais ouvrir une nouvelle ligne ni une nouvelle section dans l'ini.
    private static func clean(_ t: String) -> String {
        t.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\r", with: " ")
    }

    public func serialize() -> String {
        var lines: [String] = []
        for sec in sectionOrder {
            guard let kv = sections[sec] else { continue }
            lines.append("[\(Self.clean(sec))]")
            for key in kv.keys.sorted() {
                if let val = kv[key], !val.isEmpty {
                    lines.append("\(Self.clean(key))=\(Self.clean(val))")
                }
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    public mutating func setGlobal(_ key: String, value: String) {
        if !sectionOrder.contains("scummvm") { sectionOrder.insert("scummvm", at: 0) }
        sections["scummvm", default: [:]][key] = value
    }

    public func games() -> [ScummGame] {
        var result: [ScummGame] = []
        for sec in sectionOrder where sec != "scummvm" && sec != "cloud" {
            guard let kv = sections[sec], let path = kv["path"], !path.isEmpty else { continue }
            let engineID = kv["engineid"] ?? kv["gameid"] ?? "scumm"
            let gameID = kv["gameid"] ?? sec
            let title = kv["description"] ?? sec
            let lang = (kv["language"] ?? "en").uppercased()
            let platform = kv["platform"] ?? "pc"
            let extra = kv["extra"] ?? ""
            let menuKey: String? = engineID.lowercased() == "scumm" ? "original_gui"
                : (["sci", "agi", "sherlock", "groovie", "dreamweb", "neverhood", "drascula", "nancy", "trecision", "toltecs", "cine", "ultima", "zvision", "tot", "waynesworld"].contains(engineID.lowercased()) ? "originalsaveload" : nil)
            let overrides = GameOverrides(
                gfxMode: kv["gfx_mode"],
                stretchMode: kv["stretch_mode"],
                filtering: kv["filtering"].map { $0 == "true" },
                shader: kv["shader"],
                scaler: kv["scaler"],
                scaleFactor: kv["scale_factor"].flatMap(Int.init),
                renderMode: kv["mscumm_render_mode"],
                aspectRatio: kv["aspect_ratio"].map { $0 == "true" },
                fullscreen: kv["fullscreen"].map { $0 == "true" },
                musicDriver: kv["music_driver"],
                subtitles: kv["subtitles"].map { $0 == "true" },
                speechMute: kv["speech_mute"].map { $0 == "true" },
                talkspeed: kv["talkspeed"].flatMap(Int.init),
                enableGS: kv["enable_gs"].map { $0 == "true" },
                autoConfigured: kv["mscumm_autoconfig"].map { $0 == "true" },
                profileVersion: kv["mscumm_profile_ver"].flatMap(Int.init),
                cdPaths: kv["cd_paths"].map { $0.split(separator: "|").map(String.init).filter { !$0.isEmpty } },
                originalGui: menuKey.flatMap { kv[$0] }.map { $0 == "true" }
            )
            result.append(ScummGame(
                target: sec,
                engineID: engineID,
                gameID: gameID,
                title: title,
                path: path,
                language: lang,
                platform: platform,
                extra: extra,
                overrides: overrides
            ))
        }
        return result
    }

    public mutating func upsert(game: ScummGame) {
        if !sectionOrder.contains(game.target) {
            sectionOrder.append(game.target)
        }
        var kv = sections[game.target] ?? [:]
        kv["engineid"] = game.engineID
        kv["gameid"] = game.gameID
        kv["description"] = game.title
        kv["path"] = game.path
        kv["language"] = game.language.lowercased()
        kv["platform"] = game.platform
        if !game.extra.isEmpty { kv["extra"] = game.extra } else { kv.removeValue(forKey: "extra") }

        func setOpt(_ key: String, _ val: String?) {
            if let val, !val.isEmpty { kv[key] = val } else { kv.removeValue(forKey: key) }
        }
        func setBool(_ key: String, _ val: Bool?) {
            if let val { kv[key] = val ? "true" : "false" } else { kv.removeValue(forKey: key) }
        }

        setOpt("gfx_mode", game.overrides.gfxMode)
        setOpt("stretch_mode", game.overrides.stretchMode)
        setBool("filtering", game.overrides.filtering)
        setOpt("shader", game.overrides.shader)
        setOpt("scaler", game.overrides.scaler)
        setOpt("scale_factor", game.overrides.scaleFactor.map(String.init))
        setOpt("mscumm_render_mode", game.overrides.renderMode)
        setBool("aspect_ratio", game.overrides.aspectRatio)
        setBool("fullscreen", game.overrides.fullscreen)
        setOpt("music_driver", game.overrides.musicDriver)
        setBool("subtitles", game.overrides.subtitles)
        setBool("speech_mute", game.overrides.speechMute)
        setOpt("talkspeed", game.overrides.talkspeed.map(String.init))
        setBool("enable_gs", game.overrides.enableGS)
        setBool("mscumm_autoconfig", game.overrides.autoConfigured)
        setOpt("mscumm_profile_ver", game.overrides.profileVersion.map(String.init))
        let joinedCd = game.overrides.cdPaths?.filter { !$0.isEmpty }.joined(separator: "|")
        setOpt("cd_paths", joinedCd)
        if let menuKey = game.gameMenuConfigKey {
            setBool(menuKey, game.overrides.originalGui ?? false)
        }

        sections[game.target] = kv
    }

    public mutating func remove(target: String) {
        sectionOrder.removeAll { $0 == target }
        sections.removeValue(forKey: target)
    }

    public func uniqueTarget(base: String) -> String {
        let clean = base.lowercased()
            .replacingOccurrences(of: "[^a-z0-9_-]", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let root = clean.isEmpty ? "game" : clean
        if sections[root] == nil { return root }
        var idx = 1
        while sections["\(root)-\(idx)"] != nil { idx += 1 }
        return "\(root)-\(idx)"
    }
}
