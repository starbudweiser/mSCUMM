import mSCUMMCore
import SwiftUI

struct GameListView: View {
    @Bindable var store = LibraryStore.shared
    var l10n = L10n.shared
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var searchFocused: Bool

    private var isDark: Bool { colorScheme == .dark }

    private func countLabel(_ n: Int) -> String {
        if n == 0 { return l10n.t("library.count.zero") }
        if n == 1 { return l10n.t("library.count.one") }
        return l10n.f("library.count.many", n)
    }

    private var sortLabel: String {
        switch store.sortMode {
        case .recent: return l10n.t("library.sort.recent")
        case .alpha: return l10n.t("library.sort.alpha")
        case .engine: return l10n.t("library.sort.engine")
        }
    }

    var body: some View {
        // Filtre et tri calculés une seule fois par rendu.
        let shown = store.filteredGames
        let selectedTarget = store.selectedTarget
        return VStack(alignment: .leading, spacing: 12) {
            // En-tête
            HStack(alignment: .center, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(l10n.t("library.title"))
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(FRD.text)
                    Text(countLabel(shown.count))
                        .font(.system(size: 12.5).monospacedDigit())
                        .foregroundStyle(FRD.textMuted)
                }
                Spacer()
                viewModeSegment
            }

            // Barre de recherche + Tri
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13))
                        .foregroundStyle(FRD.textMuted)
                    TextField(l10n.t("library.search"), text: $store.searchText)
                        .focused($searchFocused)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .foregroundStyle(FRD.text)
                    if !store.searchText.isEmpty {
                        Button {
                            store.searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(FRD.textMuted)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(l10n.t("a11y.clear"))
                    }
                    // ⌘F place le curseur dans la recherche.
                    Button("") { searchFocused = true }
                        .keyboardShortcut("f", modifiers: .command)
                        .opacity(0)
                        .frame(width: 0, height: 0)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(FRD.control, in: Capsule())

                Button {
                    store.sortMode = store.sortMode.next
                } label: {
                    HStack(spacing: 5) {
                        Text(sortLabel)
                            .font(.system(size: 12.5, weight: .medium))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(FRD.text)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(FRD.control, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            // Contenu : vide, aucun résultat, liste ou grille
            if store.games.isEmpty {
                emptyState
            } else if shown.isEmpty {
                Spacer()
                Text(l10n.t("library.no_match"))
                    .font(.system(size: 13))
                    .foregroundStyle(FRD.textMuted)
                    .frame(maxWidth: .infinity)
                Spacer()
            } else {
                ScrollView {
                    if store.viewMode == .list {
                        LazyVStack(spacing: 4) {
                            ForEach(shown) { game in
                                gameRow(game, selected: selectedTarget == game.target)
                            }
                        }
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                            ForEach(shown) { game in
                                gameGridCard(game, selected: selectedTarget == game.target)
                            }
                        }
                    }
                }
                .scrollIndicators(.automatic)
            }

            // Pied de carte
            VStack(spacing: 6) {
                Rectangle().fill(FRD.border).frame(height: 0.5)
                HStack {
                    Text(l10n.f("library.footer.shown", shown.count, store.games.count))
                        .monospacedDigit()
                    Spacer()
                    Text(l10n.t("library.footer.arch"))
                }
                .font(.system(size: 11.5))
                .foregroundStyle(FRD.textMuted)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(FRD.card, in: RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: FRD.radiusPanel, style: .continuous)
                .strokeBorder(FRD.border, lineWidth: 0.5)
        )
    }

    private var viewModeSegment: some View {
        HStack(spacing: 2) {
            segButton(title: l10n.t("library.view.list"), active: store.viewMode == .list) {
                store.viewMode = .list
            }
            segButton(title: l10n.t("library.view.grid"), active: store.viewMode == .grid) {
                store.viewMode = .grid
            }
        }
        .padding(2)
        .background(FRD.control, in: Capsule())
    }

    private func segButton(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: active ? .semibold : .medium))
                .foregroundStyle(active ? FRD.onAccent : FRD.textMuted)
                .padding(.horizontal, 12)
                .frame(height: 26)
                .background(active ? FRD.accent : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func gameRow(_ game: ScummGame, selected: Bool) -> some View {
        let savesCount = store.savesByTarget[game.target]?.count ?? 0
        let subParts = [
            game.platform.uppercased(),
            game.language,
            savesCount == 1 ? l10n.t("library.saves.one") : (savesCount > 1 ? l10n.f("library.saves.short", savesCount) : nil),
        ].compactMap { $0 }.joined(separator: " · ")

        return Button {
            store.selectedTarget = game.target
        } label: {
            HStack(spacing: 12) {
                Text(game.monogram)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(game.category.pastel.ink)
                    .frame(width: 40, height: 40)
                    .background(game.category.pastel.fill, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(game.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(FRD.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .layoutPriority(1)
                        .help(game.title)
                    Text(subParts)
                        .font(.system(size: 12))
                        .foregroundStyle(FRD.textMuted)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(game.category.label(l10n))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(game.category.pastel.tagForeground(isDark: isDark))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(game.category.pastel.tagBackground(isDark: isDark), in: Capsule())
                    Text(store.formattedPlaytime(game.target))
                        .font(.system(size: 11.5).monospacedDigit())
                        .foregroundStyle(FRD.textMuted)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(selected ? FRD.selected : Color.clear, in: RoundedRectangle(cornerRadius: FRD.radiusRow, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onTapGesture(count: 2) {
            store.selectedTarget = game.target
            let latestSlot = store.savesByTarget[game.target]?.first?.slot
            store.launch(game, saveSlot: latestSlot)
        }
    }

    private func gameGridCard(_ game: ScummGame, selected: Bool) -> some View {
        return Button {
            store.selectedTarget = game.target
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Text(game.monogram)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(game.category.pastel.ink)
                        .frame(width: 42, height: 42)
                        .background(game.category.pastel.fill, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(game.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(FRD.text)
                            .lineLimit(1)
                            .help(game.title)
                        Text("\(game.platform.uppercased()) · \(game.language)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(FRD.textMuted)
                            .lineLimit(1)
                    }
                }
                HStack {
                    Text(game.category.label(l10n))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(game.category.pastel.tagForeground(isDark: isDark))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(game.category.pastel.tagBackground(isDark: isDark), in: Capsule())
                    Spacer()
                    Text(store.formattedPlaytime(game.target))
                        .font(.system(size: 11.5).monospacedDigit())
                        .foregroundStyle(FRD.textMuted)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? FRD.selected : FRD.raised, in: RoundedRectangle(cornerRadius: FRD.radiusRow, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Spacer()
            if let logo = FRD.bundledImage("scummvm-icon") {
                Image(nsImage: logo)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 56, height: 56)
            }
            Text(l10n.t("library.empty.title"))
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(FRD.text)
            Text(l10n.t("library.empty.body"))
                .font(.system(size: 13))
                .foregroundStyle(FRD.textMuted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            Button {
                store.chooseGamesFolderAndScan()
            } label: {
                Text(l10n.t("library.empty.action"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(FRD.onAccent)
                    .padding(.horizontal, 18)
                    .frame(height: 36)
                    .background(FRD.accent, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}
