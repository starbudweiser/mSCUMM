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
    @State private var filterChoice: Int // 0 sharp, 1 bilinear, 2 crt
    @State private var renderMode: String
    @State private var aspectRatio: Bool
    @State private var fullscreen: Bool
    @State private var musicDriver: String
    @State private var speechMode: Int // 0 both, 1 voice, 2 subs
    @State private var cdPaths: [String]

    init(game: ScummGame) {
        self.game = game
        let s = LibraryStore.shared.metadata
        _gfxMode = State(initialValue: game.overrides.gfxMode ?? s.defaultGfxMode)
        let crt = (game.overrides.shader?.isEmpty == false) || (game.overrides.shader == nil && s.defaultCRT)
        let filt = game.overrides.filtering ?? s.defaultFiltering
        _filterChoice = State(initialValue: crt ? 2 : (filt ? 1 : 0))
        _renderMode = State(initialValue: game.overrides.renderMode ?? s.defaultRenderMode)
        _aspectRatio = State(initialValue: game.overrides.aspectRatio ?? s.defaultAspectRatio)
        _fullscreen = State(initialValue: game.overrides.fullscreen ?? s.defaultFullscreen)
        _musicDriver = State(initialValue: game.overrides.musicDriver ?? s.defaultMusicDriver)
        let subs = game.overrides.subtitles ?? s.defaultSubtitles
        let mute = game.overrides.speechMute ?? s.defaultSpeechMute
        _speechMode = State(initialValue: mute ? 2 : (subs ? 0 : 1))
        _cdPaths = State(initialValue: game.overrides.cdPaths ?? [])
    }

    var body: some View {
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
                    intPillToggle(
                        options: [(0, l10n.t("options.gfx.sharp")), (1, l10n.t("options.gfx.bilinear")), (2, l10n.t("options.gfx.crt"))],
                        selection: $filterChoice
                    )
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

                Button {
                    let overrides = GameOverrides(
                        gfxMode: gfxMode,
                        stretchMode: filterChoice == 0 ? "pixel-perfect" : "fit",
                        filtering: filterChoice == 1,
                        shader: filterChoice == 2 ? "crt-lottes" : "",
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
                        cdPaths: cdPaths.isEmpty ? nil : cdPaths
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
            }
        }
        .padding(24)
        }
        .frame(width: 580)
        .frame(maxHeight: 620)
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
