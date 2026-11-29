import SwiftUI
import EditorKit

/// Animated ANM previews for In/Out/Combo tiles.
struct ClipAnimationPreview: View {
    enum Kind {
        case entrance(ClipEntrance, isExit: Bool)
        case combo(ClipCombo)
    }

    let kind: Kind
    var period: TimeInterval = 1.8

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0 / 30.0)) { context in
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let t = context.date.timeIntervalSinceReferenceDate
                    .truncatingRemainder(dividingBy: period) / period
                let a = animation(at: t)
                PreviewCard()
                    .frame(width: w, height: h)
                    .scaleEffect(a.scale, anchor: .center)
                    .offset(x: a.offset.x * w, y: a.offset.y * h)
                    .rotationEffect(.radians(a.rotation))
                    .opacity(Double(a.opacity))
                    .blur(radius: CGFloat(a.blurRadius) * 0.22)
                    .frame(width: w, height: h)
                    .clipped()
            }
        }
        .background(Color.black.opacity(0.35))
        .accessibilityHidden(true)
    }

    private func animation(at t: Double) -> LayerAnimation {
        switch kind {
        case let .entrance(k, isExit):
            return LayerGeometry.entrance(k, progress: isExit ? 1 - t : t)
        case let .combo(k):
            return LayerGeometry.combo(k, seconds: t * period)
        }
    }
}

private struct PreviewCard: View {
    var body: some View {
        Canvas { ctx, size in
            let bg = RoundedRectangle(cornerRadius: min(size.width, size.height) * 0.12, style: .continuous)
                .path(in: CGRect(origin: .zero, size: size).insetBy(dx: size.width * 0.08, dy: size.height * 0.08))
            ctx.fill(bg, with: .linearGradient(
                Gradient(colors: [Color(red: 0.34, green: 0.56, blue: 0.92), Color(red: 0.63, green: 0.82, blue: 0.98)]),
                startPoint: CGPoint(x: size.width * 0.2, y: 0),
                endPoint: CGPoint(x: size.width * 0.8, y: size.height),
            ))

            let strip = CGRect(x: size.width * 0.2, y: size.height * 0.62, width: size.width * 0.6, height: size.height * 0.08)
            ctx.fill(Path(roundedRect: strip, cornerRadius: strip.height / 2), with: .color(Color.white.opacity(0.85)))
        }
        .allowsHitTesting(false)
    }
}
