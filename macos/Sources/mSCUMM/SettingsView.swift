import AppKit
import mSCUMMCore
import SwiftUI

struct SettingsView: View {
    enum Tab: String, CaseIterable {
        case general, display, audio, updates
    }

    @Bindable var store = LibraryStore.shared
    @Bindable var l10n = L10n.shared
    @Bindable var updater = Updater.shared
    @Bindable var optimalDb = OptimalConfigDatabase.shared
    @State private var tab: Tab = .general

    var body: some View {
        VStack(spacing: 0) {
            // Barre de titre compacte 36px
            HStack(spacing: 8) {
                Spacer().frame(width: 68)
                if let icon = FRD.bundledImage("scummvm-icon") {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 16, height: 16)
                }
                FRD.brandedText(l10n.t("settings.title"), font: .system(size: 13.5, weight: .bold))
                Spacer()
            }
            .frame(height: 36)

            // Onglets
            HStack(spacing: 6) {
                tabButton(.general, icon: "gearshape", title: l10n.t("settings.tab.general"))
                tabButton(.display, icon: "display", title: l10n.t("settings.tab.display"))
                tabButton(.audio, icon: "speaker.wave.2", title: l10n.t("settings.tab.audio"))
                tabButton(.updates, icon: "arrow.down.circle", title: l10n.t("settings.tab.updates"))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)

            Rectangle().fill(FRD.border).frame(height: 0.5)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch tab {
                    case .general: generalTab
                    case .display: displayTab
                    case .audio: audioTab
                    case .updates: updatesTab
                    }
                }
                .padding(20)
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .frame(width: 640, height: 640)
        .background(FRD.bg)
    }

    private func tabButton(_ t: Tab, icon: String, title: String) -> some View {
        let on = tab == t
        return Button { tab = t } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                Text(title)
                    .font(.system(size: 11.5, weight: on ? .semibold : .medium))
            }
            .foregroundStyle(on ? FRD.text : FRD.textMuted)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(on ? FRD.selected : Color.clear, in: RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            section(l10n.t("settings.appearance")) {
                row(l10n.t("settings.theme"), hint: l10n.t("settings.theme.desc")) {
                    HStack(spacing: 2) {
                        themePill(.dark, l10n.t("settings.theme.dark"))
                        themePill(.light, l10n.t("settings.theme.light"))
                        themePill(.auto, l10n.t("settings.theme.auto"))
                    }
                    .padding(2)
                    .background(FRD.control, in: Capsule())
                }
                sep
                row(l10n.t("settings.language"), hint: l10n.t("settings.language.desc")) {
                    Picker("", selection: $l10n.preference) {
                        ForEach(AppLanguage.allCases, id: \.self) { lang in
                            Text(lang.nativeLabel).tag(lang)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 140)
                }
            }

            section(l10n.t("settings.paths")) {
                row(l10n.t("settings.games_dir"), monoHint: store.gamesFolderDisplay) {
                    smallBtn(l10n.t("settings.choose")) { pickDir(isSaves: false) }
                }
                sep
                row(l10n.t("settings.saves_dir"), monoHint: Paths.abbreviateHome(store.savesURL.path)) {
                    HStack(spacing: 6) {
                        smallBtn(l10n.t("settings.choose")) { pickDir(isSaves: true) }
                        smallBtn(l10n.t("settings.open")) { NSWorkspace.shared.open(store.savesURL) }
                    }
                }
            }

            section(l10n.t("db.section")) {
                row(l10n.t("db.auto_detect"), hint: l10n.t("db.auto_detect.desc")) {
                    Toggle("", isOn: Binding(
                        get: { store.metadata.autoDetectOnLaunch },
                        set: { store.metadata.autoDetectOnLaunch = $0; store.updateGlobalSettings() }
                    )).toggleStyle(.switch).labelsHidden().tint(FRD.accent)
                }
                sep
                row(l10n.t("db.auto_config"), hint: l10n.t("db.auto_config.desc")) {
                    Toggle("", isOn: Binding(
                        get: { store.metadata.autoConfigureOnDetect },
                        set: { store.metadata.autoConfigureOnDetect = $0; store.updateGlobalSettings() }
                    )).toggleStyle(.switch).labelsHidden().tint(FRD.accent)
                }
                sep
                row(
                    l10n.f("db.status.summary", optimalDb.version, optimalDb.updatedAt, optimalDb.gamesCount, optimalDb.enginesCount),
                    hint: dbSyncHint
                ) {
                    HStack(spacing: 6) {
                        smallBtn(l10n.t("db.optimize_all_btn")) {
                            store.applyOptimalConfigToAll()
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        Button {
                            Task { await store.updateOptimalDatabaseAndRefresh() }
                        } label: {
                            Text(l10n.t("db.update_btn"))
                                .font(.system(size: 12, weight: .semibold))
                                .lineLimit(1)
                                .foregroundStyle(FRD.onAccent)
                                .padding(.horizontal, 11)
                                .frame(height: 28)
                                .background(FRD.accent, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .fixedSize(horizontal: true, vertical: false)
                        .disabled(optimalDb.syncState == .updating)
                    }
                }
            }
        }
    }

    private var dbSyncHint: String? {
        switch optimalDb.syncState {
        case .idle: return nil
        case .updating: return l10n.t("db.state.updating")
        case .updated(let v, let n): return l10n.f("db.state.updated", v, n)
        case .upToDate(let v): return l10n.f("db.state.uptodate", v)
        case .failed(let msg): return msg
        }
    }

    private var displayTab: some View {
        section(l10n.t("settings.display.group")) {
            row(l10n.t("options.gfx.mode")) {
                HStack(spacing: 2) {
                    strPill("opengl", l10n.t("options.gfx.opengl"), Binding(
                        get: { store.metadata.defaultGfxMode },
                        set: { store.metadata.defaultGfxMode = $0; store.updateGlobalSettings() }
                    ))
                    strPill("surfacesdl", l10n.t("options.gfx.software"), Binding(
                        get: { store.metadata.defaultGfxMode },
                        set: { store.metadata.defaultGfxMode = $0; store.updateGlobalSettings() }
                    ))
                }
                .padding(2)
                .background(FRD.control, in: Capsule())
            }
            sep
            row(l10n.t("options.gfx.filter")) {
                let binding = Binding<Int>(
                    get: { store.metadata.defaultCRT ? 2 : (store.metadata.defaultFiltering ? 1 : 0) },
                    set: { v in
                        store.metadata.defaultFiltering = (v == 1)
                        store.metadata.defaultCRT = (v == 2)
                        store.updateGlobalSettings()
                    }
                )
                HStack(spacing: 2) {
                    intPill(0, l10n.t("options.gfx.sharp"), binding)
                    intPill(1, l10n.t("options.gfx.bilinear"), binding)
                    intPill(2, l10n.t("options.gfx.crt"), binding)
                }
                .padding(2)
                .background(FRD.control, in: Capsule())
            }
            sep
            row(l10n.t("render.label"), hint: l10n.t("render.desc")) {
                let renderBinding = Binding<String>(
                    get: { store.metadata.defaultRenderMode },
                    set: { store.metadata.defaultRenderMode = $0; store.updateGlobalSettings() }
                )
                HStack(spacing: 2) {
                    strPill("classic", l10n.t("render.classic"), renderBinding)
                    strPill("gouache", l10n.t("render.gouache"), renderBinding)
                    strPill("hd2d", l10n.t("render.hd2d"), renderBinding)
                    strPill("gouache_hd2d", l10n.t("render.gouache_hd2d"), renderBinding)
                }
                .padding(2)
                .background(FRD.control, in: Capsule())
            }
            sep
            row(l10n.t("options.gfx.aspect"), hint: l10n.t("settings.display.aspect_desc")) {
                Toggle("", isOn: Binding(
                    get: { store.metadata.defaultAspectRatio },
                    set: { store.metadata.defaultAspectRatio = $0; store.updateGlobalSettings() }
                )).toggleStyle(.switch).labelsHidden().tint(FRD.accent)
            }
            sep
            row(l10n.t("options.gfx.fullscreen")) {
                Toggle("", isOn: Binding(
                    get: { store.metadata.defaultFullscreen },
                    set: { store.metadata.defaultFullscreen = $0; store.updateGlobalSettings() }
                )).toggleStyle(.switch).labelsHidden().tint(FRD.accent)
            }
        }
    }

    private var audioTab: some View {
        section(l10n.t("settings.audio.group")) {
            row(l10n.t("options.audio.midi")) {
                let drvBinding = Binding<String>(
                    get: { store.metadata.defaultMusicDriver },
                    set: { store.metadata.defaultMusicDriver = $0; store.updateGlobalSettings() }
                )
                HStack(spacing: 2) {
                    strPill("mt32", l10n.t("options.audio.mt32"), drvBinding)
                    strPill("fluidsynth", l10n.t("options.audio.fluidsynth"), drvBinding)
                    strPill("adlib", l10n.t("options.audio.adlib"), drvBinding)
                }
                .padding(2)
                .background(FRD.control, in: Capsule())
            }
            sep
            row(
                l10n.t("settings.audio.soundfont"),
                monoHint: store.metadata.defaultSoundFont.isEmpty ? l10n.t("settings.audio.soundfont_none") : Paths.abbreviateHome(store.metadata.defaultSoundFont)
            ) {
                smallBtn(l10n.t("settings.choose")) { pickSoundFont() }
            }
            sep
            row(l10n.t("options.audio.speech")) {
                let speechBinding = Binding<Int>(
                    get: { store.metadata.defaultSpeechMute ? 2 : (store.metadata.defaultSubtitles ? 0 : 1) },
                    set: { v in
                        store.metadata.defaultSubtitles = (v != 1)
                        store.metadata.defaultSpeechMute = (v == 2)
                        store.updateGlobalSettings()
                    }
                )
                HStack(spacing: 2) {
                    intPill(0, l10n.t("options.audio.both"), speechBinding)
                    intPill(1, l10n.t("options.audio.voice"), speechBinding)
                    intPill(2, l10n.t("options.audio.subs"), speechBinding)
                }
                .padding(2)
                .background(FRD.control, in: Capsule())
            }
            sep
            row(l10n.t("settings.mouse.f5"), hint: l10n.t("settings.mouse.f5.desc")) {
                mousePicker(store.metadata.buttonF5) { store.metadata.mouseF5 = $0; store.updateGlobalSettings() }
            }
            sep
            row(l10n.t("settings.mouse.panel"), hint: l10n.t("settings.mouse.panel.desc")) {
                mousePicker(store.metadata.buttonPanel) { store.metadata.mousePanel = $0; store.updateGlobalSettings() }
            }
            sep
            row(l10n.t("settings.translation"), hint: l10n.t("settings.translation.desc")) {
                Toggle("", isOn: Binding(
                    get: { store.metadata.translatesLive },
                    set: { store.metadata.liveTranslation = $0; store.updateGlobalSettings() }
                )).toggleStyle(.switch).labelsHidden().tint(FRD.accent)
            }
        }
    }

    private var updatesTab: some View {
        section(l10n.t("upd.title")) {
            row(l10n.t("upd.auto"), hint: l10n.t("upd.auto.desc")) {
                Toggle("", isOn: Binding(
                    get: { updater.autoUpdate },
                    set: { updater.autoUpdate = $0 }
                )).toggleStyle(.switch).labelsHidden().tint(FRD.accent)
            }
            sep
            row(updateStatusLine) {
                if case .available(let v) = updater.state {
                    Button {
                        Task { await updater.install(busy: store.runningTarget != nil) }
                    } label: {
                        Text(l10n.f("upd.install", v))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(FRD.onAccent)
                            .padding(.horizontal, 12)
                            .frame(height: 28)
                            .background(FRD.accent, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                    }
                    .buttonStyle(.plain)
                } else {
                    smallBtn(l10n.t("upd.check")) {
                        Task { await updater.check() }
                    }
                    .disabled(updater.state == .checking || updater.state == .downloading)
                }
            }
        }
    }

    private var updateStatusLine: String {
        switch updater.state {
        case .idle, .upToDate: return l10n.f("upd.uptodate", updater.currentVersion)
        case .checking: return l10n.t("upd.checking")
        case .available(let v): return l10n.f("upd.available", v)
        case .downloading: return l10n.t("upd.downloading")
        case .failed(let e): return e
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 11.5, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(FRD.textMuted)
                .padding(.leading, 4)
            VStack(spacing: 0) {
                content()
            }
            .background(FRD.card, in: RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous).strokeBorder(FRD.border, lineWidth: 0.5))
        }
    }

    private var sep: some View {
        Rectangle().fill(FRD.border).frame(height: 0.5)
    }

    private func row<C: View>(_ title: String, hint: String? = nil, monoHint: String? = nil, @ViewBuilder control: () -> C) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(FRD.text)
                if let hint {
                    Text(hint)
                        .font(.system(size: 11.5))
                        .foregroundStyle(FRD.textMuted)
                }
                if let monoHint {
                    Text(monoHint)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(FRD.accentText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer()
            control()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 44)
    }

    private func mousePicker(_ value: String, _ set: @escaping (String) -> Void) -> some View {
        Picker("", selection: Binding(get: { value }, set: set)) {
            ForEach(["none", "middle", "x1", "x2"], id: \.self) { Text(l10n.t("settings.mouse.\($0)")).tag($0) }
        }
        .labelsHidden()
        .frame(width: 180)
    }

    private func themePill(_ mode: ThemeMode, _ label: String) -> some View {
        let on = store.metadata.theme == mode
        return Button { store.setTheme(mode) } label: {
            Text(label)
                .font(.system(size: 12, weight: on ? .semibold : .medium))
                .foregroundStyle(on ? FRD.onAccent : FRD.textMuted)
                .padding(.horizontal, 11)
                .frame(height: 26)
                .background(on ? FRD.accent : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func strPill(_ value: String, _ label: String, _ binding: Binding<String>) -> some View {
        let on = binding.wrappedValue == value
        return Button { binding.wrappedValue = value } label: {
            Text(label)
                .font(.system(size: 11.5, weight: on ? .semibold : .medium))
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(on ? FRD.onAccent : FRD.textMuted)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(on ? FRD.accent : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func intPill(_ value: Int, _ label: String, _ binding: Binding<Int>) -> some View {
        let on = binding.wrappedValue == value
        return Button { binding.wrappedValue = value } label: {
            Text(label)
                .font(.system(size: 11.5, weight: on ? .semibold : .medium))
                .foregroundStyle(on ? FRD.onAccent : FRD.textMuted)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(on ? FRD.accent : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func smallBtn(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(FRD.text)
                .padding(.horizontal, 11)
                .frame(height: 28)
                .background(FRD.control, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func pickDir(isSaves: Bool) {
        let p = NSOpenPanel()
        p.canChooseDirectories = true
        p.canChooseFiles = false
        if p.runModal() == .OK, let u = p.url {
            if isSaves {
                store.metadata.savesDir = u.path
                store.updateGlobalSettings()
                store.refreshAllSaves()
            } else {
                store.metadata.gamesDir = u.path
                store.updateGlobalSettings()
                Task { await store.autoScanAndConfigureFolder(u, notifyIfEmpty: true) }
            }
        }
    }

    private func pickSoundFont() {
        let p = NSOpenPanel()
        p.canChooseFiles = true
        p.canChooseDirectories = false
        if p.runModal() == .OK, let u = p.url {
            store.metadata.defaultSoundFont = u.path
            store.updateGlobalSettings()
        }
    }
}
