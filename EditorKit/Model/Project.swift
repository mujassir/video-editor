import Foundation
import CoreGraphics

// MARK: - Media

public enum MediaKind: String, Codable, Sendable {
    case video, photo, audio
}

/// How strongly background noise (hiss, hum, wind, room tone) is removed from a clip's sound.
public enum NoiseReduction: String, Codable, CaseIterable, Sendable, Identifiable, CodingKeyRepresentable {
    case low, medium, high
    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
}

/// A source file copied into the project's media folder.
public struct MediaItem: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var kind: MediaKind
    /// File name relative to the project's media directory.
    public var fileName: String
    public var naturalSize: CGSize
    public var duration: MediaTime
    public var hasAudio: Bool
    public var frameRate: Double
    public var displayName: String
    /// Reversed copy of a video, generated on demand for reversed clips.
    public var reversedFileName: String?
    /// Noise-reduced copies of the audio, by strength (generated on demand).
    public var denoisedFileNames: [NoiseReduction: String]?
    /// Clockwise quarter turns needed to display the raw video frames upright
    /// (from the track's preferredTransform). `naturalSize` is the upright size.
    public var sourceQuarterTurns: Int = 0

    public init(id: UUID = UUID(), kind: MediaKind, fileName: String, naturalSize: CGSize,
                duration: MediaTime, hasAudio: Bool, frameRate: Double = 30, displayName: String = "") {
        self.id = id
        self.kind = kind
        self.fileName = fileName
        self.naturalSize = naturalSize
        self.duration = duration
        self.hasAudio = hasAudio
        self.frameRate = frameRate
        self.displayName = displayName
    }
}

// MARK: - Canvas

public enum AspectRatio: String, Codable, CaseIterable, Sendable, Identifiable {
    case portrait9x16 = "9:16"
    case portrait3x4 = "3:4"
    case square1x1 = "1:1"
    case portrait4x5 = "4:5"
    case landscape16x9 = "16:9"

    public var id: String { rawValue }

    /// Width / height.
    public var value: Double {
        switch self {
        case .portrait9x16: return 9.0 / 16.0
        case .square1x1: return 1
        case .portrait3x4: return 3.0 / 4.0
        case .portrait4x5: return 4.0 / 5.0
        case .landscape16x9: return 16.0 / 9.0
        }
    }

    /// Render size whose short edge equals `shortEdge` (rounded to even numbers for encoders).
    public func renderSize(shortEdge: Int) -> CGSize {
        func even(_ v: Double) -> Int { Int((v / 2).rounded()) * 2 }
        if value >= 1 {
            return CGSize(width: even(Double(shortEdge) * value), height: shortEdge)
        } else {
            return CGSize(width: shortEdge, height: even(Double(shortEdge) / value))
        }
    }
}

public enum CanvasBackground: Codable, Hashable, Sendable {
    case blur
    case color(RGBAColor)
}

public struct RGBAColor: Codable, Hashable, Sendable {
    public var r: Double, g: Double, b: Double, a: Double
    public init(r: Double, g: Double, b: Double, a: Double = 1) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }
    public static let black = RGBAColor(r: 0, g: 0, b: 0)
    public static let white = RGBAColor(r: 1, g: 1, b: 1)
    public static let yellow = RGBAColor(r: 1, g: 0.86, b: 0.1)
}

public enum ContentFit: String, Codable, Sendable {
    /// Whole frame visible, canvas background shows around it.
    case fit
    /// Frame covers the canvas, edges cropped.
    case fill
    /// Frame is scaled to exactly the canvas size (aspect ratio not kept).
    case stretch

    public var displayName: String {
        switch self {
        case .fit: return "Fit"
        case .fill: return "Fill"
        case .stretch: return "Stretch"
        }
    }
}

/// Where media sits on the canvas when it doesn't match the canvas shape:
/// with `.fill` it chooses which part is kept, with `.fit` which edge it hugs.
public enum ContentAnchor: String, Codable, CaseIterable, Sendable, Identifiable {
    case center, top, bottom, left, right
    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }
}

