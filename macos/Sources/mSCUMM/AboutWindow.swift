import AppKit
import mSCUMMCore

private final class DynamicFillView: NSView {
    let fill: NSColor
    init(_ fill: NSColor) {
        self.fill = fill
        super.init(frame: .zero)
        wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError() }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = fill.cgColor
        }
    }
    override func viewDidChangeEffectiveAppearance() { needsDisplay = true }
}

/// Fenêtre « À propos » conforme au modèle Socle (`AboutWindow.swift`).
@MainActor
enum AboutWindowController {
    private static var window: NSWindow?
    private static let sideMargin: CGFloat = 28
    private static let textWidth: CGFloat = 300
    private static let supportURL = URL(string: "https://github.com/sponsors/starbudweiser")!

    private final class SupportOpener: NSObject {
        @MainActor @objc func openSponsor() { NSWorkspace.shared.open(AboutWindowController.supportURL) }
    }
    private static let supportOpener = SupportOpener()

    static var currentWindow: NSWindow? { window }

    static func show(silent: Bool = false) {
        window = makeWindow()
        guard let w = window else { return }
        let host = NSApp.windows.first(where: { $0 !== w && $0.isVisible && $0.canBecomeMain })
        MSCUMMAppDelegate.center(w, over: host)
        if silent {
            w.orderBack(nil)
        } else {
            w.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private static func label(_ text: String, size: CGFloat = 12, bold: Bool = false, secondary: Bool = false) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        let font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size)
        let color = secondary ? FRD.NS.textMuted : (bold ? FRD.NS.textStrong : FRD.NS.text)
        field.attributedStringValue = FRD.brandedAttributed(text, font: font, color: color, alignment: .center)
        field.alignment = .center
        field.preferredMaxLayoutWidth = textWidth
        field.isSelectable = false
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(lessThanOrEqualToConstant: textWidth).isActive = true
        return field
    }

    private static func supportLink() -> NSButton {
        let title = NSAttributedString(string: "♥ " + L10n.shared.t("about.support"), attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: FRD.NS.text,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
        ])
        let b = NSButton(title: "", target: supportOpener, action: #selector(SupportOpener.openSponsor))
        b.isBordered = false
        b.attributedTitle = title
        return b
    }

    private static func makeWindow() -> NSWindow {
        let l = L10n.shared
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = info["CFBundleVersion"] as? String ?? "1"

        // Icône plate 84px (emblème officiel ScummVM)
        let iconBox = DynamicFillView(FRD.NS.card)
        iconBox.translatesAutoresizingMaskIntoConstraints = false
        iconBox.layer?.cornerRadius = 19
        iconBox.widthAnchor.constraint(equalToConstant: 84).isActive = true
        iconBox.heightAnchor.constraint(equalToConstant: 84).isActive = true

        let iconImg = NSImageView(image: FRD.bundledImage("scummvm-icon") ?? NSApp.applicationIconImage)
        iconImg.imageScaling = .scaleProportionallyUpOrDown
        iconImg.translatesAutoresizingMaskIntoConstraints = false
        iconBox.addSubview(iconImg)
        NSLayoutConstraint.activate([
            iconImg.topAnchor.constraint(equalTo: iconBox.topAnchor, constant: 10),
            iconImg.bottomAnchor.constraint(equalTo: iconBox.bottomAnchor, constant: -10),
            iconImg.leadingAnchor.constraint(equalTo: iconBox.leadingAnchor, constant: 10),
            iconImg.trailingAnchor.constraint(equalTo: iconBox.trailingAnchor, constant: -10),
        ])

        var views: [NSView] = [iconBox]

        // Logo officiel complet ScummVM
        if let wordmark = FRD.bundledImage("scummvm-logo") {
            let wm = NSImageView(image: wordmark)
            wm.imageScaling = .scaleProportionallyDown
            wm.translatesAutoresizingMaskIntoConstraints = false
            wm.heightAnchor.constraint(equalToConstant: 34).isActive = true
            wm.widthAnchor.constraint(lessThanOrEqualToConstant: 180).isActive = true
            views.append(wm)
        }

        let nameView = label("mSCUMM", size: 17, bold: true)
        let verView = label(l.f("about.version", version, build), secondary: true)
        views.append(contentsOf: [
            nameView,
            verView,
            label(l.t("about.tagline")),
            label(l.t("about.authors"), bold: true),
            label(l.t("about.license")),
            label(l.t("about.disclaimer"), secondary: true),
            label(l.t("about.credit"), secondary: true),
            supportLink(),
        ])

        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.setCustomSpacing(6, after: nameView)
        stack.setCustomSpacing(16, after: verView)
        stack.edgeInsets = NSEdgeInsets(top: 28, left: sideMargin, bottom: 28, right: sideMargin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: textWidth + 2 * sideMargin).isActive = true

        let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        w.title = l.t("about.menu")
        w.isReleasedWhenClosed = false
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.standardWindowButton(.miniaturizeButton)?.isHidden = true
        w.standardWindowButton(.zoomButton)?.isHidden = true
        w.backgroundColor = FRD.NS.bg

        let content = DynamicFillView(FRD.NS.bg)
        let bar = DynamicFillView(FRD.NS.raised)
        bar.translatesAutoresizingMaskIntoConstraints = false
        let rule = DynamicFillView(FRD.NS.border)
        rule.translatesAutoresizingMaskIntoConstraints = false

        content.addSubview(stack)
        content.addSubview(bar)
        bar.addSubview(rule)
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: content.topAnchor),
            bar.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: 30),
            rule.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            rule.bottomAnchor.constraint(equalTo: bar.bottomAnchor),
            rule.heightAnchor.constraint(equalToConstant: 0.5),
            stack.topAnchor.constraint(equalTo: bar.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        w.contentView = content
        content.layoutSubtreeIfNeeded()
        content.layoutSubtreeIfNeeded()
        w.setContentSize(content.fittingSize)
        return w
    }
}
