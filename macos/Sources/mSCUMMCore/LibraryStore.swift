import AppKit
import Foundation
import Observation

@MainActor
@Observable
public final class LibraryStore {
    public static let shared = LibraryStore()

    public var games: [ScummGame] = []
    public var savesByTarget: [String: [GameSaveSlot]] = [:]
    public var metadata = AppMetadataFile()

    public var sidebarFilter: SidebarFilter = .all
    public var engineFilter: EngineCategory? = nil
    public var viewMode: LibraryViewMode = .list
    public var sortMode: LibrarySortMode = .recent
    public var searchText: String = ""
    public var selectedTarget: String? = nil

    public var runningTarget: String? = nil
    public var errorMessage: String? = nil
    public var statusNotice: String? = nil
    public var isAutoDetecting: Bool = false

    // Scan sheet state
    public var isScanSheetPresented: Bool = false
    public var isScanning: Bool = false
    public var scanFolder: URL? = nil
    public var detectedGames: [DetectedGame] = []
    public var selectedDetectedIDs: Set<String> = []
    public var scanError: String? = nil

    // Options sheet state
    public var optionsGameTarget: String? = nil

    private var iniDoc = ScummIniDocument()
    private let runner = ScummEngineRunner()

    public var engineAvailable: Bool {
        Paths.engineExecutable != nil
    }

    public var savesURL: URL {
        if let custom = metadata.savesDir, !custom.isEmpty {
            return URL(fileURLWithPath: custom, isDirectory: true)
        }
        return Paths.defaultSavesDir
    }

    public var gamesFolderDisplay: String {
        guard let dir = metadata.gamesDir, !dir.isEmpty else {
            return L10n.shared.t("sidebar.folder_unset")
        }
        return Paths.abbreviateHome(dir)
    }

    public var selectedGame: ScummGame? {
        if let t = selectedTarget, let g = games.first(where: { $0.target == t }) { return g }
        return filteredGames.first
    }