// MARK: - Clip settings

/// Normalized crop rectangle in source pixel space (0...1).
public struct CropRect: Codable, Hashable, Sendable {
    public var x: Double, y: Double, width: Double, height: Double
    public init(x: Double = 0, y: Double = 0, width: Double = 1, height: Double = 1) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }
    public static let full = CropRect()
    public var isFull: Bool { x == 0 && y == 0 && width == 1 && height == 1 }
}

public struct ClipTransform: Codable, Hashable, Sendable {
    public var crop: CropRect = .full
    /// Clockwise rotation in quarter turns (0...3).
    public var quarterTurns: Int = 0
    public var flipHorizontal = false
    public var flipVertical = false
    /// Additional user zoom (1 = none).
    public var scale: Double = 1
    /// Offset in canvas-normalized units (-1...1).
    public var offsetX: Double = 0
    public var offsetY: Double = 0
    public var fit: ContentFit = .fit
    /// Optional so projects saved before anchors existed still load (nil = centre).
    public var anchor: ContentAnchor? = nil

    public init() {}
    public static let identity = ClipTransform()
}

/// Basic color adjustments. All values are neutral at 0.
public struct ColorAdjustments: Codable, Hashable, Sendable {
    public var exposure: Double = 0      // -1...1 stops (scaled ×2 in shader)
    public var contrast: Double = 0      // -1...1
    public var saturation: Double = 0    // -1...1
    public var warmth: Double = 0        // -1...1
    public var highlights: Double = 0    // -1...1
    public var shadows: Double = 0       // -1...1
    public var vignette: Double = 0      // 0...1
    public var sharpen: Double = 0       // 0...1

    public init() {}
    public static let neutral = ColorAdjustments()
    public var isNeutral: Bool { self == .neutral }
}

public struct FilterSetting: Codable, Hashable, Sendable {
    public var filterID: String
    public var intensity: Double
    public init(filterID: String, intensity: Double = 1) {
        self.filterID = filterID
        self.intensity = intensity
    }
}

public enum TransitionKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case fade, dissolve, slideLeft, slideUp, zoom, wipe, blur, glitch
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .fade: return "Fade"
        case .dissolve: return "Dissolve"
        case .slideLeft: return "Slide"
        case .slideUp: return "Push Up"
        case .zoom: return "Zoom"
        case .wipe: return "Wipe"
        case .blur: return "Blur"
        case .glitch: return "Glitch"
        }
    }
}

public struct Transition: Codable, Hashable, Sendable {
    public var kind: TransitionKind
    public var duration: MediaTime
    public init(kind: TransitionKind, duration: MediaTime = MediaTime(seconds: 0.5)) {
        self.kind = kind
        self.duration = duration
    }
}

/// Entrance / exit animation for a clip (exits play the entrance in reverse).
public enum ClipEntrance: String, Codable, CaseIterable, Sendable, Identifiable {
    case fade, zoomIn, zoomOut, slideLeft, slideRight, slideUp, slideDown, rotate, spin, pop, bounce, drop, blur, swing
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .fade: return "Fade"
        case .zoomIn: return "Zoom In"
        case .zoomOut: return "Zoom Out"
        case .slideLeft: return "Slide ←"
        case .slideRight: return "Slide →"
        case .slideUp: return "Slide ↑"
        case .slideDown: return "Slide ↓"
        case .rotate: return "Rotate"
        case .spin: return "Spin"
        case .pop: return "Pop"
        case .bounce: return "Bounce"
        case .drop: return "Drop"
        case .blur: return "Blur"
        case .swing: return "Swing"
        }
    }
    public var systemImage: String {
        switch self {
        case .fade: return "circle.lefthalf.filled"
        case .zoomIn: return "plus.magnifyingglass"
        case .zoomOut: return "minus.magnifyingglass"
        case .slideLeft: return "arrow.left"
        case .slideRight: return "arrow.right"
        case .slideUp: return "arrow.up"
        case .slideDown: return "arrow.down"
        case .rotate: return "rotate.right"
        case .spin: return "arrow.triangle.2.circlepath"
        case .pop: return "sparkle"
        case .bounce: return "arrow.up.and.down"
        case .drop: return "arrow.down.to.line"
        case .blur: return "drop"
        case .swing: return "metronome"
        }
    }
}

