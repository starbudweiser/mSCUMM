import AppKit
import mSCUMMCore
import SwiftUI

@main
@MainActor
final class MSCUMMAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var mainWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var updateTimer: Timer?

    static func main() {
        let app = NSApplication.shared
        let delegate = MSCUMMAppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        let silent = args.contains("--silent")

        let store = LibraryStore.shared
        store.loadDemoFixturesIfRequested()

        if let idx = args.firstIndex(of: "--theme"), idx + 1 < args.count {
            let arg = args[idx + 1].lowercased()
            if arg == "light" { store.setTheme(.light) }
            else if arg == "dark" { store.setTheme(.dark) }
        } else {
            FRD.applyAppearance(store.metadata.theme)
        }

        buildMainMenu()
        openMainWindow(silent: silent)

        // Auto-détection + configuration optimale silencieuse au lancement si un dossier local est configuré
        if !CommandLine.arguments.contains("--demo"), store.metadata.autoDetectOnLaunch {
            Task { @MainActor in
                await store.autoDetectAndConfigureLibrary()
            }
        }

        // Vérification quotidienne des mises à jour (jamais pendant un jeu ni en .dev)
        updateTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in
            Task { @MainActor in
                Updater.shared.tick(busy: LibraryStore.shared.runningTarget != nil)
            }
        }
        Updater.shared.tick(busy: false)

        if let capIdx = args.firstIndex(of: "--capture"), capIdx + 1 < args.count {
            let outPath = args[capIdx + 1]
            let targetScreen = args.firstIndex(of: "--screen").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } ?? "main"
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                self.performHeadlessCapture(screen: targetScreen, to: outPath)
                NSApp.terminate(nil)
            }
        }
    }

    // Taille de la fenêtre principale : retenue à la fermeture, retrouvée à l'ouverture suivante.
    private static let sizeKey = "mainWindowSize"

    private static func savedWindowSize() -> NSSize? {
        guard let text = UserDefaults.standard.string(forKey: sizeKey) else { return nil }
        let size = NSSizeFromString(text)
        guard size.width >= FRD.minWindowSize.width, size.height >= FRD.minWindowSize.height else { return nil }
        return size
    }

    func windowDidResize(_ notification: Notification) {
        guard let w = notification.object as? NSWindow, w === mainWindow,
              !w.styleMask.contains(.fullScreen) else { return }
        UserDefaults.standard.set(NSStringFromSize(w.contentRect(forFrameRect: w.frame).size), forKey: Self.sizeKey)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        LibraryStore.shared.runningTarget == nil
    }

    private func openMainWindow(silent: Bool) {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.savedWindowSize() ?? FRD.defaultWindowSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "mSCUMM"
        window.minSize = FRD.minWindowSize
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.backgroundColor = FRD.NS.bg
        window.delegate = self

        let toolbar = NSToolbar(identifier: "mSCUMM.CompactToolbar")
        toolbar.showsBaselineSeparator = false
        window.toolbar = toolbar
        window.toolbarStyle = .unifiedCompact

        let root = MainView(
            onOpenSettings: { [weak self] in self?.openSettingsWindow() },
            onOpenAbout: { AboutWindowController.show() }
        )
        let host = NSHostingView(rootView: root)
        window.contentView = host

        Self.centerOnMouseScreen(window)
        mainWindow = window

        if silent {
            window.orderBack(nil)
        } else {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func openSettingsWindow() {
        if let existing = settingsWindow {
            Self.center(existing, over: mainWindow)
            existing.makeKeyAndOrderFront(nil)
            return
        }
        let w = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 640),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        w.title = L10n.shared.t("settings.title")
        w.isReleasedWhenClosed = false
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.backgroundColor = FRD.NS.bg
        w.standardWindowButton(.zoomButton)?.isHidden = true
        w.contentView = NSHostingView(rootView: SettingsView())
        Self.center(w, over: mainWindow)
        settingsWindow = w
        w.makeKeyAndOrderFront(nil)
    }

    private func performHeadlessCapture(screen: String, to path: String) {
        let targetWin: NSWindow?
        switch screen {
        case "settings":
            openSettingsWindow()
            targetWin = settingsWindow
        case "about":
            AboutWindowController.show(silent: true)
            targetWin = AboutWindowController.currentWindow
        default:
            targetWin = mainWindow
        }
        guard let win = targetWin, let rootView = win.contentView?.superview ?? win.contentView else { return }
        rootView.layoutSubtreeIfNeeded()
        let bounds = rootView.bounds
        guard let rep = rootView.bitmapImageRepForCachingDisplay(in: bounds) else { return }
        rootView.cacheDisplay(in: bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: URL(fileURLWithPath: path))
    }

    private func buildMainMenu() {
        let l = L10n.shared
        let mainMenu = NSMenu()

        // Menu application (règle Socle : texte normal sans couleur dans les menus déroulants)
        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "mSCUMM")
        appMenu.addItem(withTitle: l.t("menu.about"), action: #selector(showAboutAction), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: l.t("menu.settings"), action: #selector(showSettingsAction), keyEquivalent: ",")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: l.t("menu.quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        // Menu Fichier
        let fileItem = NSMenuItem()
        let fileMenu = NSMenu(title: l.t("sidebar.library"))
        fileMenu.addItem(withTitle: l.t("menu.scan"), action: #selector(scanFolderAction), keyEquivalent: "o")
        fileItem.submenu = fileMenu
        mainMenu.addItem(fileItem)

        // Menu Édition (pour copier/coller dans la recherche)
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Édition")
        editMenu.addItem(withTitle: "Couper", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copier", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Coller", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Tout sélectionner", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        NSApp.mainMenu = mainMenu
    }

    @objc private func showAboutAction() { AboutWindowController.show() }
    @objc private func showSettingsAction() { openSettingsWindow() }
    @objc private func scanFolderAction() { LibraryStore.shared.openScanSheet() }

    static func centerOnMouseScreen(_ window: NSWindow) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens[0]
        let v = screen.visibleFrame
        let size = window.frame.size
        window.setFrameOrigin(NSPoint(x: round(v.midX - size.width / 2), y: round(v.midY - size.height / 2)))
    }

    static func center(_ window: NSWindow, over host: NSWindow?) {
        if let host, host.isVisible {
            let f = host.frame
            window.setFrameOrigin(NSPoint(
                x: round(f.midX - window.frame.width / 2),
                y: round(f.midY - window.frame.height / 2)
            ))
        } else {
            centerOnMouseScreen(window)
        }
    }
}
