import mSCUMMCore
import SwiftUI

/// Écran de démarrage : le logo mSCUMM se pose lettre par lettre, un reflet passe sur la pierre, puis tout s'efface.
/// Même chronologie que sur Android (SplashOverlay.kt).
struct SplashView: View {
    let onFinish: () -> Void
    @State private var start = Date()

    // Positions des couches dans le logo complet (578 × 443 px), voir dev/tools/logo/layout.json.
    // Ordre = ordre d'empilement (le « m » est derrière) ; `delay` = rang d'arrivée.
    private static let fullWidth: CGFloat = 578, fullHeight: CGFloat = 443
    private static let letters: [(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, delay: Double)] = [
        (33, 4, 522, 356, 5),
        (4, 247, 128, 191, 0),
        (99, 242, 127, 192, 1),
        (191, 244, 129, 190, 2),
        (290, 249, 158, 190, 3),
        (414, 246, 160, 191, 4),
        (404, 202, 149, 167, 5),
    ]
    private static let logoWidth: CGFloat = 190
    private static let total = 4.6

    private static func easeOutBack(_ p: Double) -> Double {
        let c1 = 1.25, c3 = c1 + 1
        return 1 + c3 * pow(p - 1, 3) + c1 * pow(p - 1, 2)
    }

    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSince(start)
            let fade = t < 4.0 ? min(1, t / 0.2) : max(0, 1 - (t - 4.0) / 0.5)
            // Fond transparent : seul le logo flotte au-dessus de l'appli.
            logo(at: t)
                .opacity(fade)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .contentShape(Rectangle())
        .onTapGesture { onFinish() }
        .onAppear {
            start = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.total) { onFinish() }
        }
        .accessibilityHidden(true)
    }

    private func logo(at t: Double) -> some View {
        let scale = Self.logoWidth / Self.fullWidth
        return ZStack(alignment: .topLeading) {
            ForEach(0..<Self.letters.count, id: \.self) { i in
                let l = Self.letters[i]
                let p = min(1, max(0, (t - (0.15 + 0.11 * l.delay)) / 0.5))
                let eased = Self.easeOutBack(p)
                if let img = FRD.bundledImage("mscumm-logo-\(i)") {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: l.w * scale, height: l.h * scale)
                        .scaleEffect(0.88 + 0.12 * eased)
                        .offset(x: l.x * scale, y: l.y * scale - 56 * (1 - eased))
                        .opacity(min(1, p * 4))
                }
            }
            // Reflet : une bande claire qui traverse les lettres, une seule fois.
            if let full = FRD.bundledImage("mscumm-logo") {
                let s = min(1, max(0, (t - 1.25) / 0.8))
                let c = -0.2 + s * 1.4
                let l1 = min(1, max(0, c - 0.14)), l2 = min(1, max(0, c)), l3 = min(1, max(0, c + 0.14))
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: l1),
                        .init(color: .white.opacity(0.55), location: l2),
                        .init(color: .clear, location: l3),
                    ],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                .frame(width: Self.logoWidth, height: Self.fullHeight * scale)
                .mask(Image(nsImage: full).resizable().interpolation(.high))
                .opacity(s > 0 && s < 1 ? 1 : 0)
                .allowsHitTesting(false)
            }
        }
        .frame(width: Self.logoWidth, height: Self.fullHeight * scale, alignment: .topLeading)
    }
}