/// Looping emphasis animation across the whole clip.
public enum ClipCombo: String, Codable, CaseIterable, Sendable, Identifiable {
    case pulse, heartbeat, shake, wobble, swing, float, rock, spin
    public var id: String { rawValue }
    public var displayName: String { rawValue == "float" ? "Float" : rawValue.capitalized }
    public var systemImage: String {
        switch self {
        case .pulse: return "dot.radiowaves.left.and.right"
        case .heartbeat: return "heart"
        case .shake: return "waveform.path"
        case .wobble: return "rotate.left"
        case .swing: return "metronome"
        case .float: return "cloud"
        case .rock: return "arrow.left.and.right.circle"
        case .spin: return "arrow.clockwise"
        }
    }
}

public struct ClipAnimation: Codable, Hashable, Sendable {
    public var entrance: ClipEntrance?
    public var exit: ClipEntrance?
    public var combo: ClipCombo?
    public var inDuration: Double = 0.6
    public var outDuration: Double = 0.6
    public init() {}
    public var isEmpty: Bool { entrance == nil && exit == nil && combo == nil }

    /// ANM-2: the longest an In or Out can play in a clip of `duration` seconds. A lone In or Out
    /// may use the whole clip; older projects with both keep half each so they never overlap.
    public func lengthLimit(clipDuration duration: Double) -> Double {
        entrance != nil && exit != nil ? duration / 2 : duration
    }

    /// ANM-2: default In/Out length for a photo or freeze frame: its duration, at most 3 s.
    public static func stillDefaultLength(clipDuration duration: Double) -> Double {
        min(3, max(0.2, duration))
    }
}

/// ANM-6: the one animation a clip has, picked in the Animate panel's single row.
public enum AnimationChoice: Hashable, Sendable {
    case entrance(ClipEntrance)
    case exit(ClipEntrance)
    case combo(ClipCombo)
    case motion(PhotoMotion)
}

public extension VideoClip {
    /// The animation shown as selected. Older projects may hold several; In wins, then Out,
    /// Combo and Motion, and the next edit keeps only the new choice.
    var animationChoice: AnimationChoice? {
        if let k = animation?.entrance { return .entrance(k) }
        if let k = animation?.exit { return .exit(k) }
        if let k = animation?.combo { return .combo(k) }
        if let m = photoMotion, m != .none { return .motion(m) }
        return nil
    }
}

/// Animated camera move over a still image.
public enum PhotoMotion: String, Codable, CaseIterable, Sendable, Identifiable {
    case none, zoomIn, zoomOut, panLeft, panRight, panUp, panDown, kenBurns
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .none: return "None"
        case .zoomIn: return "Zoom In"
        case .zoomOut: return "Zoom Out"
        case .panLeft: return "Pan Left"
        case .panRight: return "Pan Right"
        case .panUp: return "Pan Up"
        case .panDown: return "Pan Down"
        case .kenBurns: return "Ken Burns"
        }
    }
    public var systemImage: String {
        switch self {
        case .none: return "nosign"
        case .zoomIn: return "plus.magnifyingglass"
        case .zoomOut: return "minus.magnifyingglass"
        case .panLeft: return "arrow.left"
        case .panRight: return "arrow.right"
        case .panUp: return "arrow.up"
        case .panDown: return "arrow.down"
        case .kenBurns: return "sparkles"
        }
    }
}

