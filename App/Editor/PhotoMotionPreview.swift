import SwiftUI
import EditorKit

/// ANM-4: looping preview of a photo motion, same easing as the compositor (`LayerGeometry.photoMotion`).
/// Uses a periodic timeline (not `.animation`) so the loop keeps ticking even when the panel is idle —
/// otherwise the tile looks like a static icon.
struct PhotoMotionPreview: View {
    let motion: PhotoMotion
    /// The selected photo or freeze frame (ANM-1); nil shows the drawn sample.
    var image: CGImage?
    var aspect: Double = 9.0 / 16.0
    /// Loop length in seconds (demo only; not stored on the clip).
    var period: TimeInterval = 2.0
    /// Exaggerate the compositor move so it reads clearly in a ~half-inch tile.
    var amplify: Double = 2.2

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0 / 30.0)) { context in
            let t = motion == .none
                ? 0
                : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
            CanvasTile(image: image, aspect: aspect, animation: amplify(LayerGeometry.photoMotion(motion, progress: t)))
        }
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
