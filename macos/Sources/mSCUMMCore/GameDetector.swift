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
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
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
        let sepLine = lines[sepIdx]
        // Calcule les tranches de colonnes à partir des groupes de tirets
        var ranges: [(start: Int, end: Int)] = []
        let chars = Array(sepLine)
        var i = 0
        while i < chars.count {
            if chars[i] == "-" {
                let start = i
                while i < chars.count && chars[i] == "-" { i += 1 }
                ranges.append((start, i))
            } else {
                i += 1
            }
        }
        guard ranges.count >= 5 else { return [] }

        var results: [DetectedGame] = []
        var seen = Set<String>()

        for lineIdx in (sepIdx + 1)..<lines.count {
            let line = lines[lineIdx]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("WARNING:") || trimmed.hasPrefix("User picked") { continue }
            let lineChars = Array(line)
            if lineChars.count <= ranges[0].start { continue }

            func slice(_ col: Int, toEnd: Bool = false) -> String {
                let s = ranges[col].start
                guard s < lineChars.count else { return "" }
                let e = toEnd ? lineChars.count : min(ranges[col].end, lineChars.count)
                guard s < e else { return "" }
                return String(lineChars[s..<e]).trimmingCharacters(in: .whitespaces)
            }

            let rawID = slice(0)
            let desc = slice(1)
            let lang = slice(2)
            let plat = slice(3)
            let path = slice(4, toEnd: true)
            guard !rawID.isEmpty, !path.isEmpty else { continue }

            let parts = rawID.split(separator: ":", maxSplits: 1).map(String.init)
            let engineID = parts.count == 2 ? parts[0] : rawID
            let gameID = parts.count == 2 ? parts[1] : rawID

            let normPath = URL(fileURLWithPath: path).standardizedFileURL.path
            let dedupKey = "\(engineID):\(gameID)::\(normPath)"
            if seen.contains(dedupKey) { continue }
            seen.insert(dedupKey)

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
        return results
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
