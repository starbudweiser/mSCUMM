import Foundation
import Observation

public enum AppLanguage: String, CaseIterable, Codable, Sendable {
    case system = "system"
    case fr = "fr"
    case en = "en"
    case es = "es"
    case it = "it"

    @MainActor
    public var nativeLabel: String {
        switch self {
        case .system: return L10n.shared.t("settings.language.system")
        case .fr: return "Français"
        case .en: return "English"
        case .es: return "Español"
        case .it: return "Italiano"
        }
    }
}

@MainActor
@Observable
public final class L10n {
    public static let shared = L10n()
    public static let supportedCodes = ["fr", "en", "es", "it"]

    public private(set) var activeCode: String = "fr"
    private var table: [String: String] = [:]
    private var fallback: [String: String] = [:]

    public var preference: AppLanguage {
        didSet {
            UserDefaults.standard.set(preference.rawValue, forKey: "appLanguage")
            reload()
        }
    }

    private init() {
        let saved = UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
        self.preference = AppLanguage(rawValue: saved) ?? .system
        self.fallback = Self.loadTable(code: "en")
        reload()
    }

    public func reload() {
        let code: String
        if preference == .system {
            let sys = Locale.preferredLanguages.first?.prefix(2).lowercased() ?? "en"
            code = Self.supportedCodes.contains(sys) ? sys : "en"
        } else {
            code = preference.rawValue
        }
        activeCode = code
        table = Self.loadTable(code: code)
    }

    public func t(_ key: String) -> String {
        table[key] ?? fallback[key] ?? key
    }

    public func f(_ key: String, _ args: CVarArg...) -> String {
        let fmt = t(key)
        return String(format: fmt, locale: Locale(identifier: activeCode), arguments: args)
    }

    public static func loadTable(code: String) -> [String: String] {
        let candidates: [URL?] = [
            Bundle.module.url(forResource: code, withExtension: "json", subdirectory: "Locales"),
            Bundle.main.url(forResource: code, withExtension: "json", subdirectory: "Locales"),
            Bundle.main.resourceURL?.appendingPathComponent("Locales/\(code).json"),
        ]
        for case let url? in candidates {
            if let data = try? Data(contentsOf: url),
               let dict = try? JSONDecoder().decode([String: String].self, from: data) {
                return dict
            }
        }
        return [:]
    }
}
