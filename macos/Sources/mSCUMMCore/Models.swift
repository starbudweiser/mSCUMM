import Foundation

public enum EngineCategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case scumm = "SCUMM"
    case sci = "SCI"
    case revolution = "Revolution"
    case grim = "Grim"
    case mohawk = "Mohawk"
    case other = "Autres"

    public var id: String { rawValue }

    /// Display name: engine names are proper nouns, only "other" is translated.
    @MainActor public func label(_ l10n: L10n) -> String {
        self == .other ? l10n.t("sidebar.engine.other") : rawValue
    }

    public var pastel: FRD.Pastel {
        switch self {
        case .scumm: return .cyan
        case .sci: return .mint
        case .revolution: return .lavender
        case .grim: return .peach
        case .mohawk: return .lilac
        case .other: return .coral
        }
    }

    public static func from(engineID: String) -> EngineCategory {
        let id = engineID.lowercased()
        if id == "scumm" || id.hasPrefix("scumm:") { return .scumm }
        if id == "sci" || id == "agi" || id.hasPrefix("sci:") { return .sci }
        if id == "sword1" || id == "sword2" || id == "sword25" || id == "sky" || id == "lure" { return .revolution }
        if id == "grim" || id == "myst3" || id == "stark" || id == "twine" { return .grim }
        if id == "mohawk" { return .mohawk }
        return .other
    }
}

public enum SidebarFilter: String, CaseIterable, Sendable {
    case all, favorites, recent
}

public enum LibraryViewMode: String, CaseIterable, Sendable {
    case list, grid
}

public enum LibrarySortMode: String, CaseIterable, Sendable {
    case recent, alpha, engine

    public var next: LibrarySortMode {
        switch self {
        case .recent: return .alpha
        case .alpha: return .engine
        case .engine: return .recent
        }
    }
}

public struct GameSaveSlot: Identifiable, Hashable, Sendable {
    public let slot: Int
    public let name: String
    public let date: Date
    public let fileURL: URL

    public var id: String { "\(slot)-\(fileURL.lastPathComponent)" }

    public init(slot: Int, name: String, date: Date, fileURL: URL) {
        self.slot = slot
        self.name = name
        self.date = date
        self.fileURL = fileURL
    }
}

public struct GameOverrides: Codable, Hashable, Sendable {
    public var gfxMode: String?       // "opengl", "surfacesdl"
    public var stretchMode: String?   // "pixel-perfect", "fit", "center"
    public var filtering: Bool?       // false = pixels nets, true = bilinéaire
    public var shader: String?        // "", "crt/crt-lottes.glslp", "xbrz/xbrz-freescale.glslp", etc.
    public var scaler: String?        // "normal", "hq", "advmame", "supereagle", "sai", "supersai", "tv", "dotmatrix"
    public var scaleFactor: Int?      // 1, 2, 3
    public var renderMode: String?    // "classic", "gouache", "hd2d", "gouache_hd2d"
    public var aspectRatio: Bool?
    public var fullscreen: Bool?
    public var musicDriver: String?   // "auto", "mt32", "fluidsynth", "adlib"
    public var subtitles: Bool?
    public var speechMute: Bool?
    public var talkspeed: Int?
    public var enableGS: Bool?
    public var autoConfigured: Bool?
    public var profileVersion: Int?
    public var cdPaths: [String]?
    public var originalGui: Bool?

    public init(
        gfxMode: String? = nil,
        stretchMode: String? = nil,
        filtering: Bool? = nil,
        shader: String? = nil,
        scaler: String? = nil,
        scaleFactor: Int? = nil,
        renderMode: String? = nil,
        aspectRatio: Bool? = nil,
        fullscreen: Bool? = nil,
        musicDriver: String? = nil,
        subtitles: Bool? = nil,
        speechMute: Bool? = nil,
        talkspeed: Int? = nil,
        enableGS: Bool? = nil,
        autoConfigured: Bool? = nil,
        profileVersion: Int? = nil,
        cdPaths: [String]? = nil,
        originalGui: Bool? = nil
    ) {
        self.gfxMode = gfxMode
        self.stretchMode = stretchMode
        self.filtering = filtering
        self.shader = shader
        self.scaler = scaler
        self.scaleFactor = scaleFactor
        self.renderMode = renderMode
        self.aspectRatio = aspectRatio
        self.fullscreen = fullscreen
        self.musicDriver = musicDriver
        self.subtitles = subtitles
        self.speechMute = speechMute
        self.talkspeed = talkspeed
        self.enableGS = enableGS
        self.autoConfigured = autoConfigured
        self.profileVersion = profileVersion
        self.cdPaths = cdPaths
        self.originalGui = originalGui
    }
}

