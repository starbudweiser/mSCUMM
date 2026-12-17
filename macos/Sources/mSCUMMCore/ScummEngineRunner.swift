import Foundation

public enum ScummLaunchError: LocalizedError {
    case engineNotFound
    case gameFolderMissing(String)
    case processFailed(String)

    public var errorDescription: String? {
        switch self {
        case .engineNotFound: return "Moteur ScummVM introuvable"
        case .gameFolderMissing(let p): return "Dossier introuvable : \(p)"
        case .processFailed(let m): return m
        }
    }
}

/// Lance le moteur `mscumm-engine` pour un jeu donné et notifie à la fin de session.
public final class ScummEngineRunner: @unchecked Sendable {
    public init() {}

    public func launch(
        game: ScummGame,
        iniFile: URL,
        savesDir: URL,
        saveSlot: Int? = nil,
        romDir: URL? = nil,
        onExit: @escaping @Sendable (TimeInterval) -> Void
    ) throws -> Process {
        guard let exe = Paths.engineExecutable else {
            throw ScummLaunchError.engineNotFound
        }
        guard FileManager.default.fileExists(atPath: game.path) else {
            throw ScummLaunchError.gameFolderMissing(game.path)
        }

        let proc = Process()
        proc.executableURL = exe
        var args = [
            "--config=\(iniFile.path)",
            "--savepath=\(savesDir.path)",
        ]
        if let dataDir = Paths.engineDataDir {
            args.append("--extrapath=\(dataDir.path)")
            args.append("--themepath=\(dataDir.path)")
        }
        if let slot = saveSlot {
            args.append("--save-slot=\(slot)")
        }
        args.append(game.target)
        proc.arguments = args
        // --extrapath écrase celui du .ini : les ROM MT-32 sont trouvées via le dossier courant.
        proc.currentDirectoryURL = romDir

        let start = Date()
        // Le rappel est posé avant le lancement : un moteur qui plante aussitôt libère quand même le jeu.
        proc.terminationHandler = { _ in
            try? FileManager.default.removeItem(at: Paths.busyPidFile)
            let elapsed = Date().timeIntervalSince(start)
            onExit(elapsed)
        }
        do {
            try proc.run()
        } catch {
            throw ScummLaunchError.processFailed(error.localizedDescription)
        }

        try? "\(proc.processIdentifier)".write(to: Paths.busyPidFile, atomically: true, encoding: .utf8)
        return proc
    }
}