public enum BackgroundReplacement: Codable, Hashable, Sendable {
    /// Keep the person, blur everything else.
    case blur
    /// Keep the person on a solid color.
    case color(RGBAColor)
    /// Keep the person, show the project canvas background behind them.
    case transparent
}

/// A smoothed crop-centre path produced by auto-reframe (clip-local source time).
public struct ReframeKeyframe: Codable, Hashable, Sendable {
    public var time: MediaTime
    public var centerX: Double
    public var centerY: Double
    public init(time: MediaTime, centerX: Double, centerY: Double) {
        self.time = time
        self.centerX = centerX
        self.centerY = centerY
    }
}

// MARK: - Clips

/// A clip on the main (magnetic) video track.
public struct VideoClip: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var mediaID: UUID
    public var kind: MediaKind
    /// Portion of the source media used, in source time.
    public var sourceRange: MediaTimeRange
    /// Playback rate (0.1...10).
    public var speed: Double = 1
    public var isReversed = false
    /// For freeze frames: still frame taken at this source time.
    public var freezeAt: MediaTime?
    public var volume: Double = 1
    public var isMuted = false
    /// Older per-clip noise reduction (DNS-8). New edits use `Project.noiseReduction`; this only
    /// plays while the project-wide setting is nil, and picking a project level clears it.
    public var noiseReduction: NoiseReduction?
    public var transform = ClipTransform()
    public var filter: FilterSetting?
    public var adjustments = ColorAdjustments()
    public var backgroundRemoval: BackgroundReplacement?
    public var reframe: [ReframeKeyframe] = []
    /// Transition from this clip into the next one.
    public var transitionOut: Transition?
    /// Motion applied to photos and freeze frames (Ken Burns style). Optional so
    /// projects saved before this existed still load.
    public var photoMotion: PhotoMotion?
    /// In / Out / Combo animations (photos and videos). Optional so old projects load.
    public var animation: ClipAnimation?
    /// Set when this clip is an opening / closing slide.
    public var titleCard: TitleCard?

    public init(id: UUID = UUID(), mediaID: UUID, kind: MediaKind, sourceRange: MediaTimeRange) {
        self.id = id
        self.mediaID = mediaID
        self.kind = kind
        self.sourceRange = sourceRange
    }

    /// Duration this clip occupies on the timeline.
    public var timelineDuration: MediaTime {
        if kind == .photo || freezeAt != nil { return sourceRange.duration }
        return sourceRange.duration.divided(by: speed)
    }

    public var isStill: Bool { kind == .photo || freezeAt != nil }
    public var hasAudio: Bool { !isStill }

    /// Maps a time inside the clip (0..<timelineDuration) to source media time.
    public func sourceTime(atClipTime t: MediaTime) -> MediaTime {
        if let freezeAt { return freezeAt }
        if kind == .photo { return .zero }
        let offset = t.multiplied(by: speed)
        if isReversed {
            return sourceRange.end - offset
        }
        return sourceRange.start + offset
    }
}

/// Free-positioned audio on its own lane (music, voiceover, sound effects).
public struct AudioClip: Codable, Hashable, Identifiable, Sendable {
    public enum Role: String, Codable, Sendable { case music, voiceover, effect, extracted }

    public var id: UUID
    public var mediaID: UUID
    public var role: Role
    public var sourceRange: MediaTimeRange
    /// Position on the timeline.
    public var start: MediaTime
    public var volume: Double = 1
    public var fadeIn: MediaTime = .zero
    public var fadeOut: MediaTime = .zero
    public var lane: Int = 0
    /// Lower this clip while someone is speaking on the main track.
    public var autoDuck = false
    /// Music level while someone speaks when auto-duck is on (0…1). nil = 25% (older projects).
    public var duckLevel: Double?
    public var resolvedDuckLevel: Double { min(max(duckLevel ?? 0.25, 0), 1) }
    /// Beat times detected in the source (source time), if analysed.
    public var beats: [MediaTime] = []
    public var name: String = ""
    /// Music keeps its end at the end of the video as the edit grows or shrinks.
    /// nil (older projects) means "yes" for music, "no" for other roles.
    /// Music now always shows the whole song (from its source start to the end of the
    /// file) until it is cut; the part past the end of the video isn't exported.
    public var fitsVideo: Bool?
    public var followsVideo: Bool { fitsVideo ?? (role == .music) }

