import Foundation

public enum GameDetectorError: LocalizedError {
    case engineNotFound
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .engineNotFound: return "mscumm-engine introuvable"
        case .failed(let msg): return msg
        }
    }
}

/// Exécute `mscumm-engine --detect --recursive --path=...` et parse les jeux reconnus.
public enum GameDetector {
    public static func detect(in folder: URL, existingPaths: Set<String> = []) async throws -> [DetectedGame] {
        guard let exe = Paths.engineExecutable else {
            throw GameDetectorError.engineNotFound
        }
        let output = try await runDetectProcess(executable: exe, folder: folder)
        return parseDetectOutput(output, existingPaths: existingPaths)
    }

    private static func runDetectProcess(executable: URL, folder: URL) async throws -> String {
        try await withCheckedThrowingContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                let p = Process()
                let outPipe = Pipe()
                let errPipe = Pipe()
                p.executableURL = executable
                var args = ["--detect", "--recursive", "--path=\(folder.path)"]
                if let dataDir = Paths.engineDataDir {
                    args.append("--extrapath=\(dataDir.path)")
                }
                p.arguments = args
                p.standardOutput = outPipe
                p.standardError = errPipe
                do {
                    try p.run()
                } catch {
                    cont.resume(throwing: GameDetectorError.failed(error.localizedDescription))
                    return
                }
                // stderr lu en parallèle : sinon le moteur se bloque quand il dépasse 64 Ko d'avertissements.
                let errBox = DataBox()
                let group = DispatchGroup()
                group.enter()
                DispatchQueue.global().async {
                    errBox.set(errPipe.fileHandleForReading.readDataToEndOfFile())
                    group.leave()
                }
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                group.wait()
                let errData = errBox.get()
                p.waitUntilExit()
                let stdout = String(decoding: outData, as: UTF8.self)
                let stderr = String(decoding: errData, as: UTF8.self)
                if p.terminationStatus != 0 && stdout.isEmpty {
                    cont.resume(throwing: GameDetectorError.failed(stderr.trimmingCharacters(in: .whitespacesAndNewlines)))
                } else {
                    cont.resume(returning: stdout)
                }
            }
        }
    }

    /// Parse le tableau `--detect` de ScummVM :
    /// ```
    /// GameID                         Description                                                Language   Platform   Path
    /// ------------------------------ ---------------------------------------------------------- ---------- ---------- ----
    /// scumm:monkey                   The Secret of Monkey Island (CD/DOS/French)                French     DOS        /path/to/monkey
    /// ```
    public static func parseDetectOutput(_ stdout: String, existingPaths: Set<String> = []) -> [DetectedGame] {
        let lines = stdout.components(separatedBy: .newlines)
        guard let sepIdx = lines.firstIndex(where: { $0.hasPrefix("---") && $0.contains(" ") }) else {
            return []
        }
        var results: [DetectedGame] = []

        // Le moteur ne tronque pas les descriptions longues : découper par colonnes fixes
        // ne marche pas. Identifiant = premier mot, chemin = à partir du premier « /  » précédé d'un espace.
        for line in lines[(sepIdx + 1)...] {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.hasPrefix("WARNING:"),
                  let idEnd = trimmed.firstIndex(of: " "),
                  let pathStart = trimmed.range(of: " /") else { continue }
            let rawID = String(trimmed[..<idEnd])
            guard rawID.contains(":"), idEnd <= pathStart.lowerBound else { continue }
            let path = "/" + trimmed[pathStart.upperBound...]
            let middle = trimmed[idEnd..<pathStart.lowerBound].trimmingCharacters(in: .whitespaces)

            // Ancien format : colonnes Language et Platform séparées.
            let columns = middle.components(separatedBy: "  ")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            let desc = columns.first ?? ""
            var lang = columns.count == 3 ? columns[1] : ""
            var plat = columns.count == 3 ? columns[2] : ""
            // Format actuel : « Titre (CD/DOS/French) ».
            if columns.count < 3, desc.hasSuffix(")"), let open = desc.lastIndex(of: "(") {
                for tag in desc[desc.index(after: open)...].dropLast().split(separator: "/").map(String.init) {
                    if ["French", "English", "German", "Spanish", "Italian"].contains(where: tag.hasPrefix) { lang = tag }
                    if ["DOS", "Windows", "Macintosh", "Amiga", "FM-TOWNS", "Atari ST"].contains(tag) { plat = tag }
                }
            }

            let parts = rawID.split(separator: ":", maxSplits: 1).map(String.init)
            let engineID = parts.count == 2 ? parts[0] : rawID
            let gameID = parts.count == 2 ? parts[1] : rawID

            let normPath = URL(fileURLWithPath: path).standardizedFileURL.path
            let shortLang = mapLanguageCode(lang)
            let already = existingPaths.contains(normPath)
            results.append(DetectedGame(
                engineID: engineID,
                gameID: gameID,
                title: desc.isEmpty ? gameID : desc,
                path: normPath,
                language: shortLang,
                platform: plat.lowercased(),
                extra: "",
                alreadyInLibrary: already
            ))
        }
        return GameVariants.unique(
            results,
            key: { GameVariants.key(path: $0.path, engineID: $0.engineID, gameID: $0.gameID) },
            rank: { (0, GameVariants.score(language: $0.language, platform: $0.platform, gameID: $0.gameID)) }
        )
    }

    public static func mapLanguageCode(_ lang: String) -> String {
        let l = lang.lowercased()
        if l.hasPrefix("fr") { return "FR" }
        if l.hasPrefix("en") { return "EN" }
        if l.hasPrefix("es") || l.hasPrefix("sp") { return "ES" }
        if l.hasPrefix("it") { return "IT" }
        if l.hasPrefix("de") || l.hasPrefix("ge") { return "DE" }
        return l.isEmpty ? "EN" : String(l.prefix(2)).uppercased()
    }
}

private final class DataBox: @unchecked Sendable {
    private let lock = NSLock()
    private var data = Data()
    func set(_ d: Data) { lock.lock(); data = d; lock.unlock() }
    func get() -> Data { lock.lock(); defer { lock.unlock() }; return data }
}
