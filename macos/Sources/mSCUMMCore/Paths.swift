import Foundation

public enum Paths {
    public static var isDev: Bool {
        Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true
    }

    public static var appSupport: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let folder = isDev ? "mSCUMM Dev" : "mSCUMM"
        let dir = base.appendingPathComponent(folder, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static var iniFile: URL {
        appSupport.appendingPathComponent("mscumm.ini")
    }

    public static var metadataFile: URL {
        appSupport.appendingPathComponent("metadata.json")
    }

    public static var optimalDbFile: URL {
        appSupport.appendingPathComponent("optimal-configs.json")
    }

    public static var defaultSavesDir: URL {
        let dir = appSupport.appendingPathComponent("Saves", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static var busyPidFile: URL {
        appSupport.appendingPathComponent("busy.pid")
    }

    /// Emplacement du moteur ScummVM 2026.4.0 embarqué dans le `.app` (ou en dev local dans `dev/work/`).
    public static var engineExecutable: URL? {
        let fm = FileManager.default
        if let res = Bundle.main.resourceURL {
            let bundled = res.appendingPathComponent("scummvm-engine/MacOS/mscumm-engine")
            if fm.isExecutableFile(atPath: bundled.path) { return bundled }
        }
        if let env = ProcessInfo.processInfo.environment["MSCUMM_ENGINE"], fm.isExecutableFile(atPath: env) {
            return URL(fileURLWithPath: env)
        }
        let devPaths = [
            "/Volumes/OWC 6To/TAF/DEV/APPLICATIONS/mSCUMM/dev/work/stage-engine/MacOS/mscumm-engine",
            "/Volumes/OWC 6To/TAF/DEV/APPLICATIONS/mSCUMM/dev/work/build-macos/scummvm",
        ]
        for p in devPaths where fm.isExecutableFile(atPath: p) {
            return URL(fileURLWithPath: p)
        }
        return nil
    }

    public static var engineDataDir: URL? {
        let fm = FileManager.default
        if let res = Bundle.main.resourceURL {
            let bundled = res.appendingPathComponent("scummvm-engine/Resources", isDirectory: true)
            if fm.fileExists(atPath: bundled.path) { return bundled }
        }
        let devData = "/Volumes/OWC 6To/TAF/DEV/APPLICATIONS/mSCUMM/dev/work/stage-engine/Resources"
        if fm.fileExists(atPath: devData) { return URL(fileURLWithPath: devData, isDirectory: true) }
        return nil
    }

    public static func abbreviateHome(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}
