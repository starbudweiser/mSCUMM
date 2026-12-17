import AppKit
import mSCUMMCore
import SwiftUI
import UniformTypeIdentifiers

struct GameOptionsSheet: View {
    let game: ScummGame
    @Bindable var store = LibraryStore.shared
    var l10n = L10n.shared
    @Environment(\.dismiss) private var dismiss

    @State private var gfxMode: String
    @State private var filterChoice: Int // 0 sharp, 1 bilinear, 2 xBRZ, 3 ScaleFX, 4 CRT Lottes, 5 CRT Geom, 6 Cartoon
    @State private var scalerChoice: String // "normal|1", "hq|2", "hq|3", ...
    @State private var renderMode: String
    @State private var aspectRatio: Bool
    @State private var fullscreen: Bool
    @State private var musicDriver: String
    @State private var speechMode: Int // 0 both, 1 voice, 2 subs
    @State private var cdPaths: [String]
    @State private var originalGui: Bool

    init(game: ScummGame) {
        self.game = game
        let s = LibraryStore.shared.metadata
        _gfxMode = State(initialValue: game.overrides.gfxMode ?? s.defaultGfxMode)
        let sh = game.overrides.shader ?? (s.defaultCRT ? "crt/crt-lottes.glslp" : "")
        let filt = game.overrides.filtering ?? s.defaultFiltering
        let fc: Int
        if sh.contains("xbrz") { fc = 2 }
        else if sh.contains("scalefx") { fc = 3 }
        else if sh.contains("crt-lottes") { fc = 4 }
        else if sh.contains("crt-geom") { fc = 5 }
        else if sh.contains("advcartoon") { fc = 6 }
        else if !sh.isEmpty { fc = 4 }
        else { fc = filt ? 1 : 0 }
        _filterChoice = State(initialValue: fc)
        let sc = game.overrides.scaler ?? "normal"
        let sf = game.overrides.scaleFactor ?? (sc == "normal" ? 1 : 2)
        _scalerChoice = State(initialValue: "\(sc)|\(sf)")
        _renderMode = State(initialValue: game.overrides.renderMode ?? s.defaultRenderMode)
        _aspectRatio = State(initialValue: game.overrides.aspectRatio ?? s.defaultAspectRatio)
        _fullscreen = State(initialValue: game.overrides.fullscreen ?? s.defaultFullscreen)
        _musicDriver = State(initialValue: game.overrides.musicDriver ?? s.defaultMusicDriver)
        let subs = game.overrides.subtitles ?? s.defaultSubtitles
        let mute = game.overrides.speechMute ?? s.defaultSpeechMute
        _speechMode = State(initialValue: mute ? 2 : (subs ? 0 : 1))
        _cdPaths = State(initialValue: game.overrides.cdPaths ?? [])
        _originalGui = State(initialValue: game.overrides.originalGui ?? false)
    }

    @State private var contentHeight: CGFloat = 560

