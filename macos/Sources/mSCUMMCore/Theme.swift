import AppKit
import SwiftUI

public enum ThemeMode: String, CaseIterable, Codable, Sendable {
    case dark = "dark"
    case light = "light"
    case auto = "auto"
}

/// Palette et mesures Flat Round Doux (rayon 10 px, Sombre pastel & Clair sable orange sable).
public enum FRD {
    // Mesures exactes de la maquette validée (Flat Round Doux)
    public static let radiusWindow: CGFloat = 14
    public static let radiusPanel: CGFloat = 10
    public static let radiusControl: CGFloat = 7
    public static let radiusRow: CGFloat = 8
    public static let radiusSheet: CGFloat = 20
    public static let titlebarHeight: CGFloat = 36
    public static let sidebarWidth: CGFloat = 248
    public static let detailWidth: CGFloat = 296
    public static let defaultWindowSize = NSSize(width: 1160, height: 825)
    public static let minWindowSize = NSSize(width: 960, height: 600)

    // Couleurs dynamiques Sombre / Clair sable
    public static func dyn(dark: UInt32, light: UInt32, darkAlpha: CGFloat = 1, lightAlpha: CGFloat = 1) -> NSColor {
        NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = isDark ? dark : light
            let a = isDark ? darkAlpha : lightAlpha
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: a
            )
        }
    }

    public static func hex(_ value: UInt32, alpha: CGFloat = 1) -> Color {
        Color(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255.0,
            green: Double((value >> 8) & 0xFF) / 255.0,
            blue: Double(value & 0xFF) / 255.0,
            opacity: Double(alpha)
        )
    }

    public enum NS {
        public static let bg = dyn(dark: 0x131316, light: 0xECE3D0)
        public static let card = dyn(dark: 0x1C1C1F, light: 0xF7F1E3)
        public static let raised = dyn(dark: 0x232327, light: 0xF7F1E3)
        public static let control = dyn(dark: 0x2C2C31, light: 0xE1D6BD)
        public static let controlHover = dyn(dark: 0x36363C, light: 0xD6C8A8)
        public static let selected = dyn(dark: 0x35353A, light: 0xDBCDAE)
        public static let sunken = dyn(dark: 0x0C0C0E, light: 0xE6DCC4)
        public static let border = dyn(dark: 0xFFFFFF, light: 0xD6C9AB, darkAlpha: 0.09, lightAlpha: 1.0)
        public static let text = dyn(dark: 0xF5F5F7, light: 0x2B2619)
        public static let textStrong = dyn(dark: 0xFFFFFF, light: 0x1C180E)
        public static let textMuted = dyn(dark: 0x98989F, light: 0x5C533D)
        public static let accent = dyn(dark: 0x86E39B, light: 0x7CCB93)
        public static let onAccent = dyn(dark: 0x0A3517, light: 0x10301A)
        public static let accentText = dyn(dark: 0x86E39B, light: 0x1E6B38)
        public static let brandM = dyn(dark: 0x52D681, light: 0x1E7A3E)
        public static let ok = dyn(dark: 0x8EE6AD, light: 0x276038)
        public static let warn = dyn(dark: 0xF9CF87, light: 0x764B06)
        public static let danger = dyn(dark: 0xF79D9D, light: 0x9E2C1B)
    }

    public static let bg = Color(nsColor: NS.bg)
    public static let card = Color(nsColor: NS.card)
    public static let raised = Color(nsColor: NS.raised)
    public static let control = Color(nsColor: NS.control)
    public static let controlHover = Color(nsColor: NS.controlHover)
    public static let selected = Color(nsColor: NS.selected)
    public static let sunken = Color(nsColor: NS.sunken)
    public static let border = Color(nsColor: NS.border)
    public static let text = Color(nsColor: NS.text)
    public static let textStrong = Color(nsColor: NS.textStrong)
    public static let textMuted = Color(nsColor: NS.textMuted)
    public static let accent = Color(nsColor: NS.accent)
    public static let onAccent = Color(nsColor: NS.onAccent)
    public static let accentText = Color(nsColor: NS.accentText)
    public static let brandM = Color(nsColor: NS.brandM)
    public static let ok = Color(nsColor: NS.ok)
    public static let warn = Color(nsColor: NS.warn)
    public static let danger = Color(nsColor: NS.danger)

    /// Pastilles pastel de la palette Flat Round.
    public enum Pastel: String, CaseIterable, Sendable {
        case cyan, mint, lavender, peach, lilac, coral

        public var fill: Color {
            switch self {
            case .cyan: return FRD.hex(0x7DD3E8)
            case .mint: return FRD.hex(0x8EE6AD)
            case .lavender: return FRD.hex(0xB8A9FF)
            case .peach: return FRD.hex(0xF9CF87)
            case .lilac: return FRD.hex(0xE2A8F8)
            case .coral: return FRD.hex(0xF79D9D)
            }
        }

        public var ink: Color {
            switch self {
            case .cyan: return FRD.hex(0x092C36)
            case .mint: return FRD.hex(0x0E331C)
            case .lavender: return FRD.hex(0x20164D)
            case .peach: return FRD.hex(0x422804)
            case .lilac: return FRD.hex(0x381147)
            case .coral: return FRD.hex(0x4A1010)
            }
        }

        /// En mode sombre : fond neutre + texte pastel seul (règle Flat Round).
        public func tagBackground(isDark: Bool) -> Color {
            isDark ? FRD.hex(0x2C2C31) : fill
        }

        public func tagForeground(isDark: Bool) -> Color {
            isDark ? fill : ink
        }
    }

    @MainActor
    public static func applyAppearance(_ mode: ThemeMode) {
        switch mode {
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .auto: NSApp.appearance = nil
        }
    }

    /// Charge une image depuis le bundle mSCUMMCore ou main.
    nonisolated(unsafe) private static let imageCache = NSCache<NSString, NSImage>()

    public static func bundledImage(_ name: String) -> NSImage? {
        if let cached = imageCache.object(forKey: name as NSString) { return cached }
        let urls: [URL?] = [
            Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "Logos"),
            Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Logos"),
            Bundle.main.resourceURL?.appendingPathComponent("Logos/\(name).png"),
        ]
        for case let url? in urls {
            if let img = NSImage(contentsOf: url) {
                imageCache.setObject(img, forKey: name as NSString)
                return img
            }
        }
        return nil
    }

    /// Formate « mSCUMM » avec le « m » minuscule dans la couleur de la marque (hors menus déroulants).
    public static func brandedText(_ string: String, font: Font, color: Color = FRD.text) -> Text {
        guard let range = string.range(of: "mSCUMM") else {
            return Text(string).font(font).foregroundStyle(color)
        }
        let before = String(string[..<range.lowerBound])
        let after = String(string[range.upperBound...])
        return Text(before).font(font).foregroundStyle(color)
            + Text("m").font(font).foregroundStyle(FRD.brandM)
            + Text("SCUMM").font(font).foregroundStyle(color)
            + Text(after).font(font).foregroundStyle(color)
    }

    public static func brandedAttributed(_ string: String, font: NSFont, color: NSColor, alignment: NSTextAlignment = .left) -> NSAttributedString {
        let p = NSMutableParagraphStyle()
        p.alignment = alignment
        let attr = NSMutableAttributedString(string: string, attributes: [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: p,
        ])
        let ns = string as NSString
        var search = NSRange(location: 0, length: ns.length)
        while search.location < ns.length {
            let found = ns.range(of: "mSCUMM", options: [], range: search)
            if found.location == NSNotFound { break }
            attr.addAttribute(.foregroundColor, value: FRD.NS.brandM, range: NSRange(location: found.location, length: 1))
            let next = found.location + found.length
            search = NSRange(location: next, length: ns.length - next)
        }
        return attr
    }
}