    public init(id: UUID = UUID(), mediaID: UUID, role: Role, sourceRange: MediaTimeRange, start: MediaTime) {
        self.id = id
        self.mediaID = mediaID
        self.role = role
        self.sourceRange = sourceRange
        self.start = start
    }

    /// Marker-separated sections of the song (source time). nil = one section, full volume.
    public var sections: [AudioSection]?

    /// Sections clipped to the trimmed range (always at least one).
    public var resolvedSections: [AudioSection] {
        guard let sections, !sections.isEmpty else {
            return [AudioSection(start: sourceRange.start, end: sourceRange.end)]
        }
        let clipped = sections.compactMap { s -> AudioSection? in
            let a = max(s.start, sourceRange.start), b = min(s.end, sourceRange.end)
            guard b > a else { return nil }
            var c = s
            c.start = a
            c.end = b
            return c
        }
        return clipped.isEmpty ? [AudioSection(start: sourceRange.start, end: sourceRange.end)] : clipped
    }

    /// How long the clip plays (deleted sections are cut out).
    public var playedDuration: MediaTime {
        resolvedSections.filter { !$0.deleted }.reduce(.zero) { $0 + ($1.end - $1.start) }
    }

    public var hasSectionEdits: Bool {
        guard let sections else { return false }
        return sections.count > 1 || sections.contains { $0.deleted || $0.volume != 1 }
    }

    public var timelineRange: MediaTimeRange { MediaTimeRange(start: start, duration: playedDuration) }

    /// Beat times mapped onto the timeline.
    public var timelineBeats: [MediaTime] {
        beats.filter { sourceRange.contains($0) }.map { start + ($0 - sourceRange.start) }
    }
}

/// Part of a song between two markers, with its own volume; deleted parts are cut out.
public struct AudioSection: Codable, Hashable, Sendable {
    public var start: MediaTime
    public var end: MediaTime
    public var volume: Double = 1
    public var deleted = false
    public init(start: MediaTime, end: MediaTime, volume: Double = 1, deleted: Bool = false) {
        self.start = start
        self.end = end
        self.volume = volume
        self.deleted = deleted
    }
    public var duration: MediaTime { end - start }
}

public enum TextAnimation: String, Codable, CaseIterable, Sendable, Identifiable {
    case none, fade, pop, slideUp, typewriter, bounce
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .none: return "None"
        case .fade: return "Fade"
        case .pop: return "Pop"
        case .slideUp: return "Rise"
        case .typewriter: return "Type"
        case .bounce: return "Bounce"
        }
    }
}

public struct TextStyle: Codable, Hashable, Sendable {
    public var fontName: String = "HelveticaNeue-Bold"
    /// Font size as a fraction of canvas height.
    public var size: Double = 0.06
    public var color: RGBAColor = .white
    public var outlineColor: RGBAColor? = nil
    public var outlineWidth: Double = 0
    public var shadow = true
    public var backgroundColor: RGBAColor? = nil
    public init() {}
}

public struct TextOverlay: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var text: String
    public var range: MediaTimeRange
    public var style = TextStyle()
    /// Centre position in canvas-normalized coordinates (0...1, origin top-left).
    public var centerX: Double = 0.5
    public var centerY: Double = 0.5
    public var rotation: Double = 0
    public var scale: Double = 1
    public var animationIn: TextAnimation = .pop
    public var animationOut: TextAnimation = .fade
    /// In / Out / Combo animation (same set as clips). When set it replaces the
    /// legacy `animationIn` / `animationOut`. Optional so old projects load.
    public var animation: ClipAnimation?
    /// Fixed placement that hugs a canvas edge/corner. nil = free position (centerX/Y).
    public var anchor: OverlayAnchor?

    public init(id: UUID = UUID(), text: String, range: MediaTimeRange) {
        self.id = id
        self.text = text
        self.range = range
    }
}

