import SwiftUI
import EditorKit

/// ANM-4: looping preview of a photo motion, same easing as the compositor (`LayerGeometry.photoMotion`).
/// Uses a periodic timeline (not `.animation`) so the loop keeps ticking even when the panel is idle —
/// otherwise the tile looks like a static icon.
struct PhotoMotionPreview: View {
    let motion: PhotoMotion
    /// Loop length in seconds (demo only; not stored on the clip).
    var period: TimeInterval = 2.0
    /// Exaggerate the compositor move so it reads clearly in a ~half-inch tile.
    var amplify: Double = 2.2

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0 / 30.0)) { context in
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let t = motion == .none
                    ? 0
                    : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
                let base = LayerGeometry.photoMotion(motion, progress: t)
                let a = amplify(base)
                SampleStill()
                    .frame(width: w, height: h)
                    .scaleEffect(a.scale, anchor: .center)
                    .offset(x: a.offset.x * w, y: a.offset.y * h)
                    .frame(width: w, height: h)
                    .clipped()
            }
        }
        .background(Color.black.opacity(0.35))
        .accessibilityHidden(true)
    }

    /// Stretch zoom delta and pan for the tile only — playback still uses `LayerGeometry.photoMotion` as-is.
    private func amplify(_ a: LayerAnimation) -> LayerAnimation {
        var out = a
        out.scale = 1 + (a.scale - 1) * amplify
        out.offset = SIMD2(a.offset.x * amplify, a.offset.y * amplify)
        return out
    }
}

/// A tiny drawn “photo” so pan and zoom read clearly in the tile.
private struct SampleStill: View {
    var body: some View {
        Canvas { ctx, size in
            let sky = Gradient(colors: [
                Color(red: 0.20, green: 0.48, blue: 0.92),
                Color(red: 0.62, green: 0.82, blue: 0.98)
            ])
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.55)))

            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: size.height * 0.62))
            hill.addCurve(to: CGPoint(x: size.width, y: size.height * 0.58),
                          control1: CGPoint(x: size.width * 0.28, y: size.height * 0.48),
                          control2: CGPoint(x: size.width * 0.7, y: size.height * 0.72))
            hill.addLine(to: CGPoint(x: size.width, y: size.height))
            hill.addLine(to: CGPoint(x: 0, y: size.height))
            hill.closeSubpath()
            ctx.fill(hill, with: .color(Color(red: 0.16, green: 0.48, blue: 0.28)))

            // Bright sun — easy to track while the camera pans / zooms.
            let sunR = min(size.width, size.height) * 0.16
            let sun = CGRect(x: size.width * 0.72 - sunR, y: size.height * 0.22 - sunR,
                             width: sunR * 2, height: sunR * 2)
            ctx.fill(Path(ellipseIn: sun), with: .color(Color(red: 1, green: 0.86, blue: 0.28)))

            // House block near the centre so zoom-in has a clear subject.
            let houseW = size.width * 0.22
            let houseH = size.height * 0.18
            let house = CGRect(x: size.width * 0.38, y: size.height * 0.52, width: houseW, height: houseH)
            ctx.fill(Path(house), with: .color(Color(red: 0.85, green: 0.35, blue: 0.28)))
            var roof = Path()
            roof.move(to: CGPoint(x: house.minX - houseW * 0.08, y: house.minY))
            roof.addLine(to: CGPoint(x: house.midX, y: house.minY - houseH * 0.55))
            roof.addLine(to: CGPoint(x: house.maxX + houseW * 0.08, y: house.minY))
            roof.closeSubpath()
            ctx.fill(roof, with: .color(Color(red: 0.45, green: 0.22, blue: 0.16)))
        }
        .allowsHitTesting(false)
    }
}
