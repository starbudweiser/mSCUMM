import Foundation

/// Un même jeu détecté en plusieurs variantes (DOS, Windows, version restaurée) dans un seul dossier
/// ne doit apparaître qu'une fois. Les sections en trop restent dans mscumm.ini, avec leurs sauvegardes.
public enum GameVariants {
    public static func key(path: String, engineID: String, gameID: String) -> String {
        let base = gameID.lowercased().replacingOccurrences(of: "-final", with: "")
        return "\(URL(fileURLWithPath: path).standardizedFileURL.path)::\(engineID.lowercased()):\(base)"
    }

    /// Plus le score est haut, meilleure est la variante : français, puis Windows, puis version d'origine.
    public static func score(language: String, platform: String, gameID: String) -> Int {
        (language.uppercased().hasPrefix("FR") ? 4 : 0)
            + (platform.lowercased().hasPrefix("win") ? 2 : 0)
            + (gameID.lowercased().hasSuffix("-final") ? 0 : 1)
    }

    /// Garde une entrée par clé, à la place de la première rencontrée. `rank` départage : le plus grand gagne.
    public static func unique<T>(_ items: [T], key: (T) -> String, rank: (T) -> (Double, Int)) -> [T] {
        var index: [String: Int] = [:]
        var result: [T] = []
        for item in items {
            let k = key(item)
            if let i = index[k] {
                if rank(item) > rank(result[i]) { result[i] = item }
            } else {
                index[k] = result.count
                result.append(item)
            }
        }
        return result
    }
}