/// Fixed spots on the canvas for text and watermarks.
public enum OverlayAnchor: String, Codable, CaseIterable, Sendable, Identifiable {
    case topLeft, top, topRight, left, center, right, bottomLeft, bottom, bottomRight
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .topLeft: return "Top Left"
        case .top: return "Top"
        case .topRight: return "Top Right"
        case .left: return "Left"
        case .center: return "Center"
        case .right: return "Right"
        case .bottomLeft: return "Bottom Left"
        case .bottom: return "Bottom"
        case .bottomRight: return "Bottom Right"
        }
    }
    /// -1 / 0 / +1 per axis (left/centre/right, top/centre/bottom).
    public var axes: SIMD2<Double> {
        switch self {
        case .topLeft: return SIMD2(-1, -1)
        case .top: return SIMD2(0, -1)
        case .topRight: return SIMD2(1, -1)
        case .left: return SIMD2(-1, 0)
        case .center: return SIMD2(0, 0)
        case .right: return SIMD2(1, 0)
        case .bottomLeft: return SIMD2(-1, 1)
        case .bottom: return SIMD2(0, 1)
        case .bottomRight: return SIMD2(1, 1)
        }
    }

    /// Centre (canvas-normalized) for an item of `size` px so it sits `margin` from the edges.
    public func center(for size: CGSize, canvas: CGSize, margin: Double = 0.04) -> SIMD2<Double> {
        let a = axes
        let hw = size.width / canvas.width / 2, hh = size.height / canvas.height / 2
        let mx = margin, my = margin * canvas.width / max(canvas.height, 1)   // same visual margin both axes
        let x = a.x < 0 ? mx + hw : (a.x > 0 ? 1 - mx - hw : 0.5)
        let y = a.y < 0 ? my + hh : (a.y > 0 ? 1 - my - hh : 0.5)
        return SIMD2(x, y)
    }
}

/// Logo or text stamped over the whole video.
public struct Watermark: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case text, image }
    public var kind: Kind = .text
    public var text: String = "@yourname"
    /// Image file in the project's media folder (for `.image`).
    public var imageFileName: String?
    public var anchor: OverlayAnchor = .bottomRight
    public var opacity: Double = 0.7
    /// Width as a fraction of the canvas width (image) or text height factor (text).
    public var size: Double = 0.22
    public var color: RGBAColor = .white
    public init() {}
}

/// Opening / closing slide content. The slide itself is a photo clip whose image is
/// rendered from this description (square, content kept in the centre so it survives
/// any canvas ratio with Fill).
public struct TitleCard: Codable, Hashable, Sendable {
    public enum Placement: String, Codable, Sendable { case opening, closing }
    public var placement: Placement
    public var title: String
    public var subtitle: String = ""
    public var background: RGBAColor = RGBAColor(r: 0.08, g: 0.08, b: 0.1)
    public var accent: RGBAColor = RGBAColor(r: 1, g: 0.24, b: 0.38)
    public var textColor: RGBAColor = .white
    public var gradient = true
    public init(placement: Placement, title: String) {
        self.placement = placement
        self.title = title
    }

    /// Ready-made colour styles for slides.
    public struct Preset: Identifiable, Sendable, Hashable {
        public let id: String
        public let name: String
        public let background: RGBAColor
        public let accent: RGBAColor
        public let textColor: RGBAColor
        public let gradient: Bool
    }