    public var filteredGames: [ScummGame] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var list = games.filter { g in
            let meta = metadata.perGame[g.target]
            if sidebarFilter == .favorites && !(meta?.isFavorite ?? false) { return false }
            if sidebarFilter == .recent && meta?.lastPlayedAt == nil { return false }
            if let eng = engineFilter, g.category != eng { return false }
            if !q.isEmpty {
                let hay = "\(g.title) \(g.engineID) \(g.gameID) \(g.platform)".lowercased()
                if !hay.contains(q) { return false }
            }
            return true
        }
        switch sortMode {
        case .recent:
            list.sort { a, b in
                let da = metadata.perGame[a.target]?.lastPlayedAt ?? .distantPast
                let db = metadata.perGame[b.target]?.lastPlayedAt ?? .distantPast
                if da != db { return da > db }
                return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
            }
        case .alpha:
            list.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .engine:
            list.sort {
                if $0.category.rawValue != $1.category.rawValue {
                    return $0.category.rawValue < $1.category.rawValue
                }
                return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }
        }
        return list
    }

    public var favoritesCount: Int {
        games.filter { metadata.perGame[$0.target]?.isFavorite == true }.count
    }

    public var recentCount: Int {
        games.filter { metadata.perGame[$0.target]?.lastPlayedAt != nil }.count
    }

    private init() {
        load()
    }

    public func load() {
        let fm = FileManager.default
        if fm.fileExists(atPath: Paths.metadataFile.path) {
            if let data = try? Data(contentsOf: Paths.metadataFile),
               let decoded = try? JSONDecoder().decode(AppMetadataFile.self, from: data) {
                metadata = decoded
            } else {
                quarantine(Paths.metadataFile)
            }
        }
        if let text = try? String(contentsOf: Paths.iniFile, encoding: .utf8) {
            iniDoc = ScummIniDocument.parse(text)
            games = uniqueGames(iniDoc.games())
        } else {
            if fm.fileExists(atPath: Paths.iniFile.path) { quarantine(Paths.iniFile) }
            iniDoc = ScummIniDocument()
            games = []
            syncGlobalsToIni()
            persistIni()
        }
        FRD.applyAppearance(metadata.theme)
        refreshAllSaves()
        if selectedTarget == nil {
            selectedTarget = filteredGames.first?.target
        }
    }

    /// Charge des données de démonstration en mémoire uniquement si lancé avec `--demo` (pour captures comparatives).
    public func loadDemoFixturesIfRequested() {
        guard CommandLine.arguments.contains("--demo") else { return }
        let now = Date()
        let fixtures: [(String, String, String, String, String, String, Int, Bool, Int)] = [
            ("monkey1", "scumm", "monkey", "The Secret of Monkey Island", "~/Jeux/ScummVM/monkey1-fr", "FR", 51600, true, 3),
            ("tentacle", "scumm", "tentacle", "Day of the Tentacle", "~/Jeux/ScummVM/dott-fr", "FR", 31500, true, 2),
            ("sword1", "sword1", "sword1", "Les Chevaliers de Baphomet", "~/Jeux/ScummVM/sword1-fr", "FR", 40200, true, 2),
            ("grim", "grim", "grim", "Grim Fandango", "~/Jeux/ScummVM/grim-fr", "FR", 19800, false, 2),
            ("ft", "scumm", "ft", "Full Throttle", "~/Jeux/ScummVM/fullthrottle-fr", "FR", 11700, false, 1),
            ("gk1", "sci", "gk1", "Gabriel Knight: Sins of the Fathers", "~/Jeux/ScummVM/gk1-cd", "EN", 7500, false, 1),
            ("myst", "mohawk", "myst", "Myst: Masterpiece Edition", "~/Jeux/ScummVM/myst-me-fr", "FR", 2400, false, 1),
        ]
        games = fixtures.map { f in
            ScummGame(target: f.0, engineID: f.1, gameID: f.2, title: f.3, path: f.4, language: f.5, platform: "dos", extra: f.0 == "monkey1" ? "CD Talkie" : "")
        }
        metadata.gamesDir = "~/Jeux/ScummVM"
        for (idx, f) in fixtures.enumerated() {
            metadata.perGame[f.0] = GameMetadata(
                isFavorite: f.7,
                playtimeSeconds: f.6,
                lastPlayedAt: idx < 4 ? now.addingTimeInterval(Double(-idx * 86400)) : nil
            )
            if f.0 == "monkey1" {
                savesByTarget[f.0] = [
                    GameSaveSlot(slot: 3, name: "Île de Mêlée — Scumm Bar", date: now.addingTimeInterval(-3600 * 6), fileURL: URL(fileURLWithPath: "/tmp/monkey1.s03")),
                    GameSaveSlot(slot: 2, name: "Manoir du gouverneur", date: now.addingTimeInterval(-86400 * 2), fileURL: URL(fileURLWithPath: "/tmp/monkey1.s02")),
                    GameSaveSlot(slot: 1, name: "Entrée du village", date: now.addingTimeInterval(-86400 * 4), fileURL: URL(fileURLWithPath: "/tmp/monkey1.s01")),
                ]
            } else {
                savesByTarget[f.0] = (1...f.8).reversed().map { s in
                    GameSaveSlot(slot: s, name: "Slot \(s)", date: now.addingTimeInterval(Double(-s * 86400)), fileURL: URL(fileURLWithPath: "/tmp/\(f.0).s0\(s)"))
                }
            }
        }
        selectedTarget = "monkey1"
    }

    public func refreshAllSaves() {
        var map: [String: [GameSaveSlot]] = [:]
        for g in games {
            map[g.target] = SaveScanner.scan(for: g.target, in: savesURL)
        }
        savesByTarget = map
    }

    public func isFavorite(_ target: String) -> Bool {
        metadata.perGame[target]?.isFavorite ?? false
    }

    public func toggleFavorite(_ target: String) {
        var m = metadata.perGame[target] ?? GameMetadata()
        m.isFavorite.toggle()
        metadata.perGame[target] = m
        persistMetadata()
    }

    public func formattedPlaytime(_ target: String) -> String {
        let secs = metadata.perGame[target]?.playtimeSeconds ?? 0
        guard secs >= 60 else { return L10n.shared.t("library.playtime.new") }
        let h = secs / 3600
        let m = (secs % 3600) / 60
        return "\(h) h " + String(format: "%02d", m)
    }

    public func setTheme(_ mode: ThemeMode) {
        metadata.theme = mode
        FRD.applyAppearance(mode)
        persistMetadata()
    }

    public func updateGlobalSettings() {
        syncGlobalsToIni()
        persistIni()
        persistMetadata()
    }

    public func chooseGamesFolderAndScan() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = L10n.shared.t("settings.choose")
        if let current = metadata.gamesDir {
            panel.directoryURL = URL(fileURLWithPath: current)
        }
        if panel.runModal() == .OK, let url = panel.url {
            metadata.gamesDir = url.path
            persistMetadata()
            Task { await self.autoScanAndConfigureFolder(url, notifyIfEmpty: true) }
        }
    }

    public func openScanSheet(folder: URL? = nil) {
        let targetDir: URL?
        if let folder {
            targetDir = folder
        } else if let dir = metadata.gamesDir, !dir.isEmpty {
            targetDir = URL(fileURLWithPath: dir)
        } else {
            targetDir = nil
        }
        scanFolder = targetDir
        detectedGames = []
        selectedDetectedIDs = []
        scanError = nil
        isScanSheetPresented = true
        if let dir = targetDir {
            Task { await runDetection(in: dir) }
        }
    }

    public func runDetection(in folder: URL) async {
        scanFolder = folder
        isScanning = true
        scanError = nil
        removeMissingGames(in: folder)
        let existing = Set(games.map { URL(fileURLWithPath: $0.path).standardizedFileURL.path })
        do {
            let found = try await GameDetector.detect(in: folder, existingPaths: existing)
            detectedGames = found
            selectedDetectedIDs = Set(found.filter { !$0.alreadyInLibrary }.map(\.id))
        } catch {
            scanError = L10n.shared.f("scan.error.engine", error.localizedDescription)
        }
        isScanning = false
    }

    private func mt32RomDir() -> URL? {
        let fm = FileManager.default
        var candidates: [URL] = []
        if let appSup = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            candidates.append(appSup.appendingPathComponent("mSCUMM/ROMs"))
            candidates.append(appSup.appendingPathComponent("ScummVM"))
        }
        if let dir = metadata.gamesDir, !dir.isEmpty {
            let u = URL(fileURLWithPath: dir)
            candidates.append(u.appendingPathComponent("_roms"))
            candidates.append(u)
        }
        for dir in candidates {
            let mt32 = fm.fileExists(atPath: dir.appendingPathComponent("MT32_CONTROL.ROM").path)
                && fm.fileExists(atPath: dir.appendingPathComponent("MT32_PCM.ROM").path)
            let cm32 = fm.fileExists(atPath: dir.appendingPathComponent("CM32L_CONTROL.ROM").path)
                && fm.fileExists(atPath: dir.appendingPathComponent("CM32L_PCM.ROM").path)
            if mt32 || cm32 { return dir }
        }
        return nil
    }

    private func sanitizeMt32Override(_ overrides: GameOverrides) -> GameOverrides {
        guard overrides.musicDriver == "mt32", mt32RomDir() == nil else { return overrides }
        var copy = overrides
        copy.musicDriver = "auto"
        return copy
    }

    public func commitSelectedDetectedGames() {
        let chosen = detectedGames.filter { selectedDetectedIDs.contains($0.id) && !$0.alreadyInLibrary }
        let db = OptimalConfigDatabase.shared
        for item in chosen {
            let target = iniDoc.uniqueTarget(base: item.gameID)
            let overrides: GameOverrides
            if metadata.autoConfigureOnDetect {
                let match = db.resolve(engineID: item.engineID, gameID: item.gameID)
                overrides = sanitizeMt32Override(match.profile.toOverrides(profileVersion: match.databaseVersion))
            } else {
                overrides = GameOverrides()
            }
            let game = ScummGame(
                target: target,
                engineID: item.engineID,
                gameID: item.gameID,
                title: item.title,
                path: item.path,
                language: item.language,
                platform: item.platform,
                extra: item.extra,
                overrides: overrides
            )
            iniDoc.upsert(game: game)
            games.append(game)
            selectedTarget = target
        }
        if !chosen.isEmpty {
            persistIni()
            refreshAllSaves()
        }
        isScanSheetPresented = false
    }

    /// Auto-détection silencieuse du dossier local + configuration automatique depuis la base optimale.
    public func autoDetectAndConfigureLibrary() async {
        guard let dirPath = metadata.gamesDir, !dirPath.isEmpty else { return }
        await autoScanAndConfigureFolder(URL(fileURLWithPath: dirPath), notifyIfEmpty: false)
    }

    /// Scanne récursivement un dossier sélectionné, ajoute chaque jeu détecté et applique sa configuration optimale.
    public func autoScanAndConfigureFolder(_ folder: URL, notifyIfEmpty: Bool = true) async {
        guard !isAutoDetecting,
              FileManager.default.fileExists(atPath: folder.path),
              engineAvailable else { return }
        isAutoDetecting = true
        defer { isAutoDetecting = false }

        removeMissingGames(in: folder)
        let existing = Set(games.map { URL(fileURLWithPath: $0.path).standardizedFileURL.path })
        guard let found = try? await GameDetector.detect(in: folder, existingPaths: existing) else {
            return
        }
        let db = OptimalConfigDatabase.shared
        var addedCount = 0
        var firstAddedTarget: String?
        for item in found where !item.alreadyInLibrary {
            let target = iniDoc.uniqueTarget(base: item.gameID)
            let match = db.resolve(engineID: item.engineID, gameID: item.gameID)
            let overrides = metadata.autoConfigureOnDetect
                ? sanitizeMt32Override(match.profile.toOverrides(profileVersion: match.databaseVersion))
                : GameOverrides()
            let game = ScummGame(
                target: target,
                engineID: item.engineID,
                gameID: item.gameID,
                title: item.title,
                path: item.path,
                language: item.language,
                platform: item.platform,
                extra: item.extra,
                overrides: overrides
            )
            iniDoc.upsert(game: game)
            games.append(game)
            if firstAddedTarget == nil { firstAddedTarget = target }
            addedCount += 1
        }
        if addedCount > 0 {
            if selectedTarget == nil { selectedTarget = firstAddedTarget ?? games.first?.target }
            persistIni()
            refreshAllSaves()
            statusNotice = L10n.shared.f("autoconfig.added_notice", addedCount)
        } else if notifyIfEmpty {
            statusNotice = L10n.shared.t("autoconfig.none_new")
        }
    }

    /// Applique la configuration optimale de la base à un jeu précis.
    public func applyOptimalConfig(for target: String) {
        guard let idx = games.firstIndex(where: { $0.target == target }) else { return }
        let g = games[idx]
        let match = OptimalConfigDatabase.shared.resolve(engineID: g.engineID, gameID: g.gameID)
        games[idx].overrides = sanitizeMt32Override(match.profile.toOverrides(profileVersion: match.databaseVersion))
        iniDoc.upsert(game: games[idx])
        persistIni()
        statusNotice = L10n.shared.f("autoconfig.applied_one", g.title)
    }

    /// Applique la configuration optimale à toute la bibliothèque.
    @discardableResult
    public func applyOptimalConfigToAll() -> Int {
        let db = OptimalConfigDatabase.shared
        for idx in games.indices {
            let g = games[idx]
            let match = db.resolve(engineID: g.engineID, gameID: g.gameID)
            games[idx].overrides = sanitizeMt32Override(match.profile.toOverrides(profileVersion: match.databaseVersion))
            iniDoc.upsert(game: games[idx])
        }
        if !games.isEmpty {
            persistIni()
            statusNotice = L10n.shared.f("autoconfig.applied_all", games.count)
        }
        return games.count
    }

    /// Interroge la base distante puis réapplique les profils aux jeux auto-configurés.
    public func updateOptimalDatabaseAndRefresh() async {
        await OptimalConfigDatabase.shared.updateFromRemote()
        if case .updated = OptimalConfigDatabase.shared.syncState {
            for idx in games.indices where games[idx].overrides.autoConfigured == true {
                let g = games[idx]
                let match = OptimalConfigDatabase.shared.resolve(engineID: g.engineID, gameID: g.gameID)
                games[idx].overrides = match.profile.toOverrides(profileVersion: match.databaseVersion)
                iniDoc.upsert(game: games[idx])
            }
            persistIni()
        }
    }

    public func discoverMultiCdPaths(for gameDirPath: String) -> [String] {
        let fm = FileManager.default
        let url = URL(fileURLWithPath: gameDirPath)
        var roots = [url]
        let nameLower = url.lastPathComponent.lowercased()
        if nameLower.hasPrefix("cd1") || nameLower.hasPrefix("disc1") {
            roots.append(url.deletingLastPathComponent())
        }
        var found: [URL] = []
        for root in roots {
            guard let items = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else {
                continue
            }
            for item in items {
                let lower = item.lastPathComponent.lowercased()
                let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if (isDir && (lower.hasPrefix("cd") || lower.hasPrefix("disc"))) ||
                    (!isDir && (lower.hasSuffix(".iso") || lower.hasSuffix(".bin"))) {
                    if !found.contains(item) { found.append(item) }
                }
            }
        }
        return found
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .map(\.path)
    }

    public func updateOverrides(for target: String, overrides: GameOverrides) {
        guard let idx = games.firstIndex(where: { $0.target == target }) else { return }
        games[idx].overrides = overrides
        iniDoc.upsert(game: games[idx])
        persistIni()
    }

    /// La variante déjà jouée l'emporte : ses sauvegardes portent son nom de cible.
    private func uniqueGames(_ all: [ScummGame]) -> [ScummGame] {
        GameVariants.unique(
            all,
            key: { GameVariants.key(path: $0.path, engineID: $0.engineID, gameID: $0.gameID) },
            rank: { (self.metadata.perGame[$0.target]?.lastPlayedAt?.timeIntervalSince1970 ?? 0,
                     GameVariants.score(language: $0.language, platform: $0.platform, gameID: $0.gameID)) }
        )
    }

    public func removeGame(_ target: String) {
        // Retire aussi les variantes masquées, sinon l'une d'elles réapparaîtrait.
        var targets = [target]
        if let game = games.first(where: { $0.target == target }) {
            let k = GameVariants.key(path: game.path, engineID: game.engineID, gameID: game.gameID)
            targets += iniDoc.games()
                .filter { $0.target != target && GameVariants.key(path: $0.path, engineID: $0.engineID, gameID: $0.gameID) == k }
                .map(\.target)
        }
        games.removeAll { $0.target == target }
        for t in targets {
            iniDoc.remove(target: t)
            metadata.perGame.removeValue(forKey: t)
        }
        if selectedTarget == target {
            selectedTarget = filteredGames.first?.target
        }
        persistIni()
        persistMetadata()
    }

    /// Retire les jeux dont le dossier a disparu de `folder`. Rien n'est retiré si ce dossier
    /// est illisible (disque débranché, accès refusé).
    func removeMissingGames(in folder: URL) {
        let fm = FileManager.default
        guard let content = try? fm.contentsOfDirectory(atPath: folder.path), !content.isEmpty else { return }
        let root = folder.standardizedFileURL.path + "/"
        for game in games {
            let path = URL(fileURLWithPath: game.path).standardizedFileURL.path
            if path.hasPrefix(root), !fm.fileExists(atPath: path) {
                removeGame(game.target)
            }
        }
    }

    public func launch(_ game: ScummGame, saveSlot: Int? = nil) {
        guard runningTarget == nil else { return }
        syncGlobalsToIni()
        iniDoc.upsert(game: game)
        persistIni()

        runningTarget = game.target
        let target = game.target
        do {
            _ = try runner.launch(game: game, iniFile: Paths.iniFile, savesDir: savesURL, saveSlot: saveSlot, romDir: mt32RomDir()) { elapsed in
                Task { @MainActor in
                    var m = self.metadata.perGame[target] ?? GameMetadata()
                    m.playtimeSeconds += max(0, Int(elapsed))
                    m.lastPlayedAt = Date()
                    self.metadata.perGame[target] = m
                    self.runningTarget = nil
                    // Le moteur réécrit l'ini à sa sortie : on le relit pour ne pas l'écraser au prochain réglage.
                    if let text = try? String(contentsOf: Paths.iniFile, encoding: .utf8) {
                        self.iniDoc = ScummIniDocument.parse(text)
                        self.games = self.uniqueGames(self.iniDoc.games())
                    }
                    self.persistMetadata()
                    self.refreshAllSaves()
                }
            }
        } catch {
            runningTarget = nil
            errorMessage = L10n.shared.f("error.launch_failed", game.title)
        }
    }

    private func syncGlobalsToIni() {
        iniDoc.setGlobal("versioninfo", value: "2026.4.0")
        iniDoc.setGlobal("savepath", value: savesURL.path)
        iniDoc.setGlobal("gfx_mode", value: metadata.defaultGfxMode)
        iniDoc.setGlobal("filtering", value: metadata.defaultFiltering ? "true" : "false")
        iniDoc.setGlobal("shader", value: metadata.defaultCRT ? "crt/crt-lottes.glslp" : "")
        iniDoc.setGlobal("mscumm_render_mode", value: metadata.defaultRenderMode)
        iniDoc.setGlobal("aspect_ratio", value: metadata.defaultAspectRatio ? "true" : "false")
        iniDoc.setGlobal("fullscreen", value: metadata.defaultFullscreen ? "true" : "false")
        iniDoc.setGlobal("music_driver", value: metadata.defaultMusicDriver)
        iniDoc.setGlobal("soundfont", value: metadata.defaultSoundFont)
        iniDoc.setGlobal("subtitles", value: metadata.defaultSubtitles ? "true" : "false")
        iniDoc.setGlobal("speech_mute", value: metadata.defaultSpeechMute ? "true" : "false")
        let translator = metadata.translatesLive ? Paths.engineDataDir?.appendingPathComponent("mt").path : nil
        iniDoc.setGlobal("mscumm_mt_dir", value: translator ?? "")
        iniDoc.setGlobal("mscumm_mouse_f5", value: metadata.buttonF5)
        iniDoc.setGlobal("mscumm_mouse_panel", value: metadata.buttonPanel)
        iniDoc.setGlobal("mscumm_ui_lang", value: L10n.shared.activeCode)
        iniDoc.setGlobal("original_gui", value: "false")
        iniDoc.setGlobal("originalsaveload", value: "false")
        if let romDir = mt32RomDir() {
            iniDoc.setGlobal("extrapath", value: romDir.path)
        }
    }

    /// Garde une copie d'un fichier illisible avant de repartir d'un fichier neuf (jamais d'écrasement silencieux).
    private func quarantine(_ url: URL) {
        let stamp = Int(Date().timeIntervalSince1970)
        let copy = url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".corrupt-\(stamp)")
        try? FileManager.default.copyItem(at: url, to: copy)
    }

    private func persistIni() {
        try? iniDoc.serialize().write(to: Paths.iniFile, atomically: true, encoding: .utf8)
    }

    private func persistMetadata() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(metadata) {
            try? data.write(to: Paths.metadataFile, options: .atomic)
        }
    }
}
