import SwiftUI
import EditorKit

/// ANM-1: looping preview of an In/Out/Combo animation, played on the selected clip's frame.
struct ClipAnimationPreview: View {
    enum Kind {
        case entrance(ClipEntrance, isExit: Bool)
        case combo(ClipCombo)
    }

    let kind: Kind
    var image: CGImage?
    var aspect: Double = 9.0 / 16.0
    var period: TimeInterval = 1.8

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0 / 30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
                .truncatingRemainder(dividingBy: period) / period
            CanvasTile(image: image, aspect: aspect, animation: animation(at: t))
        }
        .accessibilityHidden(true)
    }

    private func animation(at t: Double) -> LayerAnimation {
        switch kind {
        case let .entrance(k, isExit):
            // Play the move in the first 60% of the loop, then rest so the result is visible.
            let p = min(1, t / 0.6)
            return LayerGeometry.entrance(k, progress: isExit ? 1 - p : p)
        case let .combo(k):
            return LayerGeometry.combo(k, seconds: t * period)
        }
    }
}

/// The project canvas (outline at the project's aspect ratio) with the clip moving inside it,
/// as it will in the video. `animation.offset` is in canvas units, as in the compositor.
struct CanvasTile: View {
    var image: CGImage?
    var aspect: Double
    var animation: LayerAnimation

    var body: some View {
        GeometryReader { geo in
            let box = geo.size
            let inset: CGFloat = 3
            let w = min(box.width - inset * 2, (box.height - inset * 2) * aspect)
            let h = w / aspect
            let a = animation
            ZStack {
                Group {
                    if let image {
                        Image(decorative: image, scale: 1)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        PersonSampleArt()
                    }
                }
                .frame(width: w, height: h)
                .clipped()
                .scaleEffect(a.scale, anchor: .center)
                .offset(x: a.offset.x * w, y: a.offset.y * h)
                .rotationEffect(.radians(a.rotation))
                .opacity(Double(a.opacity))
                .blur(radius: CGFloat(a.blurRadius) * 0.22)
            }
            .frame(width: w, height: h)
            .background(Color.black.opacity(0.5))
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(.white.opacity(0.4), lineWidth: 1)
            }
            .position(x: box.width / 2, y: box.height / 2)
        }
        .background(Color.black.opacity(0.35))
    }
}

/// Fallback while the clip's frame loads (or for title cards): a person in front of a sunset.
struct PersonSampleArt: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.94, green: 0.60, blue: 0.48)))
            let sunR = min(w, h) * 0.2
            ctx.fill(Path(ellipseIn: CGRect(x: w * 0.08, y: h * 0.14, width: sunR * 2, height: sunR * 2)),
                     with: .color(Color(red: 0.98, green: 0.78, blue: 0.46)))
            var hill = Path()
            hill.move(to: CGPoint(x: 0, y: h * 0.72))
            hill.addQuadCurve(to: CGPoint(x: w, y: h * 0.70), control: CGPoint(x: w * 0.5, y: h * 0.56))
            hill.addLine(to: CGPoint(x: w, y: h))
            hill.addLine(to: CGPoint(x: 0, y: h))
            hill.closeSubpath()
            ctx.fill(hill, with: .color(Color(red: 0.33, green: 0.29, blue: 0.72)))

            // Person: shoulders, neck, head, hair.
            let cx = w * 0.5
            let headW = w * 0.36, headH = headW * 1.1
            let headTop = h * 0.34
            let bodyW = w * 0.86, bodyTop = headTop + headH * 0.92
            ctx.fill(Path(roundedRect: CGRect(x: cx - bodyW / 2, y: bodyTop, width: bodyW, height: h - bodyTop + bodyW / 2),
                          cornerRadius: bodyW / 2),
                     with: .color(Color(red: 0.09, green: 0.37, blue: 0.65)))
            let skin = Color(red: 0.96, green: 0.77, blue: 0.70)
            ctx.fill(Path(CGRect(x: cx - headW * 0.2, y: headTop + headH * 0.75, width: headW * 0.4, height: headH * 0.3)),
                     with: .color(skin))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - headW / 2, y: headTop, width: headW, height: headH)), with: .color(skin))
            ctx.fill(Path(roundedRect: CGRect(x: cx - headW * 0.56, y: headTop - headH * 0.1, width: headW * 1.12, height: headH * 0.45),
                          cornerRadius: headH * 0.22),
                     with: .color(Color(red: 0.25, green: 0.14, blue: 0.01)))
        }
        .allowsHitTesting(false)
    }
}