    public static let presets: [Preset] = [
        Preset(id: "midnight", name: "Midnight", background: RGBAColor(r: 0.08, g: 0.08, b: 0.1),
               accent: RGBAColor(r: 1, g: 0.24, b: 0.38), textColor: .white, gradient: true),
        Preset(id: "sunset", name: "Sunset", background: RGBAColor(r: 0.55, g: 0.12, b: 0.22),
               accent: RGBAColor(r: 1, g: 0.6, b: 0.2), textColor: .white, gradient: true),
        Preset(id: "ocean", name: "Ocean", background: RGBAColor(r: 0.04, g: 0.12, b: 0.28),
               accent: RGBAColor(r: 0.2, g: 0.85, b: 0.85), textColor: .white, gradient: true),
        Preset(id: "forest", name: "Forest", background: RGBAColor(r: 0.06, g: 0.2, b: 0.12),
               accent: RGBAColor(r: 0.6, g: 0.9, b: 0.4), textColor: .white, gradient: true),
        Preset(id: "grape", name: "Grape", background: RGBAColor(r: 0.2, g: 0.08, b: 0.35),
               accent: RGBAColor(r: 0.85, g: 0.5, b: 1), textColor: .white, gradient: true),
        Preset(id: "paper", name: "Paper", background: RGBAColor(r: 0.96, g: 0.95, b: 0.92),
               accent: RGBAColor(r: 1, g: 0.24, b: 0.38), textColor: RGBAColor(r: 0.1, g: 0.1, b: 0.12), gradient: false),
        Preset(id: "noir", name: "Noir", background: .black,
               accent: .white, textColor: .white, gradient: false),
    ]

    public mutating func apply(_ preset: Preset) {
        background = preset.background
        accent = preset.accent
        textColor = preset.textColor
        gradient = preset.gradient
    }

    /// The preset these colours match, if any.
    public var preset: Preset? {
        Self.presets.first { $0.background == background && $0.accent == accent && $0.textColor == textColor }
    }
}

// MARK: - Captions

public struct CaptionWord: Codable, Hashable, Sendable {
    public var text: String
    public var range: MediaTimeRange
    public init(text: String, range: MediaTimeRange) {
        self.text = text
        self.range = range
    }
}

public struct CaptionSegment: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var words: [CaptionWord]
    public init(id: UUID = UUID(), words: [CaptionWord]) {
        self.id = id
        self.words = words
    }
    public var text: String { words.map(\.text).joined(separator: " ") }
    public var range: MediaTimeRange {
        guard let first = words.first, let last = words.last else {
            return MediaTimeRange(start: .zero, duration: .zero)
        }
        return MediaTimeRange(start: first.range.start, end: last.range.end)
    }
}

// MARK: Filler words

public extension CaptionTrack {
    /// Hesitation sounds removed by "Remove Fillers" (compared without case or punctuation).
    static let fillerWords: Set<String> = ["um", "umm", "ummm", "uh", "uhh", "uhhh", "ah", "ahh", "ahhh",
                                           "er", "err", "erm", "hmm", "hm", "mm", "mmm"]

    static func isFiller(_ word: String) -> Bool {
        fillerWords.contains(word.lowercased().trimmingCharacters(in: .punctuationCharacters.union(.whitespaces)))
    }

    /// Removes filler words (um, uh, ah…) from every caption; captions left empty are dropped.
    /// The remaining words keep their timing. Returns how many words were removed.
    @discardableResult
    mutating func removeFillers() -> Int {
        var removed = 0
        for s in segments.indices {
            let words = segments[s].words
            var kept = words.filter { !Self.isFiller($0.text) }
            removed += words.count - kept.count
            guard kept.count != words.count, !kept.isEmpty else {
                if kept.isEmpty { segments[s].words = [] }
                continue
            }
            // "Um, so we…" → "So we…": keep the sentence capitalised.
            if Self.isFiller(words[0].text), let first = kept[0].text.first, first.isLowercase,
               words[0].text.first?.isUppercase == true {
                kept[0].text = first.uppercased() + kept[0].text.dropFirst()
            }
            // "…watching, um" → "…watching": no dangling comma at the end.
            if let last = words.last, Self.isFiller(last.text), kept[kept.count - 1].text.hasSuffix(",") {
                kept[kept.count - 1].text.removeLast()
            }
            segments[s].words = kept
        }
        segments.removeAll { $0.words.isEmpty }
        return removed
    }
}

