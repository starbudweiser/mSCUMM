import Foundation

/// Scanne les sauvegardes locales ScummVM (`<target>.s00`–`s99`, `<target>.000`–`999`, etc.).
public enum SaveScanner {
    public static func scan(for target: String, in directory: URL) -> [GameSaveSlot] {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let prefix = target.lowercased() + "."
        var slots: [GameSaveSlot] = []

        for url in items {
            let fileName = url.lastPathComponent
            let lower = fileName.lowercased()
            guard lower.hasPrefix(prefix) else { continue }
            let ext = String(lower.dropFirst(prefix.count))
            guard let slot = parseSlotNumber(ext) else { continue }

            let vals = try? url.resourceValues(forKeys: [.contentModificationDateKey])
            let date = vals?.contentModificationDate ?? Date.distantPast
            let desc = extractDescription(from: url) ?? "Slot \(slot)"
            slots.append(GameSaveSlot(slot: slot, name: desc, date: date, fileURL: url))
        }

        return slots.sorted {
            if $0.date != $1.date { return $0.date > $1.date }
            return $0.slot > $1.slot
        }
    }

    /// « Où j'en étais ? » : les dernières salles vues, de la plus récente à la plus ancienne
    /// (images « cible.vueNN.bmp » écrites par le moteur, NN étant l'emplacement du point de retour).
    public static func recentViews(for target: String, in directory: URL, limit: Int = 5) -> [GameSaveSlot] {
        let fm = FileManager.default
        let items = (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        let prefix = target.lowercased() + ".vue"
        let views: [GameSaveSlot] = items.compactMap { url in
            let name = url.lastPathComponent.lowercased()
            guard name.hasPrefix(prefix), name.hasSuffix(".bmp"),
                  let slot = Int(name.dropFirst(prefix.count).dropLast(4)) else { return nil }
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            return GameSaveSlot(slot: slot, name: "", date: date ?? .distantPast, fileURL: url)
        }
        return Array(views.sorted { $0.date > $1.date }.prefix(limit))
    }

    public static func parseSlotNumber(_ ext: String) -> Int? {
        if ext.hasPrefix("s"), let n = Int(ext.dropFirst()), n >= 0 && n <= 999 {
            return n
        }
        if ext.count >= 2 && ext.count <= 3, let n = Int(ext), n >= 0 && n <= 999 {
            return n
        }
        return nil
    }

    /// Tente de lire la description lisible stockée dans un fichier de sauvegarde non compressé ou d'en-tête ScummVM.
    private static func extractDescription(from url: URL) -> String? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        guard let data = try? fh.read(upToCount: 256), data.count >= 16 else { return nil }
        // Format ScummVM SCUMM non compressé : magie "SCVM" ou "HDR "
        if let str = String(data: data, encoding: .isoLatin1), str.hasPrefix("SCVM") {
            let slice = data.subdata(in: 8..<min(data.count, 40))
            if let zero = slice.firstIndex(of: 0) {
                let raw = String(decoding: slice[..<zero], as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                if raw.count >= 2 && raw.allSatisfy({ $0.isASCII && !$0.isNewline }) {
                    return raw
                }
            }
        }
        return nil
    }
}
