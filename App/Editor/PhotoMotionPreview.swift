import SwiftUI
import EditorKit

/// ANM-4: looping preview of a photo motion, same easing as the compositor (`LayerGeometry.photoMotion`).
struct PhotoMotionPreview: View {
    let motion: PhotoMotion
    /// Loop length in seconds (demo only; not stored on the clip).
    var period: TimeInterval = 2.4

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { context in
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let t = motion == .none
                    ? 0
                    : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
                let a = LayerGeometry.photoMotion(motion, progress: t)
                SampleStill()
                    .frame(width: w, height: h)
                    .scaleEffect(a.scale, anchor: .center)
                    .offset(x: a.offset.x * w, y: a.offset.y * h)
                    .frame(width: w, height: h)
                    .clipped()
            }
        }
        .accessibilityHidden(true)
    }
}

/// A tiny drawn “photo” so pan and zoom read clearly in the tile.
private struct SampleStill: View {
    var body: some View {
        Canvas { ctx, size in
            let sky = Gradient(colors: [Color(red: 0.35, green: 0.62, blue: 0.95), Color(red: 0.72, green: 0.86, blue: 0.98)])
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.55)))

            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: size.height * 0.62))
            hill.addCurve(to: CGPoint(x: size.width, y: size.height * 0.58),
                          control1: CGPoint(x: size.width * 0.28, y: size.height * 0.48),
                          control2: CGPoint(x: size.width * 0.7, y: size.height * 0.72))
            hill.addLine(to: CGPoint(x: size.width, y: size.height))
            hill.addLine(to: CGPoint(x: 0, y: size.height))
            hill.closeSubpath()
            ctx.fill(hill, with: .color(Color(red: 0.22, green: 0.55, blue: 0.34)))

            let sunR = min(size.width, size.height) * 0.14
            let sun = CGRect(x: size.width * 0.68 - sunR, y: size.height * 0.22 - sunR, width: sunR * 2, height: sunR * 2)
            ctx.fill(Path(ellipseIn: sun), with: .color(Color(red: 1, green: 0.84, blue: 0.35)))
        }
        .allowsHitTesting(false)
    }
}
