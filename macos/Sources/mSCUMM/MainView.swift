import mSCUMMCore
import SwiftUI

struct MainView: View {
    @Bindable var store = LibraryStore.shared
    var l10n = L10n.shared
    let onOpenSettings: () -> Void
    let onOpenAbout: () -> Void
    @State private var showSplash = true

    var body: some View {
        ZStack {
            FRD.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                compactTitlebar
                HStack(spacing: 8) {
                    SidebarView(onOpenSettings: onOpenSettings)
                        .frame(width: FRD.sidebarWidth)
                    GameListView()
                        .frame(maxWidth: .infinity)
                    GameDetailView()
                        .frame(width: FRD.detailWidth)
                }
                .padding([.horizontal, .bottom], 8)
                .frame(maxHeight: .infinity)
                // Pendant le logo animé d'ouverture, la fenêtre est légèrement floutée et assombrie pour laisser le logo ressortir.
                .blur(radius: showSplash ? 3 : 0)
                .overlay(FRD.bg.opacity(showSplash ? 0.2 : 0).allowsHitTesting(false))
                .animation(.easeOut(duration: 0.2), value: showSplash)
            }
            .ignoresSafeArea(.container, edges: .top)

            if showSplash {
                SplashView { withAnimation(.easeOut(duration: 0.2)) { showSplash = false } }
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .sheet(isPresented: $store.isScanSheetPresented) {
            ScanSheetView()
        }
        .sheet(item: Binding(
            get: { store.optionsGameTarget.flatMap { t in store.games.first(where: { $0.target == t }) } },
            set: { store.optionsGameTarget = $0?.target }
        )) { game in
            GameOptionsSheet(game: game)
        }
        .alert(
            "mSCUMM",
            isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )
        ) {
            Button(l10n.t("error.ok"), role: .cancel) { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    /// Barre de titre compacte 36 px alignée sur les boutons de fenêtre (Flat Round Doux).
    private var compactTitlebar: some View {
        HStack(spacing: 8) {
            Spacer().frame(width: 74)
            if let icon = FRD.bundledImage("scummvm-icon") {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 18, height: 18)
            }
            FRD.brandedText("mSCUMM", font: .system(size: 14.5, weight: .bold))
            Spacer()
            HStack(spacing: 7) {
                Circle()
                    .fill(store.engineAvailable ? FRD.ok : FRD.warn)
                    .frame(width: 7, height: 7)
                if let running = store.runningTarget,
                   let g = store.games.first(where: { $0.target == running }) {
                    Text(l10n.f("app.running", g.title))
                        .font(.system(size: 12))
                        .foregroundStyle(FRD.accentText)
                } else {
                    Text(store.engineAvailable ? l10n.t("app.status") : l10n.t("app.engine_missing"))
                        .font(.system(size: 12))
                        .foregroundStyle(FRD.textMuted)
                }
            }
        }
        .padding(.trailing, 16)
        .frame(height: FRD.titlebarHeight)
    }
}