public enum CaptionPreset: String, Codable, CaseIterable, Sendable, Identifiable {
    case classic, karaoke, bold
    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }

    /// Projects saved with the removed Minimal / Neon styles open with the closest one left.
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        switch raw {
        case "minimal": self = .classic
        case "neon": self = .karaoke
        default: self = CaptionPreset(rawValue: raw) ?? .karaoke
        }
    }
}

public struct CaptionTrack: Codable, Hashable, Sendable {
    public var segments: [CaptionSegment] = []
    public var preset: CaptionPreset = .karaoke
    public var highlightColor: RGBAColor = .yellow
    /// Vertical centre (0 top ... 1 bottom).
    public var positionY: Double = 0.78
    public var isVisible = true
    public init() {}
}

// MARK: - Project

public struct Project: Codable, Hashable, Identifiable, Sendable {
    public static let currentVersion = 1

    public var version = Project.currentVersion
    public var id: UUID
    public var name: String
    public var createdAt: Date
    public var modifiedAt: Date
    public var aspectRatio: AspectRatio = .portrait9x16
    public var background: CanvasBackground = .blur
    public var frameRate: Int = 30
    public var media: [MediaItem] = []
    public var clips: [VideoClip] = []
    public var audioClips: [AudioClip] = []
    public var textOverlays: [TextOverlay] = []
    public var captions = CaptionTrack()
    /// Fit applied to newly added media (set from the Canvas panel). Optional for old projects.
    public var watermark: Watermark?
    public var defaultFit: ContentFit?
    public var defaultAnchor: ContentAnchor?
    /// Denoise for the whole video (DNS-1): every main-track video clip's own sound. nil = off,
    /// or, for older projects, each clip's own `noiseReduction`.
    public var noiseReduction: NoiseReduction?

    public init(id: UUID = UUID(), name: String, createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.modifiedAt = createdAt
    }

    public func mediaItem(_ id: UUID) -> MediaItem? { media.first { $0.id == id } }
    public func clipIndex(_ id: UUID) -> Int? { clips.firstIndex { $0.id == id } }
}

// MARK: - Noise reduction (DNS)

public extension Project {
    /// The level that plays for `clip`'s own sound: the project's, else the clip's older one (DNS-8).
    func noiseReduction(for clip: VideoClip) -> NoiseReduction? { noiseReduction ?? clip.noiseReduction }

    /// Media whose sound Denoise cleans: used by a main-track video clip (not a still), with sound.
    /// Each item once, in timeline order.
    var denoiseSources: [MediaItem] {
        var seen = Set<UUID>()
        return clips.compactMap { clip in
            guard clip.kind == .video, !clip.isStill, seen.insert(clip.mediaID).inserted,
                  let item = mediaItem(clip.mediaID), item.hasAudio else { return nil }
            return item
        }
    }

    /// Sets Denoise for the whole video (nil = Off), records newly made files, and clears every
    /// clip's older per-clip setting (DNS-8). One edit.
    mutating func setNoiseReduction(_ level: NoiseReduction?, files: [UUID: String] = [:]) {
        if let level { recordDenoisedFiles(files, level: level) }
        noiseReduction = level
        for i in clips.indices { clips[i].noiseReduction = nil }
    }

    /// Stores cleaned file names (by media ID) for `level`.
    mutating func recordDenoisedFiles(_ files: [UUID: String], level: NoiseReduction) {
        for (id, name) in files {
            guard let i = media.firstIndex(where: { $0.id == id }) else { continue }
            var names = media[i].denoisedFileNames ?? [:]
            names[level] = name
            media[i].denoisedFileNames = names
        }
    }
}
