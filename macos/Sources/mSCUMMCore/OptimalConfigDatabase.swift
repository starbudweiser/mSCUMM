import Foundation
import Observation

public struct OptimalProfile: Codable, Hashable, Sendable {
    public var label: String
    public var gfxMode: String
    public var stretchMode: String
    public var filtering: Bool
    public var shader: String
    public var aspectRatio: Bool
    public var musicDriver: String
    public var subtitles: Bool
    public var speechMute: Bool
    public var talkspeed: Int?
    public var enableGS: Bool?

    public func toOverrides(profileVersion: Int) -> GameOverrides {
        GameOverrides(
            gfxMode: gfxMode,
            stretchMode: stretchMode,
            filtering: filtering,
            shader: shader,
            aspectRatio: aspectRatio,
            fullscreen: nil,
            musicDriver: musicDriver,
            subtitles: subtitles,
            speechMute: speechMute,
            talkspeed: talkspeed,
            enableGS: enableGS,
            autoConfigured: true,
            profileVersion: profileVersion
        )
    }
}

public struct OptimalConfigPayload: Codable, Sendable {
    public var version: Int
    public var updatedAt: String
    public var sourceUrl: String
    public var engineDefaults: [String: OptimalProfile]
    public var games: [String: OptimalProfile]
}

public enum OptimalMatchKind: String, Sendable {
    case exact
    case engine
    case fallback
}

public struct OptimalMatch: Sendable {
    public let kind: OptimalMatchKind
    public let profile: OptimalProfile
    public let databaseVersion: Int
}

public enum OptimalDbError: LocalizedError {
    case invalidURL
    case httpError(Int)
    case invalidFormat

    public var errorDescription: String? {
        switch self {
        case .invalidURL: return "URL de base invalide."
        case .httpError(let code): return "Erreur réseau HTTP \(code)."
        case .invalidFormat: return "Format de base de configurations invalide."
        }
    }
}

/// Base de données locale et actualisable de configurations optimales par jeu et par moteur.
@MainActor
@Observable
public final class OptimalConfigDatabase {
    public static let shared = OptimalConfigDatabase()

    public enum SyncState: Equatable, Sendable {
        case idle
        case updating
        case updated(version: Int, count: Int)
        case upToDate(version: Int)
        case failed(String)
    }

    public private(set) var payload: OptimalConfigPayload
    public private(set) var syncState: SyncState = .idle

    public var version: Int { payload.version }
    public var updatedAt: String { payload.updatedAt }
    public var gamesCount: Int { payload.games.count }
    public var enginesCount: Int { payload.engineDefaults.count }

    private static let universalFallback = OptimalProfile(
        label: "Standard ScummVM · 4:3",
        gfxMode: "opengl",
        stretchMode: "pixel-perfect",
        filtering: false,
        shader: "",
        aspectRatio: true,
        musicDriver: "auto",
        subtitles: true,
        speechMute: false,
        talkspeed: nil,
        enableGS: nil
    )

    private init() {
        let bundled = Self.loadBundled()
        let cached = Self.loadCached()
        if let cached, cached.version >= bundled.version {
            self.payload = cached
        } else {
            self.payload = bundled
        }
    }

    public func resolve(engineID: String, gameID: String) -> OptimalMatch {
        let gKey = gameID.lowercased()
        let eKey = engineID.lowercased()
        if let exact = payload.games[gKey] {
            return OptimalMatch(kind: .exact, profile: exact, databaseVersion: payload.version)
        }
        // Correspondance sans suffixe de variante (ex. "monkey2-fr" -> "monkey2")
        if let base = gKey.split(separator: "-").first.map(String.init),
           let exactBase = payload.games[base] {
            return OptimalMatch(kind: .exact, profile: exactBase, databaseVersion: payload.version)
        }
        if let eng = payload.engineDefaults[eKey] {
            return OptimalMatch(kind: .engine, profile: eng, databaseVersion: payload.version)
        }
        return OptimalMatch(kind: .fallback, profile: Self.universalFallback, databaseVersion: payload.version)
    }

    /// Met à jour la base de données distante (ou fusionne un fichier JSON local).
    public func updateFromRemote(customURL: String? = nil) async {
        guard syncState != .updating else { return }
        syncState = .updating
        let rawURL = (customURL?.isEmpty == false ? customURL! : payload.sourceUrl)
        guard let url = URL(string: rawURL) else {
            syncState = .failed(OptimalDbError.invalidURL.localizedDescription)
            return
        }
        do {
            var req = URLRequest(url: url)
            req.timeoutInterval = 15
            req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, resp) = try await URLSession.shared.data(for: req)
            if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
                throw OptimalDbError.httpError(http.statusCode)
            }
            let decoded = try Self.decodePayload(from: data)
            if decoded.version > payload.version || decoded.games.count > payload.games.count {
                payload = decoded
                try? data.write(to: Paths.optimalDbFile, options: .atomic)
                syncState = .updated(version: decoded.version, count: decoded.games.count)
            } else {
                syncState = .upToDate(version: payload.version)
            }
        } catch {
            syncState = .failed(error.localizedDescription)
        }
    }

    public func importLocalFile(_ url: URL) throws {
        let data = try Data(contentsOf: url)
        let decoded = try Self.decodePayload(from: data)
        payload = decoded
        try data.write(to: Paths.optimalDbFile, options: .atomic)
        syncState = .updated(version: decoded.version, count: decoded.games.count)
    }

    public static func decodePayload(from data: Data) throws -> OptimalConfigPayload {
        let decoded = try JSONDecoder().decode(OptimalConfigPayload.self, from: data)
        guard decoded.version >= 1, !decoded.engineDefaults.isEmpty else {
            throw OptimalDbError.invalidFormat
        }
        return decoded
    }

    public static func loadBundled() -> OptimalConfigPayload {
        let candidates: [URL?] = [
            Bundle.module.url(forResource: "optimal-configs", withExtension: "json", subdirectory: "Database"),
            Bundle.main.url(forResource: "optimal-configs", withExtension: "json", subdirectory: "Database"),
            Bundle.main.resourceURL?.appendingPathComponent("Database/optimal-configs.json"),
        ]
        for case let url? in candidates {
            if let data = try? Data(contentsOf: url),
               let parsed = try? decodePayload(from: data) {
                return parsed
            }
        }
        return OptimalConfigPayload(
            version: 1,
            updatedAt: "2026-12-14",
            sourceUrl: "https://raw.githubusercontent.com/starbudweiser/mSCUMM/main/database/optimal-configs.json",
            engineDefaults: ["scumm": universalFallback],
            games: [:]
        )
    }

    private static func loadCached() -> OptimalConfigPayload? {
        guard let data = try? Data(contentsOf: Paths.optimalDbFile) else { return nil }
        return try? decodePayload(from: data)
    }
}