    var body: some View {
        VStack(spacing: 0) {
        ScrollView {
        VStack(alignment: .leading, spacing: 16) {
            Text(l10n.f("options.title", game.title))
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(FRD.text)

            VStack(spacing: 0) {
                optionRow(l10n.t("options.gfx.mode")) {
                    pillToggle(
                        options: [("opengl", l10n.t("options.gfx.opengl")), ("surfacesdl", l10n.t("options.gfx.software"))],
                        selection: $gfxMode
                    )
                }
                divider
                optionRow(l10n.t("options.gfx.filter")) {
                    Picker("", selection: $filterChoice) {
                        Text(l10n.t("options.gfx.sharp")).tag(0)
                        Text(l10n.t("options.gfx.bilinear")).tag(1)
                        Text(l10n.t("options.gfx.xbrz")).tag(2)
                        Text(l10n.t("options.gfx.scalefx")).tag(3)
                        Text(l10n.t("options.gfx.crt")).tag(4)
                        Text(l10n.t("options.gfx.crt_geom")).tag(5)
                        Text(l10n.t("options.gfx.cartoon")).tag(6)
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
                divider
                optionRow(l10n.t("options.gfx.scaler")) {
                    Picker("", selection: $scalerChoice) {
                        Text(l10n.t("options.gfx.scaler.normal")).tag("normal|1")
                        Text("HQ2x").tag("hq|2")
                        Text("HQ3x").tag("hq|3")
                        Text("AdvMAME 2×").tag("advmame|2")
                        Text("AdvMAME 3×").tag("advmame|3")
                        Text("SuperEagle").tag("supereagle|2")
                        Text("2×SaI").tag("sai|2")
                        Text("Super2×SaI").tag("supersai|2")
                        Text("TV 2×").tag("tv|2")
                        Text("DotMatrix").tag("dotmatrix|2")
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
                divider
                optionRow(l10n.t("render.label")) {
                    pillToggle(
                        options: [
                            ("classic", l10n.t("render.classic")),
                            ("gouache", l10n.t("render.gouache")),
                            ("hd2d", l10n.t("render.hd2d")),
                            ("gouache_hd2d", l10n.t("render.gouache_hd2d")),
                        ],
                        selection: $renderMode
                    )
                }
                divider
                optionRow(l10n.t("options.gfx.aspect")) {
                    Toggle("", isOn: $aspectRatio).toggleStyle(.switch).labelsHidden().tint(FRD.accent)
                }
                divider
                optionRow(l10n.t("options.gfx.fullscreen")) {
                    Toggle("", isOn: $fullscreen).toggleStyle(.switch).labelsHidden().tint(FRD.accent)
                }
                if game.gameMenuConfigKey != nil {
                    divider
                    optionRow(l10n.t("options.gfx.game_menus")) {
                        intPillToggle(
                            options: [(0, l10n.t("options.gfx.game_menus.modern")), (1, l10n.t("options.gfx.game_menus.original"))],
                            selection: Binding(
                                get: { originalGui ? 1 : 0 },
                                set: { originalGui = ($0 == 1) }
                            )
                        )
                    }
                }
                divider
                optionRow(l10n.t("options.audio.midi")) {
                    pillToggle(
                        options: [
                            ("mt32", l10n.t("options.audio.mt32")),
                            ("fluidsynth", l10n.t("options.audio.fluidsynth")),
                            ("adlib", l10n.t("options.audio.adlib")),
                        ],
                        selection: $musicDriver
                    )
                }
                divider
                optionRow(l10n.t("options.audio.speech")) {
                    intPillToggle(
                        options: [(0, l10n.t("options.audio.both")), (1, l10n.t("options.audio.voice")), (2, l10n.t("options.audio.subs"))],
                        selection: $speechMode
                    )
                }
            }
            .background(FRD.raised, in: RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous).strokeBorder(FRD.border, lineWidth: 0.5))

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(l10n.t("options.cd.section"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(FRD.textMuted)
                    Spacer()
                    Button {
                        let found = store.discoverMultiCdPaths(for: game.path)
                        for p in found where !cdPaths.contains(p) { cdPaths.append(p) }
                    } label: {
                        Text(l10n.t("options.cd.detect"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(FRD.accentText)
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(FRD.control, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button { pickCdFolders() } label: {
                        Text(l10n.t("options.cd.add_folder"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(FRD.text)
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(FRD.control, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button { pickCdImages() } label: {
                        Text(l10n.t("options.cd.add_image"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(FRD.text)
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(FRD.control, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                if cdPaths.isEmpty {
                    Text(l10n.t("options.cd.empty"))
                        .font(.system(size: 11.5))
                        .foregroundStyle(FRD.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(spacing: 4) {
                        ForEach(Array(cdPaths.enumerated()), id: \.offset) { idx, path in
                            HStack(spacing: 8) {
                                Text("CD \(idx + 1)")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(FRD.onAccent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(FRD.accent, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                                Text(URL(fileURLWithPath: path).lastPathComponent)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(FRD.text)
                                    .lineLimit(1)
                                    .help(path)
                                Spacer()
                                Button {
                                    cdPaths.remove(at: idx)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(FRD.textMuted)
                                        .frame(width: 22, height: 22)
                                        .background(FRD.control, in: Circle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(l10n.t("a11y.remove_disc"))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(FRD.control.opacity(0.6), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
            }
            .padding(12)
            .background(FRD.raised, in: RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous).strokeBorder(FRD.border, lineWidth: 0.5))

        }
        .padding(24)
        .background(GeometryReader { geo in
            Color.clear
                .onAppear { contentHeight = geo.size.height }
                .onChange(of: geo.size.height) { _, h in contentHeight = h }
        })
        }
        // Toute la hauteur utile du contenu, dans la limite de l'écran ; les boutons restent visibles.
        .frame(height: min(contentHeight, (NSScreen.main?.visibleFrame.height ?? 800) - 180))
        Rectangle().fill(FRD.border).frame(height: 0.5)
            HStack {
                Button {
                    store.updateOverrides(for: game.target, overrides: GameOverrides())
                    dismiss()
                } label: {
                    Text(l10n.t("options.reset"))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(FRD.textMuted)
                }
                .buttonStyle(.plain)

                Spacer()

                Button { dismiss() } label: {
                    Text(l10n.t("options.cancel"))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(FRD.text)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(FRD.control, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)

                Button {
                    let shaderPath: String = switch filterChoice {
                    case 2: "xbrz/xbrz-freescale.glslp"
                    case 3: "scalefx/scalefx.glslp"
                    case 4: "crt/crt-lottes.glslp"
                    case 5: "crt/crt-geom.glslp"
                    case 6: "cel/advcartoon.glslp"
                    default: ""
                    }
                    let scalerParts = scalerChoice.split(separator: "|")
                    let scalerName = scalerParts.first.map(String.init) ?? "normal"
                    let scaleFac = scalerParts.dropFirst().first.flatMap { Int($0) } ?? 1
                    let overrides = GameOverrides(
                        gfxMode: gfxMode,
                        stretchMode: filterChoice == 0 ? "pixel-perfect" : "fit",
                        filtering: filterChoice == 1,
                        shader: shaderPath,
                        scaler: scalerName,
                        scaleFactor: scaleFac,
                        renderMode: renderMode,
                        aspectRatio: aspectRatio,
                        fullscreen: fullscreen,
                        musicDriver: musicDriver,
                        subtitles: speechMode != 1,
                        speechMute: speechMode == 2,
                        talkspeed: game.overrides.talkspeed,
                        enableGS: game.overrides.enableGS,
                        autoConfigured: game.overrides.autoConfigured,
                        profileVersion: game.overrides.profileVersion,
                        cdPaths: cdPaths.isEmpty ? nil : cdPaths,
                        originalGui: game.gameMenuConfigKey != nil ? originalGui : nil
                    )
                    store.updateOverrides(for: game.target, overrides: overrides)
                    dismiss()
                } label: {
                    Text(l10n.t("options.save"))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(FRD.onAccent)
                        .padding(.horizontal, 16)
                        .frame(height: 34)
                        .background(FRD.accent, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
            }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        }
        .frame(width: 580)
        .background(FRD.card)
    }

    private func pickCdFolders() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: game.path)
        if panel.runModal() == .OK {
            let fm = FileManager.default
            for url in panel.urls {
                let p = url.standardizedFileURL.path
                if fm.fileExists(atPath: p), !cdPaths.contains(p) {
                    cdPaths.append(p)
                }
            }
        }
    }

    private func pickCdImages() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: game.path)
        panel.allowedContentTypes = [
            UTType(filenameExtension: "iso"),
            UTType(filenameExtension: "bin"),
        ].compactMap { $0 }
        if panel.runModal() == .OK {
            let fm = FileManager.default
            for url in panel.urls {
                let p = url.standardizedFileURL.path
                if fm.fileExists(atPath: p), !cdPaths.contains(p) {
                    cdPaths.append(p)
                }
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(FRD.border).frame(height: 0.5)
    }

    private func optionRow<C: View>(_ title: String, @ViewBuilder control: () -> C) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(FRD.text)
            Spacer()
            control()
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
    }

    private func pillToggle(options: [(String, String)], selection: Binding<String>) -> some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { val, label in
                let on = selection.wrappedValue == val
                Button { selection.wrappedValue = val } label: {
                    Text(label)
                        .font(.system(size: 11.5, weight: on ? .semibold : .medium))
                        .foregroundStyle(on ? FRD.onAccent : FRD.textMuted)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(on ? FRD.accent : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(FRD.control, in: Capsule())
    }

    private func intPillToggle(options: [(Int, String)], selection: Binding<Int>) -> some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { val, label in
                let on = selection.wrappedValue == val
                Button { selection.wrappedValue = val } label: {
                    Text(label)
                        .font(.system(size: 11.5, weight: on ? .semibold : .medium))
                        .foregroundStyle(on ? FRD.onAccent : FRD.textMuted)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(on ? FRD.accent : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(FRD.control, in: Capsule())
    }
}
