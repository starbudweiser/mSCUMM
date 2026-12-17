import AppKit
import mSCUMMCore
import SwiftUI

struct GameDetailView: View {
    @Bindable var store = LibraryStore.shared
    var l10n = L10n.shared
    @State private var confirmRemove = false

    var body: some View {
        Group {
            if let game = store.selectedGame {
                detailContent(for: game)
            } else {
                VStack {
                    Spacer()
                    Text(l10n.t("detail.select_prompt"))
                        .font(.system(size: 13))
                        .foregroundStyle(FRD.textMuted)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(16)
        .frame(maxHeight: .infinity)
        .confirmationDialog(l10n.t("detail.remove.confirm"), isPresented: $confirmRemove, titleVisibility: .visible) {
            Button(l10n.t("detail.remove"), role: .destructive) {
                if let g = store.selectedGame { store.removeGame(g.target) }
            }
            Button(l10n.t("options.cancel"), role: .cancel) {}
        }
        .background(FRD.raised, in: RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous)
                .strokeBorder(FRD.border, lineWidth: 0.5)
        )
    }

    private func detailContent(for game: ScummGame) -> some View {
        let saves = store.savesByTarget[game.target] ?? []
        let latestSlot = saves.first
        let isFav = store.isFavorite(game.target)
        let isRunning = store.runningTarget == game.target

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // En-tête jeu
                HStack(spacing: 12) {
                    Text(game.monogram)
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundStyle(game.category.pastel.ink)
                        .frame(width: 54, height: 54)
                        .background(game.category.pastel.fill, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        Text(game.title)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(FRD.text)
                            .lineLimit(2)
                        Text("\(game.platform.uppercased()) · \(game.language)")
                            .font(.system(size: 12))
                            .foregroundStyle(FRD.textMuted)
                    }
                }

                // Bouton principal + Favori
                HStack(spacing: 8) {
                    Button {
                        store.launch(game, saveSlot: latestSlot?.slot)
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: isRunning ? "hourglass" : "play.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text(
                                isRunning
                                    ? l10n.t("detail.stop")
                                    : (latestSlot.map { l10n.f("detail.resume", $0.slot) } ?? l10n.t("detail.launch"))
                            )
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                        }
                        .foregroundStyle(FRD.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(FRD.accent, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(store.runningTarget != nil || !store.engineAvailable)
                    .opacity((store.runningTarget != nil || !store.engineAvailable) ? 0.45 : 1)
                    .keyboardShortcut(.defaultAction)

                    Button {
                        store.toggleFavorite(game.target)
                    } label: {
                        Image(systemName: isFav ? "star.fill" : "star")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(isFav ? FRD.accentText : FRD.textMuted)
                            .frame(width: 38, height: 38)
                            .background(isFav ? FRD.selected : FRD.control, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help(isFav ? l10n.t("detail.favorite.remove") : l10n.t("detail.favorite.add"))
                    .accessibilityLabel(isFav ? l10n.t("detail.favorite.remove") : l10n.t("detail.favorite.add"))
                    .keyboardShortcut("d", modifiers: .command)
                }

                // Où j'en étais ?
                let views = SaveScanner.recentViews(for: game.target, in: store.savesURL)
                if !views.isEmpty {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(l10n.t("detail.views.title").uppercased())
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(0.5)
                            .foregroundStyle(FRD.textMuted)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible())], spacing: 8) {
                            ForEach(views) { view in
                                Button {
                                    store.launch(game, saveSlot: view.slot)
                                } label: {
                                    VStack(spacing: 3) {
                                        if let image = NSImage(contentsOf: view.fileURL) {
                                            Image(nsImage: image)
                                                .resizable()
                                                .aspectRatio(contentMode: .fit)
                                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                        }
                                        Text(Self.shortDate(view.date))
                                            .font(.system(size: 10.5).monospacedDigit())
                                            .foregroundStyle(FRD.textMuted)
                                    }
                                }
                                .buttonStyle(.plain)
                                .disabled(store.runningTarget != nil)
                            }
                        }
                    }
                }

                // Carte Sauvegardes locales
                VStack(alignment: .leading, spacing: 7) {
                    Text(l10n.t("detail.saves.title").uppercased())
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(FRD.textMuted)

                    if saves.isEmpty {
                        Text(l10n.t("detail.saves.empty"))
                            .font(.system(size: 12))
                            .foregroundStyle(FRD.textMuted)
                            .padding(.vertical, 2)
                    } else {
                        ForEach(saves.prefix(4)) { save in
                            Button {
                                store.launch(game, saveSlot: save.slot)
                            } label: {
                                HStack(spacing: 8) {
                                    Text("Slot \(save.slot) — \(save.name)")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(FRD.text)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                    Spacer()
                                    Text(Self.shortDate(save.date))
                                        .font(.system(size: 11).monospacedDigit())
                                        .foregroundStyle(FRD.textMuted)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(FRD.control, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .disabled(store.runningTarget != nil)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(FRD.card, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous)
                        .strokeBorder(FRD.border, lineWidth: 0.5)
                )

                // Carte Configuration du jeu
                VStack(alignment: .leading, spacing: 7) {
                    Text(l10n.t("detail.config.title").uppercased())
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(FRD.textMuted)

                    let match = OptimalConfigDatabase.shared.resolve(engineID: game.engineID, gameID: game.gameID)
                    let badgeKey = match.kind == .exact ? "autoconfig.badge.exact" : (match.kind == .engine ? "autoconfig.badge.engine" : "autoconfig.badge.fallback")

                    kvRow(l10n.t("detail.config.engine"), game.engineDisplay)
                    kvRow(l10n.t("detail.config.display"), displaySummary(for: game))
                    kvRow(l10n.t("detail.config.audio"), audioSummary(for: game))
                    kvRow(l10n.t("detail.config.folder"), Paths.abbreviateHome(game.path), monoAccent: true)

                    Text("\(l10n.t(badgeKey)) · \(match.profile.label)")
                        .font(.system(size: 11))
                        .foregroundStyle(FRD.ok)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)

                    VStack(spacing: 6) {
                        Button {
                            store.applyOptimalConfig(for: game.target)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "wand.and.stars")
                                    .font(.system(size: 11, weight: .semibold))
                                Text(l10n.t("autoconfig.button"))
                                    .font(.system(size: 12, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(FRD.accentText)
                            .frame(maxWidth: .infinity)
                            .frame(height: 28)
                            .background(FRD.selected, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        HStack(spacing: 6) {
                            Button {
                                store.optionsGameTarget = game.target
                            } label: {
                                Text(l10n.t("detail.options"))
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(FRD.text)
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 28)
                                    .background(FRD.control, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                            }
                            .buttonStyle(.plain)

                            Menu {
                                Button(l10n.t("detail.reveal")) {
                                    NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: game.path)
                                }
                                Divider()
                                Button(l10n.t("detail.remove"), role: .destructive) {
                                    confirmRemove = true
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(FRD.textMuted)
                                    .frame(width: 30, height: 28)
                                    .background(FRD.control, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                            }
                            .menuStyle(.borderlessButton)
                            .accessibilityLabel(l10n.t("a11y.more"))
                            .menuIndicator(.hidden)
                            .frame(width: 30, height: 28)
                        }
                    }
                    .padding(.top, 4)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(FRD.card, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous)
                        .strokeBorder(FRD.border, lineWidth: 0.5)
                )
            }
        }
        .scrollIndicators(.automatic)
    }

    private func kvRow(_ key: String, _ value: String, monoAccent: Bool = false) -> some View {
        HStack(spacing: 10) {
            Text(key)
                .font(.system(size: 12))
                .foregroundStyle(FRD.textMuted)
            Spacer()
            Text(value)
                .font(monoAccent ? .system(size: 11, weight: .semibold, design: .monospaced) : .system(size: 12, weight: .semibold))
                .foregroundStyle(monoAccent ? FRD.accentText : FRD.text)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(value)
        }
    }

    private func displaySummary(for game: ScummGame) -> String {
        let render = game.overrides.renderMode ?? store.metadata.defaultRenderMode
        let crt = (game.overrides.shader?.isEmpty == false) || (game.overrides.shader == nil && store.metadata.defaultCRT)
        let filt = game.overrides.filtering ?? store.metadata.defaultFiltering
        let aspect = game.overrides.aspectRatio ?? store.metadata.defaultAspectRatio
        let mode: String
        switch render {
        case "gouache": mode = l10n.t("render.gouache")
        case "hd2d": mode = l10n.t("render.hd2d")
        case "gouache_hd2d": mode = l10n.t("render.gouache_hd2d")
        default:
            mode = crt ? l10n.t("options.gfx.crt") : (filt ? l10n.t("options.gfx.bilinear") : l10n.t("options.gfx.sharp"))
        }
        return aspect ? "\(mode) · 4:3" : mode
    }

    private func audioSummary(for game: ScummGame) -> String {
        let drv = game.overrides.musicDriver ?? store.metadata.defaultMusicDriver
        switch drv {
        case "mt32": return l10n.t("options.audio.mt32")
        case "fluidsynth": return l10n.t("options.audio.fluidsynth")
        case "adlib": return l10n.t("options.audio.adlib")
        default: return l10n.t("options.audio.auto")
        }
    }

    private static func shortDate(_ date: Date) -> String {
        // Follows the app language, not the system one ("yesterday" must not appear in French inside an English UI).
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: L10n.shared.activeCode)
        fmt.doesRelativeDateFormatting = true
        fmt.dateStyle = .short
        fmt.timeStyle = .none
        return fmt.string(from: date)
    }
}