public struct ScummGame: Identifiable, Hashable, Sendable {
    public let target: String
    public var engineID: String
    public var gameID: String
    public var title: String
    public var path: String
    public var language: String
    public var platform: String
    public var extra: String
    public var overrides: GameOverrides

    public var id: String { target }

    public var category: EngineCategory {
        EngineCategory.from(engineID: engineID)
    }

    public var gameMenuConfigKey: String? {
        let lower = engineID.lowercased()
        if lower == "scumm" { return "original_gui" }
        let saveLoadEngines: Set<String> = [
            "sci", "agi", "sherlock", "groovie", "dreamweb", "neverhood",
            "drascula", "nancy", "trecision", "toltecs", "cine", "ultima",
            "zvision", "tot", "waynesworld"
        ]
        return saveLoadEngines.contains(lower) ? "originalsaveload" : nil
    }

    public var monogram: String {
        let stop: Set<String> = ["the", "of", "and", "le", "la", "les", "de", "du", "des", "a", "an"]
        let words = title
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        let significant = words.filter { !stop.contains($0.lowercased()) }
        let pick = significant.count >= 2 ? significant : words
        if pick.count >= 2 {
            return String(pick[0].prefix(1) + pick[1].prefix(1)).uppercased()
        }
        return String(title.prefix(2)).uppercased()
    }

    public var engineDisplay: String {
        if !extra.isEmpty {
            return "\(engineID.uppercased()) (\(extra))"
        }
        return engineID.uppercased()
    }

    public init(
        target: String,
        engineID: String,
        gameID: String,
        title: String,
        path: String,
        language: String = "en",
        platform: String = "pc",
        extra: String = "",
        overrides: GameOverrides = GameOverrides()
    ) {
        self.target = target
        self.engineID = engineID
        self.gameID = gameID
        self.title = title
        self.path = path
        self.language = language
        self.platform = platform
        self.extra = extra
        self.overrides = overrides
    }
}

public struct DetectedGame: Identifiable, Hashable, Sendable {
    public let id: String
    public let engineID: String
    public let gameID: String
    public let title: String
    public let path: String
    public let language: String
    public let platform: String
    public let extra: String
    public var alreadyInLibrary: Bool

    public var category: EngineCategory {
        EngineCategory.from(engineID: engineID)
    }

    public var gameMenuConfigKey: String? {
        let lower = engineID.lowercased()
        if lower == "scumm" { return "original_gui" }
        let saveLoadEngines: Set<String> = [
            "sci", "agi", "sherlock", "groovie", "dreamweb", "neverhood",
            "drascula", "nancy", "trecision", "toltecs", "cine", "ultima",
            "zvision", "tot", "waynesworld"
        ]
        return saveLoadEngines.contains(lower) ? "originalsaveload" : nil
    }

    public init(
        engineID: String,
        gameID: String,
        title: String,
        path: String,
        language: String,
        platform: String,
        extra: String = "",
        alreadyInLibrary: Bool = false
    ) {
        self.id = "\(engineID):\(gameID)::\(path)"
        self.engineID = engineID
        self.gameID = gameID
        self.title = title
        self.path = path
        self.language = language
        self.platform = platform
        self.extra = extra
        self.alreadyInLibrary = alreadyInLibrary
    }
}

public struct GameMetadata: Codable, Hashable, Sendable {
    public var isFavorite: Bool = false
    public var playtimeSeconds: Int = 0
    public var lastPlayedAt: Date?

    public init(isFavorite: Bool = false, playtimeSeconds: Int = 0, lastPlayedAt: Date? = nil) {
        self.isFavorite = isFavorite
        self.playtimeSeconds = playtimeSeconds
        self.lastPlayedAt = lastPlayedAt
    }
}

