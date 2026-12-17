import mSCUMMCore
import SwiftUI

struct SidebarView: View {
    @Bindable var store = LibraryStore.shared
    var l10n = L10n.shared
    let onOpenSettings: () -> Void

    private let engineColumns = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Logo officiel complet ScummVM
            if let logo = FRD.bundledImage("scummvm-logo") {
                VStack(spacing: 8) {
                    Image(nsImage: logo)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 36)
                        .frame(maxWidth: .infinity)
                    Rectangle()
                        .fill(FRD.border)
                        .frame(height: 0.5)
                }
                .padding(.top, 2)
            }

            // Section Bibliothèque
            VStack(alignment: .leading, spacing: 2) {
                Text(l10n.t("sidebar.library").uppercased())
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(FRD.textMuted)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 4)

                navRow(
                    icon: "square.grid.2x2",
                    title: l10n.t("sidebar.all"),
                    count: store.games.count,
                    selected: store.sidebarFilter == .all
                ) { store.sidebarFilter = .all }

                navRow(
                    icon: "star",
                    title: l10n.t("sidebar.favorites"),
                    count: store.favoritesCount,
                    selected: store.sidebarFilter == .favorites
                ) { store.sidebarFilter = .favorites }

                navRow(
                    icon: "clock",
                    title: l10n.t("sidebar.recent"),
                    count: store.recentCount,
                    selected: store.sidebarFilter == .recent
                ) { store.sidebarFilter = .recent }
            }

            // Grille symétrique 2×3 moteurs (zéro ligne orpheline, aplat plein sans contour)
            VStack(alignment: .leading, spacing: 6) {
                Text(l10n.t("sidebar.engines").uppercased())
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(FRD.textMuted)
                    .padding(.horizontal, 8)

                LazyVGrid(columns: engineColumns, spacing: 6) {
                    enginePill(title: l10n.t("sidebar.engine.all"), selected: store.engineFilter == nil) {
                        store.engineFilter = nil
                    }
                    ForEach([EngineCategory.scumm, .sci, .revolution, .grim, .mohawk]) { cat in
                        enginePill(title: cat.rawValue, selected: store.engineFilter == cat) {
                            store.engineFilter = (store.engineFilter == cat) ? nil : cat
                        }
                    }
                }
            }

            Spacer(minLength: 4)

            // Encart dossier local centré (règle Socle « Encarts de résumé centrés »)
            VStack(spacing: 6) {
                Text(l10n.t("sidebar.folder").uppercased())
                    .font(.system(size: 10.5, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(FRD.textMuted)
                Text(store.gamesFolderDisplay)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(FRD.accentText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(store.metadata.gamesDir ?? "")
                Button {
                    if let dir = store.metadata.gamesDir, !dir.isEmpty {
                        Task { await store.autoScanAndConfigureFolder(URL(fileURLWithPath: dir), notifyIfEmpty: true) }
                    } else {
                        store.chooseGamesFolderAndScan()
                    }
                } label: {
                    HStack(spacing: 5) {
                        if store.isAutoDetecting {
                            ProgressView()
                                .controlSize(.mini)
                                .frame(width: 11, height: 11)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        Text(l10n.t("sidebar.scan_folder"))
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(FRD.text)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(FRD.control, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(store.isAutoDetecting)
            }
            .multilineTextAlignment(.center)
            .padding(.vertical, 11)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity)
            .background(FRD.card, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous)
                    .strokeBorder(FRD.border, lineWidth: 0.5)
            )

            // Pied de barre latérale
            HStack(spacing: 8) {
                Button {
                    store.chooseGamesFolderAndScan()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(FRD.accentText)
                        Text(l10n.t("sidebar.add_game"))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(FRD.text)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(FRD.control, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(action: onOpenSettings) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(FRD.textMuted)
                        .frame(width: 34, height: 34)
                        .background(FRD.control, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(l10n.t("sidebar.settings"))
                .accessibilityLabel(l10n.t("sidebar.settings"))
            }
        }
        .padding(12)
        .frame(maxHeight: .infinity)
        .background(FRD.raised, in: RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous)
                .strokeBorder(FRD.border, lineWidth: 0.5)
        )
    }

    private func navRow(icon: String, title: String, count: Int, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(selected ? FRD.accentText : FRD.textMuted)
                    .frame(width: 16)
                Text(title)
                    .font(.system(size: 13, weight: selected ? .semibold : .medium))
                    .foregroundStyle(FRD.text)
                    .lineLimit(1)
                Spacer()
                Text("\(count)")
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(FRD.textMuted)
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(selected ? FRD.selected : Color.clear, in: RoundedRectangle(cornerRadius: FRD.radiusRow, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func enginePill(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? FRD.onAccent : FRD.text)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .background(selected ? FRD.accent : FRD.control, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
