import AppKit
import mSCUMMCore
import SwiftUI

struct ScanSheetView: View {
    @Bindable var store = LibraryStore.shared
    var l10n = L10n.shared
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }
    private var selectableCount: Int {
        store.detectedGames.filter { !$0.alreadyInLibrary && store.selectedDetectedIDs.contains($0.id) }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(l10n.t("scan.title"))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(FRD.text)
                Text(l10n.t("scan.desc"))
                    .font(.system(size: 12.5))
                    .foregroundStyle(FRD.textMuted)
            }

            HStack(spacing: 8) {
                Text(store.scanFolder.map { Paths.abbreviateHome($0.path) } ?? l10n.t("sidebar.folder_unset"))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(FRD.accentText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 36)
                    .background(FRD.control, in: Capsule())

                Button {
                    pickFolder()
                } label: {
                    Text(l10n.t("scan.choose"))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(FRD.text)
                        .padding(.horizontal, 13)
                        .frame(height: 34)
                        .background(FRD.control, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                }
                .buttonStyle(.plain)

                if let dir = store.scanFolder {
                    Button {
                        Task { await store.runDetection(in: dir) }
                    } label: {
                        Text(l10n.t("scan.rescan"))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(FRD.text)
                            .padding(.horizontal, 13)
                            .frame(height: 34)
                            .background(FRD.control, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(store.isScanning)
                }
            }

            // Zone résultats
            Group {
                if store.isScanning {
                    VStack(spacing: 14) {
                        if let logo = FRD.bundledImage("mscumm-logo") {
                            Image(nsImage: logo)
                                .resizable()
                                .interpolation(.high)
                                .aspectRatio(contentMode: .fit)
                                .frame(height: 84)
                        }
                        HStack(spacing: 10) {
                            ProgressView().controlSize(.small)
                            Text(l10n.t("scan.scanning"))
                                .font(.system(size: 13))
                                .foregroundStyle(FRD.textMuted)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 160)
                } else if let err = store.scanError {
                    Text(err)
                        .font(.system(size: 12.5))
                        .foregroundStyle(FRD.danger)
                        .frame(maxWidth: .infinity, minHeight: 160, alignment: .center)
                } else if store.detectedGames.isEmpty {
                    Text(l10n.t("scan.found.zero"))
                        .font(.system(size: 13))
                        .foregroundStyle(FRD.textMuted)
                        .frame(maxWidth: .infinity, minHeight: 160, alignment: .center)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        let newCount = store.detectedGames.filter { !$0.alreadyInLibrary }.count
                        Text(
                            newCount == 0
                                ? l10n.t("scan.found.zero")
                                : (newCount == 1 ? l10n.t("scan.found.one") : l10n.f("scan.found.many", newCount))
                        )
                        .font(.system(size: 11, weight: .semibold))
                        .textCase(.uppercase)
                        .tracking(0.5)
                        .foregroundStyle(FRD.textMuted)

                        ScrollView {
                            LazyVStack(spacing: 7) {
                                ForEach(store.detectedGames) { item in
                                    detectedRow(item)
                                }
                            }
                        }
                        .frame(maxHeight: 260)
                    }
                }
            }

            HStack {
                Spacer()
                Button {
                    store.isScanSheetPresented = false
                } label: {
                    Text(l10n.t("scan.cancel"))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(FRD.text)
                        .padding(.horizontal, 15)
                        .frame(height: 34)
                        .background(FRD.control, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)

                Button {
                    store.commitSelectedDetectedGames()
                } label: {
                    Text(selectableCount == 1 ? l10n.t("scan.add.one") : l10n.f("scan.add.many", selectableCount))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(FRD.onAccent)
                        .padding(.horizontal, 16)
                        .frame(height: 34)
                        .background(FRD.accent, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
                .disabled(selectableCount == 0)
                .opacity(selectableCount == 0 ? 0.45 : 1)
            }
        }
        .padding(24)
        .frame(width: 680)
        .background(FRD.card)
    }

    private func detectedRow(_ item: DetectedGame) -> some View {
        let picked = store.selectedDetectedIDs.contains(item.id)
        return Button {
            guard !item.alreadyInLibrary else { return }
            if picked { store.selectedDetectedIDs.remove(item.id) }
            else { store.selectedDetectedIDs.insert(item.id) }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(picked && !item.alreadyInLibrary ? FRD.accent : FRD.control)
                        .frame(width: 18, height: 18)
                    if picked && !item.alreadyInLibrary {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(FRD.onAccent)
                    }
                }

                Text(String(item.title.prefix(2)).uppercased())
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(item.category.pastel.ink)
                    .frame(width: 34, height: 34)
                    .background(item.category.pastel.fill, in: RoundedRectangle(cornerRadius: FRD.radiusControl, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(FRD.text)
                        .lineLimit(1)
                    let match = OptimalConfigDatabase.shared.resolve(engineID: item.engineID, gameID: item.gameID)
                    Text("\(item.engineID.uppercased()) · \(item.language) · \(match.profile.label)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(FRD.textMuted)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if item.alreadyInLibrary {
                    Text(l10n.t("scan.already_added"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(FRD.textMuted)
                } else {
                    Text(item.category.label(l10n))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(item.category.pastel.tagForeground(isDark: isDark))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(item.category.pastel.tagBackground(isDark: isDark), in: Capsule())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(picked && !item.alreadyInLibrary ? FRD.selected : FRD.raised, in: RoundedRectangle(cornerRadius: FRD.radiusRow, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: FRD.radiusRow, style: .continuous)
                    .strokeBorder(FRD.border, lineWidth: 0.5)
            )
            .opacity(item.alreadyInLibrary ? 0.55 : 1)
        }
        .buttonStyle(.plain)
    }

    private func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if let dir = store.scanFolder { panel.directoryURL = dir }
        if panel.runModal() == .OK, let url = panel.url {
            store.metadata.gamesDir = url.path
            store.updateGlobalSettings()
            Task { await store.runDetection(in: url) }
        }
    }
}