public struct AppMetadataFile: Codable, Sendable {
    public var gamesDir: String?
    public var savesDir: String?
    public var theme: ThemeMode = .dark
    public var defaultGfxMode: String = "opengl"
    public var defaultFiltering: Bool = false
    public var defaultCRT: Bool = false
    public var defaultRenderMode: String = "classic"
    public var defaultAspectRatio: Bool = true
    public var defaultFullscreen: Bool = false
    public var defaultMusicDriver: String = "mt32"
    public var defaultSoundFont: String = ""
    public var defaultSubtitles: Bool = true
    public var defaultSpeechMute: Bool = false
    /// Traduction en direct des jeux en anglais ; absente : activée si le Mac est en français.
    public var liveTranslation: Bool?
    public var translatesLive: Bool { liveTranslation ?? (Locale.preferredLanguages.first?.hasPrefix("fr") ?? false) }
    /// Boutons de souris en jeu : "none", "middle", "x1" (précédent) ou "x2" (suivant).
    public var mouseF5: String?
    public var mousePanel: String?
    public var buttonF5: String { mouseF5 ?? "middle" }
    public var buttonPanel: String { mousePanel ?? "x1" }
    public var autoDetectOnLaunch: Bool = true
    public var autoConfigureOnDetect: Bool = true
    public var perGame: [String: GameMetadata] = [:]

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case gamesDir, savesDir, theme, defaultGfxMode, defaultFiltering, defaultCRT, defaultRenderMode,
             defaultAspectRatio, defaultFullscreen, defaultMusicDriver, defaultSoundFont, defaultSubtitles,
             defaultSpeechMute, liveTranslation, mouseF5, mousePanel, autoDetectOnLaunch,
             autoConfigureOnDetect, perGame
    }

    /// Tolérant : un champ absent (ancienne version) garde sa valeur par défaut au lieu de faire échouer tout le fichier.
    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        gamesDir = try c.decodeIfPresent(String.self, forKey: .gamesDir)
        savesDir = try c.decodeIfPresent(String.self, forKey: .savesDir)
        theme = try c.decodeIfPresent(ThemeMode.self, forKey: .theme) ?? theme
        defaultGfxMode = try c.decodeIfPresent(String.self, forKey: .defaultGfxMode) ?? defaultGfxMode
        defaultFiltering = try c.decodeIfPresent(Bool.self, forKey: .defaultFiltering) ?? defaultFiltering
        defaultCRT = try c.decodeIfPresent(Bool.self, forKey: .defaultCRT) ?? defaultCRT
        defaultRenderMode = try c.decodeIfPresent(String.self, forKey: .defaultRenderMode) ?? defaultRenderMode
        defaultAspectRatio = try c.decodeIfPresent(Bool.self, forKey: .defaultAspectRatio) ?? defaultAspectRatio
        defaultFullscreen = try c.decodeIfPresent(Bool.self, forKey: .defaultFullscreen) ?? defaultFullscreen
        defaultMusicDriver = try c.decodeIfPresent(String.self, forKey: .defaultMusicDriver) ?? defaultMusicDriver
        defaultSoundFont = try c.decodeIfPresent(String.self, forKey: .defaultSoundFont) ?? defaultSoundFont
        defaultSubtitles = try c.decodeIfPresent(Bool.self, forKey: .defaultSubtitles) ?? defaultSubtitles
        defaultSpeechMute = try c.decodeIfPresent(Bool.self, forKey: .defaultSpeechMute) ?? defaultSpeechMute
        liveTranslation = try c.decodeIfPresent(Bool.self, forKey: .liveTranslation)
        mouseF5 = try c.decodeIfPresent(String.self, forKey: .mouseF5)
        mousePanel = try c.decodeIfPresent(String.self, forKey: .mousePanel)
        autoDetectOnLaunch = try c.decodeIfPresent(Bool.self, forKey: .autoDetectOnLaunch) ?? autoDetectOnLaunch
        autoConfigureOnDetect = try c.decodeIfPresent(Bool.self, forKey: .autoConfigureOnDetect) ?? autoConfigureOnDetect
        perGame = try c.decodeIfPresent([String: GameMetadata].self, forKey: .perGame) ?? perGame
    }
}
