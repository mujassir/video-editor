import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import AVFoundation
import EditorKit

/// Bottom panel container – slides up over the toolbar.
/// Swipe down to close it (EDT-1): anywhere on the panel, or only on its top
/// (grabber and title row) for panels with a vertically scrolling list.
struct PanelContainer<Content: View>: View {
    let title: String
    let onDone: () -> Void
    /// What a swipe down does; defaults to `onDone`. Panels whose ✓ also commits
    /// something (Intro/Outro adds the slide) pass a plain close instead.
    var onSwipeDown: (() -> Void)? = nil
    /// false for panels whose content scrolls vertically: there only the top row swipes,
    /// so scrolling the list never closes the panel.
    var swipeAnywhere = true
    var onUndo: (() -> Void)? = nil
    var canUndo = true
    @ViewBuilder var content: Content
    @State private var dragOffset: CGFloat = 0
    /// Wide layout (LAY-3): no grabber and no swipe-down; ✓ or Esc closes.
    @Environment(\.inSidebar) private var inSidebar

    /// Distance (pt) or predicted distance that closes the panel when the finger lifts.
    static var closeDistance: CGFloat { 30 }
    static var closePredictedDistance: CGFloat { 80 }

    var body: some View {
        VStack(spacing: 10) {
            PanelHeader(title: title, onDone: onDone, onUndo: onUndo, canUndo: canUndo)
                .overlay(alignment: .top) {
                    if !inSidebar {
                        Capsule().fill(Theme.secondaryText.opacity(0.6))
                            .frame(width: 36, height: 5)
                            .padding(.top, 4)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
                .gesture(swipeDown, including: inSidebar ? .subviews : (swipeAnywhere ? .none : .all))
            content
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity)
        .background(Theme.surface)
        .contentShape(Rectangle())
        // Simultaneous, so buttons and horizontal sliders inside keep working.
        .simultaneousGesture(swipeDown, including: inSidebar ? .subviews : (swipeAnywhere ? .all : .none))
        .offset(y: dragOffset)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("panel.\(title)")
        .accessibilityAction(.escape) { close() }
    }

    /// Measured in screen space: the panel moves with the finger, so local coordinates
    /// would cancel the movement out and the swipe would never reach the threshold.
    /// Only mostly-downward drags count (horizontal slider drags are ignored).
    private var swipeDown: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { g in
                let t = g.translation
                dragOffset = t.height > abs(t.width) ? max(0, t.height) : 0
            }
            .onEnded { g in
                let t = g.translation, predicted = g.predictedEndTranslation
                let downward = t.height > abs(t.width)
                if downward && (t.height > Self.closeDistance || predicted.height > Self.closePredictedDistance) {
                    close()
                    dragOffset = 0
                } else {
                    withAnimation(.spring(duration: 0.25)) { dragOffset = 0 }
                }
            }
    }

    private func close() { (onSwipeDown ?? onDone)() }
}

private let swatches: [RGBAColor] = [
    .white, .black, RGBAColor(r: 1, g: 0.86, b: 0.1), RGBAColor(r: 1, g: 0.24, b: 0.38),
    RGBAColor(r: 0.25, g: 0.55, b: 1), RGBAColor(r: 0.2, g: 0.8, b: 0.55), RGBAColor(r: 0.65, g: 0.4, b: 0.95),
    RGBAColor(r: 1, g: 0.55, b: 0.15),
]

extension RGBAColor {
    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
}

struct SwatchRow: View {
    let selected: RGBAColor?
    var includeNone = false
    let onPick: (RGBAColor?) -> Void
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                if includeNone {
                    Button { onPick(nil) } label: {
                        Image(systemName: "nosign").frame(width: 30, height: 30)
                            .background(Theme.surfaceRaised, in: Circle())
                            .overlay(Circle().stroke(selected == nil ? Color.white : .clear, lineWidth: 2))
                    }.buttonStyle(.plain).accessibilityIdentifier("swatch.none")
                }
                ForEach(Array(swatches.enumerated()), id: \.offset) { i, c in
                    Button { onPick(c) } label: {
                        Circle().fill(c.color).frame(width: 30, height: 30)
                            .overlay(Circle().stroke(selected == c ? Color.white : Theme.stroke, lineWidth: selected == c ? 2.5 : 1))
                    }.buttonStyle(.plain).accessibilityIdentifier("swatch.\(i)")
                }
            }.padding(.vertical, 2)
        }
    }
}

// MARK: - Canvas

struct CanvasPanel: View {
    @Bindable var model: EditorModel
    /// Canvas fit as set by the user, else what the first clip uses.
    private var currentFit: ContentFit { model.project.defaultFit ?? model.project.clips.first?.transform.fit ?? .fit }
    private var currentAnchor: ContentAnchor { model.project.defaultAnchor ?? model.project.clips.first?.transform.anchor ?? .center }
    var body: some View {
        PanelContainer(title: "Canvas", onDone: { model.panel = nil }) {
            VStack(alignment: .leading, spacing: 14) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(AspectRatio.allCases) { r in
                            ChipButton(title: r.rawValue, isSelected: model.project.aspectRatio == r) {
                                model.edit("Aspect ratio") { $0.aspectRatio = r }
                            }
                        }
                    }
                }
                Text("Media that doesn't fit").font(.subheadline).foregroundStyle(Theme.secondaryText)
                HStack(spacing: 8) {
                    ForEach([ContentFit.fit, .fill, .stretch], id: \.self) { fit in
                        ChipButton(title: fit.displayName, isSelected: currentFit == fit) {
                            model.edit("Canvas fit") { $0.setContentFit(fit, anchor: currentAnchor) }
                        }
                    }
                }
                if currentFit != .stretch {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ContentAnchor.allCases) { anchor in
                                ChipButton(title: anchor.displayName, isSelected: currentAnchor == anchor) {
                                    model.edit("Canvas position") { $0.setContentFit(currentFit, anchor: anchor) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Filters

struct FiltersPanel: View {
    @Bindable var model: EditorModel
    let clipID: UUID
    @State private var previews: [String: UIImage] = [:]

    private var clip: VideoClip? { model.project.clipIndex(clipID).map { model.project.clips[$0] } }

    var body: some View {
        PanelContainer(title: "Filters", onDone: { model.panel = nil }) {
            VStack(spacing: 12) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        filterTile(id: nil, name: "None")
                        ForEach(FilterLibrary.presets) { p in filterTile(id: p.id, name: p.name) }
                    }
                }
                if let filter = clip?.filter {
                    LabeledSlider(title: "Intensity", value: Binding(
                        get: { filter.intensity },
                        set: { v in model.editCoalescing("Filter intensity", key: "fi-\(clipID)") { p in
                            try? p.updateClip(clipID) { $0.filter?.intensity = v }
                        } }), range: 0...1, format: { String(format: "%.0f%%", $0 * 100) })
                }
            }
        }
        .task { await renderPreviews() }
    }

    private func filterTile(id: String?, name: String) -> some View {
        let selected = clip?.filter?.filterID == id
        return Button {
            model.edit("Filter") { p in try p.updateClip(clipID) { $0.filter = id.map { FilterSetting(filterID: $0) } } }
            model.showCleanFrameOfSelection()
        } label: {
            VStack(spacing: 4) {
                Group {
                    if let img = previews[id ?? "none"] {
                        Image(uiImage: img).resizable().scaledToFill()
                    } else {
                        Theme.surfaceRaised
                    }
                }
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? Theme.accent : .clear, lineWidth: 2.5))
                Text(name).font(.caption2).foregroundStyle(selected ? Theme.accent : .white)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("filter.\(id ?? "none")")
    }

    /// Thumbnail of the clip run through every LUT on the CPU (tiny images, so instant).
    private func renderPreviews() async {
        guard let clip, let media = model.project.mediaItem(clip.mediaID) else { return }
        let url = model.resolver.url(for: media)
        let base: CGImage?
        if media.kind == .photo {
            base = MediaImporter.loadImage(url, maxPixelSize: 120)
        } else {
            base = try? await MediaImporter.frame(of: url, at: clip.sourceRange.start + MediaTime(seconds: 0.1),
                                                  maxSize: CGSize(width: 120, height: 120))
        }
        guard let base else { return }
        let results = await Task.detached { () -> [String: UIImage] in
            var out: [String: UIImage] = ["none": UIImage(cgImage: base)]
            for p in FilterLibrary.presets {
                if let img = FilterPreviewRenderer.apply(p, to: base) { out[p.id] = UIImage(cgImage: img) }
            }
            return out
        }.value
        previews = results
    }
}

nonisolated enum FilterPreviewRenderer {
    static func apply(_ preset: FilterPreset, to image: CGImage) -> CGImage? {
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        for i in stride(from: 0, to: data.count, by: 4) {
            let c = preset.apply(SIMD3(Float(data[i]) / 255, Float(data[i + 1]) / 255, Float(data[i + 2]) / 255))
            data[i] = UInt8(c.x * 255); data[i + 1] = UInt8(c.y * 255); data[i + 2] = UInt8(c.z * 255)
        }
        return ctx.makeImage()
    }
}

// MARK: - Adjust

struct AdjustPanel: View {
    @Bindable var model: EditorModel
    let clipID: UUID

    private func binding(_ key: WritableKeyPath<ColorAdjustments, Double>, _ name: String) -> Binding<Double> {
        Binding(
            get: { model.project.clipIndex(clipID).map { model.project.clips[$0].adjustments[keyPath: key] } ?? 0 },
            set: { v in model.editCoalescing(name, key: "adj-\(name)-\(clipID)") { p in
                try? p.updateClip(clipID) { $0.adjustments[keyPath: key] = v }
            } })
    }

    var body: some View {
        PanelContainer(title: "Adjust", onDone: { model.panel = nil }, swipeAnywhere: false) {
            VStack(spacing: 8) {
                HStack {
                    Button { model.autoEnhance() } label: {
                        Label("Auto Enhance", systemImage: "wand.and.stars").font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Theme.accent, in: Capsule())
                    }.buttonStyle(.plain).accessibilityIdentifier("adjust.auto")
                    Spacer()
                    Button("Reset") {
                        model.edit("Reset adjustments") { p in try p.updateClip(clipID) { $0.adjustments = .neutral } }
                    }.font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
                ScrollView {
                    VStack(spacing: 6) {
                        LabeledSlider(title: "Exposure", value: binding(\.exposure, "Exposure"))
                        LabeledSlider(title: "Contrast", value: binding(\.contrast, "Contrast"))
                        LabeledSlider(title: "Saturation", value: binding(\.saturation, "Saturation"))
                        LabeledSlider(title: "Warmth", value: binding(\.warmth, "Warmth"))
                        LabeledSlider(title: "Highlights", value: binding(\.highlights, "Highlights"))
                        LabeledSlider(title: "Shadows", value: binding(\.shadows, "Shadows"))
                        LabeledSlider(title: "Vignette", value: binding(\.vignette, "Vignette"), range: 0...1,
                                      format: { String(format: "%.0f", $0 * 100) })
                        LabeledSlider(title: "Sharpen", value: binding(\.sharpen, "Sharpen"), range: 0...1,
                                      format: { String(format: "%.0f", $0 * 100) })
                    }
                }.frame(maxHeight: 190)
            }
        }
    }
}

// MARK: - Speed / volume

struct SpeedPanel: View {
    @Bindable var model: EditorModel
    let clipID: UUID
    private var speed: Double { model.project.clipIndex(clipID).map { model.project.clips[$0].speed } ?? 1 }

    var body: some View {
        PanelContainer(title: "Speed", onDone: { model.panel = nil }) {
            VStack(spacing: 14) {
                Text(String(format: "%.2g×", speed)).font(.title2.monospacedDigit().weight(.semibold))
                    .accessibilityIdentifier("speed.value")
                // Log scale so 0.1× … 10× feels even.
                Slider(value: Binding(get: { log10(speed) }, set: { v in
                    let s = (pow(10, v) * 20).rounded() / 20
                    model.editCoalescing("Speed", key: "speed-\(clipID)") { p in try? p.setSpeed(s, clipID: clipID) }
                }), in: -1...1).tint(Theme.accent).accessibilityIdentifier("slider.Speed")
                HStack {
                    ForEach([0.3, 0.5, 1, 2, 3, 4], id: \.self) { v in
                        // SPD-1: ".3×", ".5×" – no leading zero below 1×.
                        let label = String(format: "%g×", v)
                        ChipButton(title: v < 1 ? String(label.dropFirst()) : label, isSelected: abs(speed - v) < 0.01) {
                            model.edit("Speed") { try $0.setSpeed(v, clipID: clipID) }
                        }
                    }
                }
                // SPD-4: one undo step; photos, slides and freeze frames are skipped.
                let videoCount = model.project.speedAdjustableClipCount
                if videoCount > 1 {
                    Button {
                        let s = speed
                        model.edit("Speed") { $0.setSpeedForAllClips(s) }
                        model.showToast("All clips set to \(String(format: "%g×", s))", systemImage: "speedometer")
                    } label: {
                        Label("Apply to all \(videoCount) clips", systemImage: "square.stack.3d.down.right")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.accent)
                    .accessibilityIdentifier("speed.applyAll")
                }
            }
        }
    }
}

/// Denoise for the whole video (DNS-1): every video clip's own sound. Off / Low / Medium / High.
struct NoiseReductionPanel: View {
    @Bindable var model: EditorModel
    private var level: NoiseReduction? { model.project.noiseReduction }

    var body: some View {
        PanelContainer(title: "Noise Reduction", onDone: { model.panel = nil }) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Removes background hiss, hum, wind and room noise from the sound of every video clip.")
                    .font(.caption).foregroundStyle(Theme.secondaryText)
                HStack(spacing: 8) {
                    ChipButton(title: "Off", isSelected: level == nil) { model.setNoiseReduction(nil) }
                    ForEach(NoiseReduction.allCases) { l in
                        ChipButton(title: l.title, isSelected: level == l) { model.setNoiseReduction(l) }
                    }
                    Spacer()
                }
                Text("Stronger settings remove more noise but can make voices sound thinner.")
                    .font(.caption2).foregroundStyle(Theme.secondaryText)
            }
        }
    }
}

/// How far the music drops while someone speaks (auto-duck). Speech comes from captions.
struct DuckPanel: View {
    @Bindable var model: EditorModel
    let audioID: UUID
    private var audio: AudioClip? { model.project.audioClips.first { $0.id == audioID } }

    var body: some View {
        PanelContainer(title: "Duck", onDone: { model.panel = nil }) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Music volume while someone is speaking")
                    .font(.caption).foregroundStyle(Theme.secondaryText)
                LabeledSlider(title: "Music", value: Binding(get: { audio?.resolvedDuckLevel ?? 0.25 }, set: { v in
                    let level = (v * 20).rounded() / 20   // 5% steps
                    model.editCoalescing("Duck level", key: "duck-\(audioID)") { p in
                        p.updateAudio(audioID) { $0.duckLevel = level; if $0.role == .music { $0.autoDuck = true } }
                    }
                }), range: 0...1, format: { String(format: "%.0f%%", $0 * 100) })
                if model.project.captions.segments.isEmpty {
                    Label("Ducking finds speech from captions. Add captions to hear it.", systemImage: "info.circle")
                        .font(.caption).foregroundStyle(Theme.secondaryText)
                        .accessibilityIdentifier("duck.needsCaptions")
                }
            }
        }
    }
}

// MARK: - Transition

struct TransitionPanel: View {
    @Bindable var model: EditorModel
    let clipID: UUID
    private var transition: EditorKit.Transition? { model.project.clipIndex(clipID).flatMap { model.project.clips[$0].transitionOut } }

    var body: some View {
        PanelContainer(title: "Transition", onDone: { model.panel = nil }) {
            VStack(spacing: 14) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ChipButton(title: "None", isSelected: transition == nil) {
                        model.edit("Transition") { try $0.setTransition(nil, after: clipID) }
                    }
                    ForEach(TransitionKind.allCases) { k in
                        ChipButton(title: k.displayName, isSelected: transition?.kind == k) {
                            model.edit("Transition") {
                                try $0.setTransition(EditorKit.Transition(kind: k, duration: transition?.duration ?? MediaTime(seconds: 0.5)), after: clipID)
                            }
                            if let entry = model.project.layout.entry(for: clipID) {
                                model.seek(to: max(.zero, entry.range.end - entry.overlapOut - MediaTime(seconds: 0.4)))
                                model.play()
                            }
                        }
                    }
                }
                if let t = transition {
                    LabeledSlider(title: "Duration", value: Binding(get: { t.duration.seconds }, set: { v in
                        model.editCoalescing("Transition length", key: "tl-\(clipID)") { p in
                            try? p.setTransition(EditorKit.Transition(kind: t.kind, duration: MediaTime(seconds: v)), after: clipID)
                        }
                    }), range: 0.2...2, format: { String(format: "%.1fs", $0) })
                }
            }
        }
    }
}

// MARK: - Crop & rotate

struct CropPanel: View {
    @Bindable var model: EditorModel
    let clipID: UUID
    private var clip: VideoClip? { model.project.clipIndex(clipID).map { model.project.clips[$0] } }

    private func update(_ label: String, _ change: @escaping (inout ClipTransform) -> Void) {
        model.edit(label) { p in try p.updateClip(clipID) { change(&$0.transform) } }
    }

    var body: some View {
        PanelContainer(title: "Crop", onDone: { model.panel = nil }) {
            VStack(spacing: 12) {
                HStack(spacing: 16) {
                    ToolButton(title: "Rotate", systemImage: "rotate.right") { update("Rotate") { $0.quarterTurns = ($0.quarterTurns + 1) % 4 } }
                    ToolButton(title: "Flip H", systemImage: "arrow.left.and.right.righttriangle.left.righttriangle.right") { update("Flip") { $0.flipHorizontal.toggle() } }
                    ToolButton(title: "Flip V", systemImage: "arrow.up.and.down.righttriangle.up.righttriangle.down") { update("Flip") { $0.flipVertical.toggle() } }
                    // Per-clip override of the canvas fit: Fit → Fill → Stretch.
                    ToolButton(title: (clip?.transform.fit ?? .fit).displayName, systemImage: "arrow.up.left.and.arrow.down.right") {
                        update("Fit") { t in
                            switch t.fit {
                            case .fit: t.fit = .fill
                            case .fill: t.fit = .stretch
                            case .stretch: t.fit = .fit
                            }
                        }
                    }
                }
                LabeledSlider(title: "Zoom", value: Binding(get: { clip?.transform.scale ?? 1 }, set: { v in
                    model.editCoalescing("Zoom", key: "zoom-\(clipID)") { p in try? p.updateClip(clipID) { $0.transform.scale = v } }
                }), range: 0.5...3, format: { String(format: "%.1f×", $0) })
                HStack {
                    ForEach(["Original", "1:1", "4:5", "16:9"], id: \.self) { name in
                        ChipButton(title: name) { update("Crop") { $0.crop = cropRect(name) } }
                    }
                }
            }
        }
    }

    /// Centred crop of the source to a ratio.
    private func cropRect(_ name: String) -> CropRect {
        guard let clip, let media = model.project.mediaItem(clip.mediaID), name != "Original" else { return .full }
        let target: Double = name == "1:1" ? 1 : (name == "4:5" ? 0.8 : 16.0 / 9.0)
        let source = media.naturalSize.width / max(media.naturalSize.height, 1)
        if source > target {
            let w = target / source
            return CropRect(x: (1 - w) / 2, y: 0, width: w, height: 1)
        }
        let h = source / target
        return CropRect(x: 0, y: (1 - h) / 2, width: 1, height: h)
    }
}

// MARK: - Background removal

struct BackgroundPanel: View {
    @Bindable var model: EditorModel
    let clipID: UUID
    private var current: BackgroundReplacement? { model.project.clipIndex(clipID).flatMap { model.project.clips[$0].backgroundRemoval } }

    var body: some View {
        PanelContainer(title: "Remove Background", onDone: { model.panel = nil }) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Cuts out people automatically – no green screen.")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
                HStack(spacing: 10) {
                    ChipButton(title: "Off", isSelected: current == nil) { model.setBackgroundRemoval(nil) }
                    ChipButton(title: "Blur", isSelected: current == .blur) { model.setBackgroundRemoval(.blur) }
                    ChipButton(title: "Canvas", isSelected: current == .transparent) { model.setBackgroundRemoval(.transparent) }
                }
                SwatchRow(selected: { if case .color(let c) = current { return c }; return nil }()) { c in
                    if let c { model.setBackgroundRemoval(.color(c)) }
                }
            }
        }
    }
}

// MARK: - Text

struct TextPanel: View {
    @Bindable var model: EditorModel
    let textID: UUID
    @FocusState private var focused: Bool

    private var overlay: TextOverlay? { model.project.textOverlays.first { $0.id == textID } }
    private let fonts: [(String, String)] = [
        ("Bold", "HelveticaNeue-Bold"), ("Classic", "Georgia-Bold"), ("Rounded", "ArialRoundedMTBold"),
        ("Condensed", "Futura-CondensedExtraBold"), ("Elegant", "Didot-Bold"), ("Mono", "Menlo-Bold"),
        ("Script", "SnellRoundhand-Black"), ("Heavy", "AvenirNext-Heavy"),
    ]

    private func update(_ label: String, coalesce: Bool = false, _ change: @escaping (inout TextOverlay) -> Void) {
        if coalesce {
            model.editCoalescing(label, key: "\(label)-\(textID)") { $0.updateText(textID, change) }
        } else {
            model.edit(label) { $0.updateText(textID, change) }
        }
    }

    var body: some View {
        PanelContainer(title: "Text", onDone: { focused = false; model.panel = nil }, swipeAnywhere: false) {
            if let overlay {
                ScrollView {
                VStack(spacing: 12) {
                    TextField("Enter text", text: Binding(get: { overlay.text }, set: { v in update("Edit text", coalesce: true) { $0.text = v } }))
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit { focused = false }
                        .padding(10)
                        .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityIdentifier("text.field")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(fonts, id: \.1) { name, font in
                                Button { update("Font") { $0.style.fontName = font } } label: {
                                    Text(name).font(.custom(font, size: 15))
                                        .padding(.horizontal, 12).padding(.vertical, 7)
                                        .background(overlay.style.fontName == font ? Theme.accent : Theme.surfaceRaised, in: Capsule())
                                }.buttonStyle(.plain).accessibilityIdentifier("font.\(name)")
                            }
                        }
                    }
                    SwatchRow(selected: overlay.style.color) { c in if let c { update("Text color") { $0.style.color = c } } }
                    HStack(spacing: 8) {
                        ChipButton(title: "Outline", isSelected: overlay.style.outlineColor != nil) {
                            update("Outline") {
                                if $0.style.outlineColor == nil { $0.style.outlineColor = .black; $0.style.outlineWidth = 0.08 }
                                else { $0.style.outlineColor = nil; $0.style.outlineWidth = 0 }
                            }
                        }
                        ChipButton(title: "Label", isSelected: overlay.style.backgroundColor != nil) {
                            update("Label") { $0.style.backgroundColor = $0.style.backgroundColor == nil ? RGBAColor(r: 0, g: 0, b: 0, a: 0.6) : nil }
                        }
                        ChipButton(title: "Shadow", isSelected: overlay.style.shadow) { update("Shadow") { $0.style.shadow.toggle() } }
                    }
                    LabeledSlider(title: "Size", value: Binding(get: { overlay.style.size }, set: { v in update("Text size", coalesce: true) { $0.style.size = v } }),
                                  range: 0.03...0.16, format: { String(format: "%.0f", $0 * 1000) })
                }
                }
                .frame(maxHeight: 300)
            }
        }
    }
}

// MARK: - Music

struct MusicPanel: View {
    @Bindable var model: EditorModel
    @State private var videoItem: PhotosPickerItem?

    var body: some View {
        PanelContainer(title: "Music", onDone: { model.panel = nil }) {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    sourceButton("Audio Tracks", "music.note", id: "music.source.files") { model.openFiles(for: .music) }
                    PhotosPicker(selection: $videoItem, matching: .videos) {
                        MusicSourceLabel(title: "From Video", icon: "film")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("music.source.video")
                }
                if !model.recentTracks.isEmpty { recentList }
                // Built-in tracks were removed from the app (MUS-1). UI tests and demos
                // (-sampleMedia / -demoMedia) still get them, like "Sample Clips" in the Add
                // menu, because the simulator can't drive the Files picker.
                if LaunchOptions.useSampleMedia || LaunchOptions.demoMediaFolder != nil {
                    sampleTracks
                }
            }
        }
        .onAppear { model.loadRecentTracks() }
        .onChange(of: videoItem) { _, item in
            guard let item else { return }
            videoItem = nil
            Task {
                guard let movie = try? await item.loadTransferable(type: MovieTransfer.self) else {
                    model.showToast("Couldn't load that video", systemImage: "exclamationmark.triangle")
                    return
                }
                model.addMusicFile(movie.url, name: "Video sound")
                model.panel = nil
            }
        }
    }

    /// MUS-10: the last 5 audio tracks used in any project. Tap one to add it again.
    @ViewBuilder private var recentList: some View {
        Text("Recent").font(.caption).foregroundStyle(Theme.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
        ForEach(Array(model.recentTracks.enumerated()), id: \.element.id) { i, entry in
            Button {
                model.addRecentTrack(entry)
                model.panel = nil
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "music.note").font(.system(size: 15, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 8))
                    Text(entry.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Spacer()
                    Text(Self.clock(entry.duration)).font(.caption.monospacedDigit()).foregroundStyle(Theme.secondaryText)
                    Image(systemName: "plus.circle.fill").font(.system(size: 20)).foregroundStyle(Theme.accent)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("music.recent.\(i)")
        }
    }

    /// m:ss
    static func clock(_ t: MediaTime) -> String {
        let s = Int(t.seconds.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    @ViewBuilder private var sampleTracks: some View {
        Text("Sample tracks (testing)").font(.caption).foregroundStyle(Theme.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
        ForEach(SampleMedia.library) { track in
            HStack {
                Image(systemName: "music.note").frame(width: 36, height: 36)
                    .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading) {
                    Text(track.name).font(.subheadline.weight(.semibold))
                    Text("\(track.mood) · \(Int(track.bpm)) BPM").font(.caption).foregroundStyle(Theme.secondaryText)
                }
                Spacer()
                Button("Use") { model.addMusic(track); model.panel = nil }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Theme.accent, in: Capsule())
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("music.use.\(track.id)")
            }
        }
    }

    private func sourceButton(_ title: String, _ icon: String, id: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) { MusicSourceLabel(title: title, icon: icon) }
            .buttonStyle(.plain)
            .accessibilityIdentifier(id ?? "music.source.\(title.lowercased())")
    }
}

// MARK: - Captions

struct CaptionsPanel: View {
    @Bindable var model: EditorModel
    private var track: CaptionTrack { model.project.captions }

    var body: some View {
        PanelContainer(title: "Captions", onDone: { model.panel = nil }, swipeAnywhere: false) {
            VStack(spacing: 12) {
                if track.segments.isEmpty {
                    VStack(spacing: 8) {
                        Text("Transcribe speech into animated captions.\nRuns entirely on your iPhone.")
                            .font(.footnote).multilineTextAlignment(.center).foregroundStyle(Theme.secondaryText)
                        Button { model.generateCaptions() } label: {
                            Label("Generate Captions", systemImage: "captions.bubble.fill")
                                .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 12)
                                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 12))
                        }.buttonStyle(.plain).accessibilityIdentifier("captions.generate")
                    }
                } else {
                    HStack(spacing: 8) {
                        ForEach(CaptionPreset.allCases) { p in
                            ChipButton(title: p.displayName, isSelected: track.preset == p) {
                                model.edit("Caption style") { $0.captions.preset = p }
                            }
                        }
                    }
                    SwatchRow(selected: track.highlightColor) { c in if let c { model.edit("Highlight") { $0.captions.highlightColor = c } } }
                    LabeledSlider(title: "Position", value: Binding(get: { track.positionY }, set: { v in
                        model.editCoalescing("Caption position", key: "cp") { $0.captions.positionY = v }
                    }), range: 0.1...0.92, format: { String(format: "%.0f%%", $0 * 100) })
                }
            }
        }
    }

    /// Re-spreads edited text over the original segment timing.
    static func retime(_ text: String, like segment: CaptionSegment) -> [CaptionWord] {
        let range = segment.range
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }
        let each = range.duration.seconds / Double(words.count)
        return words.enumerated().map { i, w in
            CaptionWord(text: w, range: MediaTimeRange(start: range.start + MediaTime(seconds: Double(i) * each),
                                                       duration: MediaTime(seconds: each)))
        }
    }
}

/// Full-screen caption text editor. Typing only changes a draft; Done saves every change at
/// once (one undo step), Cancel throws the draft away. Opens on the caption under the playhead.
struct CaptionTextEditor: View {
    @Bindable var model: EditorModel
    @State private var drafts: [UUID: String] = [:]
    @FocusState private var focused: UUID?
    @State private var segments: [CaptionSegment] = []

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(segments.enumerated()), id: \.element.id) { i, seg in
                            row(i, seg).id(seg.id)
                        }
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.never)
                .onAppear {
                    segments = model.project.captions.segments
                    drafts = Dictionary(uniqueKeysWithValues: segments.map { ($0.id, $0.text) })
                    guard let current = currentSegmentID else { return }
                    proxy.scrollTo(current, anchor: .center)
                    // Focus once the cover has finished sliding in, so the keyboard comes up with it.
                    Task {
                        try? await Task.sleep(for: .milliseconds(450))
                        focused = current
                    }
                }
                .onChange(of: focused) { _, id in
                    // Keep the line being typed in visible above the keyboard.
                    guard let id else { return }
                    withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(id, anchor: .center) }
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Edit Captions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { model.panel = nil }
                        .accessibilityIdentifier("captionEditor.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { save() }
                        .fontWeight(.semibold)
                        .accessibilityIdentifier("captionEditor.done")
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func row(_ i: Int, _ seg: CaptionSegment) -> some View {
        let isFocused = focused == seg.id
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                focused = seg.id
                model.seek(to: seg.range.start)
            } label: {
                Text("\(seg.range.start.timecode) – \(seg.range.end.timecode)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(isFocused ? Theme.accent : Theme.secondaryText)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("caption.time.\(i)")
            TextField("Caption", text: Binding(get: { drafts[seg.id] ?? seg.text }, set: { drafts[seg.id] = $0 }),
                      axis: .vertical)
                .font(.body)
                .focused($focused, equals: seg.id)
                .submitLabel(.next)
                .onSubmit { focusNext(after: i) }
                .padding(12)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(isFocused ? Theme.accent : .clear, lineWidth: 1.5))
                .accessibilityIdentifier("caption.field.\(i)")
        }
    }

    /// The caption showing at the playhead, else the last one before it, else the first.
    private var currentSegmentID: UUID? {
        let t = model.currentTime
        return (segments.first { $0.range.contains(t) } ?? segments.last { $0.range.start <= t } ?? segments.first)?.id
    }

    private func focusNext(after i: Int) {
        focused = i + 1 < segments.count ? segments[i + 1].id : nil
    }

    private func save() {
        focused = nil
        let changed = segments.filter { (drafts[$0.id] ?? $0.text) != $0.text }
        if !changed.isEmpty {
            model.edit("Edit captions") { p in
                for seg in changed {
                    guard let k = p.captions.segments.firstIndex(where: { $0.id == seg.id }), let text = drafts[seg.id] else { continue }
                    p.captions.segments[k].words = CaptionsPanel.retime(text, like: p.captions.segments[k])
                }
            }
        }
        model.panel = nil
    }
}

// MARK: - Precise trim

struct TrimPanel: View {
    @Bindable var model: EditorModel
    let clipID: UUID
    private var clip: VideoClip? { model.project.clipIndex(clipID).map { model.project.clips[$0] } }
    private var mediaDuration: Double {
        clip.flatMap { model.project.mediaItem($0.mediaID) }.map { max($0.duration.seconds, 0.2) } ?? 1
    }

    var body: some View {
        PanelContainer(title: "Trim", onDone: { model.panel = nil }) {
            if let clip, !clip.isStill {
                VStack(spacing: 10) {
                    LabeledSlider(title: "Start", value: Binding(get: { clip.sourceRange.start.seconds }, set: { v in
                        model.editCoalescing("Trim", key: "trim-start-\(clipID)") { p in
                            let end = clip.sourceRange.end.seconds
                            try? p.setSourceRange(clipID: clipID, MediaTimeRange(start: MediaTime(seconds: min(v, end - 0.1)), end: clip.sourceRange.end))
                        }
                    }), range: 0...mediaDuration, format: { String(format: "%.1fs", $0) })
                    LabeledSlider(title: "End", value: Binding(get: { clip.sourceRange.end.seconds }, set: { v in
                        model.editCoalescing("Trim", key: "trim-end-\(clipID)") { p in
                            let start = clip.sourceRange.start.seconds
                            try? p.setSourceRange(clipID: clipID, MediaTimeRange(start: clip.sourceRange.start, end: MediaTime(seconds: max(v, start + 0.1))))
                        }
                    }), range: 0...mediaDuration, format: { String(format: "%.1fs", $0) })
                    Text("Or drag the white handles on the timeline").font(.caption).foregroundStyle(Theme.secondaryText)
                }
            } else {
                Text("Photos and freeze frames: drag the handle to change length.").font(.footnote)
            }
        }
    }
}

// MARK: - Animate (In / Out / Combo / Motion)

struct PhotoMotionPanel: View {
    @Bindable var model: EditorModel
    let clipID: UUID
    @State private var tab: Tab = .entrance

    enum Tab: String, CaseIterable, Identifiable {
        case entrance = "In", exit = "Out", combo = "Combo", motion = "Motion"
        var id: String { rawValue }
    }

    private var clip: VideoClip? { model.project.clipIndex(clipID).map { model.project.clips[$0] } }
    private var anim: ClipAnimation { clip?.animation ?? ClipAnimation() }
    private var tabs: [Tab] { clip?.isStill == true ? Tab.allCases : [.entrance, .exit, .combo] }
    private var choice: AnimationChoice? { clip?.animationChoice }
    @State private var scrolledID: String?
    /// ANM-1: the clip's own frame, shared by every tile.
    @State private var frame: CGImage?
    private var aspect: Double { model.project.aspectRatio.value }

    /// One tile in the single row (ANM-1). `id` doubles as the scroll target.
    private struct Option: Identifiable {
        let id: String
        let tab: Tab?          // nil for None
        let choice: AnimationChoice?
    }

    private var options: [Option] {
        var list = [Option(id: "none", tab: nil, choice: nil)]
        list += ClipEntrance.allCases.map { Option(id: "In.\($0.rawValue)", tab: .entrance, choice: .entrance($0)) }
        list += ClipEntrance.allCases.map { Option(id: "Out.\($0.rawValue)", tab: .exit, choice: .exit($0)) }
        list += ClipCombo.allCases.map { Option(id: "combo.\($0.rawValue)", tab: .combo, choice: .combo($0)) }
        if tabs.contains(.motion) {
            list += PhotoMotion.allCases.filter { $0 != .none }
                .map { Option(id: "motion.\($0.rawValue)", tab: .motion, choice: .motion($0)) }
        }
        return list
    }

    private func firstID(_ t: Tab) -> String? { options.first { $0.tab == t }?.id }

    /// Tabs only move the row (ANM-1); they never change the clip.
    private var tabBinding: Binding<Tab> {
        Binding(get: { tab }, set: { t in
            tab = t
            withAnimation(.easeOut(duration: 0.25)) { scrolledID = firstID(t) }
        })
    }

    var body: some View {
        PanelContainer(title: "Animate", onDone: { model.panel = nil }, swipeAnywhere: false) {
            VStack(spacing: 10) {
                Picker("", selection: tabBinding) {
                    ForEach(tabs) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("animate.tabs")
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 8) {
                        ForEach(options) { o in optionTile(o).id(o.id) }
                    }
                    .scrollTargetLayout()
                }
                .scrollPosition(id: $scrolledID, anchor: .leading)
                .frame(height: 92)
                .accessibilityIdentifier("animate.row")
                .onChange(of: scrolledID) { _, id in
                    // Scrolling by hand moves the tab highlight to the type in view.
                    guard let id, let t = options.first(where: { $0.id == id })?.tab ?? (id == "none" ? .entrance : nil),
                          t != tab else { return }
                    tab = t
                }
                .onAppear { scrollToSelection() }
                .task(id: clipID) { frame = await loadFrame() }
                if case .entrance = choice { lengthSlider(out: false) }
                if case .exit = choice { lengthSlider(out: true) }
                if model.project.clips.count > 1 {
                    Button { applyToAll() } label: {
                        Label(isMotion ? "Apply to all photos" : "Apply to all clips", systemImage: "square.stack.3d.down.right")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.accent)
                    .accessibilityIdentifier("animate.applyAll")
                }
            }
        }
    }

    private var isMotion: Bool { if case .motion = choice { return true } else { return false } }

    /// The photo, the frozen frame, or the middle frame of the video. Title cards have none.
    private func loadFrame() async -> CGImage? {
        guard let clip, clip.titleCard == nil, let media = model.project.mediaItem(clip.mediaID) else { return nil }
        let url = model.resolver.url(for: media)
        if media.kind == .photo {
            return await Task.detached(priority: .userInitiated) { MediaImporter.loadImage(url, maxPixelSize: 320) }.value
        }
        let time = clip.sourceTime(atClipTime: MediaTime(seconds: clip.timelineDuration.seconds / 2))
        return await model.thumbnails.thumbnails(url, times: [time], height: 320)[time]
    }

    /// Opens on the selected option's tab, with that option in view.
    private func scrollToSelection() {
        guard let c = choice, let o = options.first(where: { $0.choice == c }), let t = o.tab else { return }
        tab = t
        scrolledID = o.id
    }

    /// ANM-2: up to 3 s, and never longer than the clip.
    private var maxLength: Double { max(0.4, min(3, clip?.timelineDuration.seconds ?? 3)) }

    private func lengthSlider(out: Bool) -> some View {
        LabeledSlider(title: "Length", value: Binding(
            get: { min(maxLength, out ? anim.outDuration : anim.inDuration) },
            set: { v in
                model.editCoalescing("Animation length", key: "alen-\(out)-\(clipID)") { p in
                    try? p.updateClip(clipID) { c in
                        var a = c.animation ?? ClipAnimation()
                        if out { a.outDuration = v } else { a.inDuration = v }
                        c.animation = a
                    }
                }
            }), range: 0.2...maxLength, format: { String(format: "%.1fs", $0) })
    }

    @ViewBuilder
    private func optionTile(_ o: Option) -> some View {
        let selected = o.choice == choice
        let action = { select(o.choice) }
        switch o.choice {
        case nil:
            tile("None", "nosign", selected: selected, id: "anim.none", action: action)
        case .entrance(let k):
            previewTile(k.displayName, selected: selected, id: "anim.In.\(k.rawValue)", action: action) {
                ClipAnimationPreview(kind: .entrance(k, isExit: false), image: frame, aspect: aspect)
            }
        case .exit(let k):
            previewTile(k.displayName, selected: selected, id: "anim.Out.\(k.rawValue)", action: action) {
                ClipAnimationPreview(kind: .entrance(k, isExit: true), image: frame, aspect: aspect)
            }
        case .combo(let k):
            previewTile(k.displayName, selected: selected, id: "anim.combo.\(k.rawValue)", action: action) {
                ClipAnimationPreview(kind: .combo(k), image: frame, aspect: aspect)
            }
        case .motion(let m):
            // ANM-4: looping previews of the real camera move (not icons).
            previewTile(m.displayName, selected: selected, id: "motion.\(m.rawValue)", action: action) {
                PhotoMotionPreview(motion: m, image: frame, aspect: aspect)
            }
        }
    }

    private static let tileWidth: CGFloat = 76

    private func tile(_ title: String, _ icon: String, selected: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 17, weight: .semibold))
                    .frame(height: 56)
                Text(title).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.75)
            }
            .frame(width: Self.tileWidth).padding(.vertical, 6)
            .background(selected ? Theme.accent : Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 10))
            .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func previewTile<P: View>(_ title: String, selected: Bool, id: String, action: @escaping () -> Void,
                                      @ViewBuilder preview: () -> P) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                preview()
                    .frame(height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(.white.opacity(0.18), lineWidth: 1)
                    }
                Text(title).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.75)
            }
            .frame(width: Self.tileWidth - 8)
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
            .background(selected ? Theme.accent : Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 10))
            .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// ANM-6: one animation at a time; picking an option replaces the previous one.
    private func select(_ c: AnimationChoice?) {
        let label: String
        switch c {
        case .entrance: label = "In animation"
        case .exit: label = "Out animation"
        case .combo: label = "Combo animation"
        case .motion: label = "Animate photo"
        case nil: label = "No animation"
        }
        model.edit(label) { try $0.setAnimation(c, clipID: clipID) }
        if c != nil { preview(atEnd: { if case .exit = c { return true } else { return false } }()) }
    }

    private func applyToAll() {
        let c = choice
        let motion = isMotion
        model.edit(motion ? "Animate photos" : "Animate all clips") { try $0.setAnimation(c, clipID: clipID, allClips: true) }
        model.showToast(motion ? "Applied to all photos" : "Applied to all clips", systemImage: "square.stack.3d.down.right")
    }

    /// Plays the part of the clip where the chosen animation happens.
    /// PRV-5: photos and freeze frames play whole; on videos, In/Combo play from the start and
    /// Out the last 1.5 s. Either way playback pauses at the end of the clip.
    private func preview(atEnd: Bool) {
        guard let entry = model.project.layout.entry(for: clipID) else { return }
        let lead = MediaTime(seconds: min(1.5, entry.range.duration.seconds))
        let start = atEnd && clip?.isStill != true ? max(entry.range.start, entry.range.end - lead) : entry.range.start
        model.playPreview(MediaTimeRange(start: start, end: entry.range.end))
    }
}

// MARK: - Photo duration

struct PhotoDurationPanel: View {
    @Bindable var model: EditorModel
    let clipID: UUID
    private var seconds: Double {
        model.project.clipIndex(clipID).map { model.project.clips[$0].sourceRange.duration.seconds } ?? 3
    }
    private var photoCount: Int { model.project.clips.filter { $0.kind == .photo }.count }

    var body: some View {
        PanelContainer(title: "Duration", onDone: { model.panel = nil }) {
            VStack(spacing: 12) {
                Text(String(format: "%.1f s", seconds)).font(.title2.monospacedDigit().weight(.semibold))
                    .accessibilityIdentifier("duration.value")
                Slider(value: Binding(get: { seconds }, set: { v in
                    let rounded = (v * 10).rounded() / 10
                    model.editCoalescing("Photo duration", key: "dur-\(clipID)") { p in
                        try? p.setStillDuration(MediaTime(seconds: rounded), clipID: clipID)
                    }
                }), in: 0.5...30).tint(Theme.accent).accessibilityIdentifier("slider.Duration")
                HStack(spacing: 8) {
                    ForEach([2.0, 3, 5, 10], id: \.self) { v in
                        ChipButton(title: String(format: "%gs", v), isSelected: abs(seconds - v) < 0.05) {
                            model.edit("Photo duration") { try $0.setStillDuration(MediaTime(seconds: v), clipID: clipID) }
                        }
                    }
                }
                if photoCount > 1 {
                    Button {
                        let d = MediaTime(seconds: seconds)
                        model.edit("Photo duration") { try $0.setStillDuration(d, clipID: clipID, allPhotos: true) }
                        model.showToast("All photos set to \(String(format: "%.1f", seconds)) s", systemImage: "timer")
                    } label: {
                        Label("Apply to all \(photoCount) photos", systemImage: "square.stack.3d.down.right")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.accent)
                    .accessibilityIdentifier("duration.applyAll")
                }
            }
        }
    }
}

struct MusicSourceLabel: View {
    let title: String
    let icon: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 26, weight: .semibold))
            Text(title).font(.subheadline.weight(.semibold))
        }
        .frame(maxWidth: .infinity, minHeight: 88).padding(.vertical, 12)
        .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 14))
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .foregroundStyle(.white)
    }
}

// MARK: - Text: duration, animation, position

struct TextDurationPanel: View {
    @Bindable var model: EditorModel
    let textID: UUID
    private var overlay: TextOverlay? { model.project.textOverlays.first { $0.id == textID } }

    var body: some View {
        PanelContainer(title: "Text Duration", onDone: { model.panel = nil }) {
            if let overlay {
                VStack(spacing: 12) {
                    Text(String(format: "%.1f s · starts %@", overlay.range.duration.seconds, overlay.range.start.timecode))
                        .font(.title3.monospacedDigit().weight(.semibold))
                        .accessibilityIdentifier("textDuration.value")
                    Slider(value: Binding(get: { overlay.range.duration.seconds }, set: { v in
                        let r = (v * 10).rounded() / 10
                        model.editCoalescing("Text duration", key: "tdur-\(textID)") { $0.setTextDuration(textID, MediaTime(seconds: r)) }
                    }), in: 0.5...30).tint(Theme.accent).accessibilityIdentifier("slider.TextDuration")
                    HStack(spacing: 8) {
                        ForEach([2.0, 3, 5, 10], id: \.self) { v in
                            ChipButton(title: String(format: "%gs", v), isSelected: abs(overlay.range.duration.seconds - v) < 0.05) {
                                model.edit("Text duration") { $0.setTextDuration(textID, MediaTime(seconds: v)) }
                            }
                        }
                    }
                    HStack(spacing: 8) {
                        ChipButton(title: "Start at playhead") {
                            model.edit("Move text") { $0.moveText(textID, toStart: model.currentTime) }
                        }
                        ChipButton(title: "Whole video") {
                            model.edit("Text duration") { p in
                                p.moveText(textID, toStart: .zero)
                                p.setTextDuration(textID, max(MediaTime(seconds: 0.5), p.layout.duration))
                            }
                        }
                    }
                }
            }
        }
    }
}

struct TextAnimatePanel: View {
    @Bindable var model: EditorModel
    let textID: UUID
    @State private var tab: Tab = .entrance

    enum Tab: String, CaseIterable, Identifiable {
        case entrance = "In", exit = "Out", combo = "Combo"
        var id: String { rawValue }
    }

    private var overlay: TextOverlay? { model.project.textOverlays.first { $0.id == textID } }
    private var anim: ClipAnimation { overlay?.animation ?? ClipAnimation() }

    var body: some View {
        PanelContainer(title: "Animate Text", onDone: { model.panel = nil }, swipeAnywhere: false) {
            VStack(spacing: 10) {
                Picker("", selection: $tab) { ForEach(Tab.allCases) { Text($0.rawValue).tag($0) } }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("textAnimate.tabs")
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                        switch tab {
                        case .entrance, .exit:
                            AnimationTile(title: "None", icon: "nosign",
                                          selected: (tab == .entrance ? anim.entrance : anim.exit) == nil,
                                          id: "tanim.\(tab.rawValue).none") { setEntrance(nil) }
                            ForEach(ClipEntrance.allCases) { k in
                                AnimationTile(title: k.displayName, icon: k.systemImage,
                                              selected: (tab == .entrance ? anim.entrance : anim.exit) == k,
                                              id: "tanim.\(tab.rawValue).\(k.rawValue)") { setEntrance(k) }
                            }
                        case .combo:
                            AnimationTile(title: "None", icon: "nosign", selected: anim.combo == nil, id: "tanim.combo.none") { setCombo(nil) }
                            ForEach(ClipCombo.allCases) { k in
                                AnimationTile(title: k.displayName, icon: k.systemImage, selected: anim.combo == k,
                                              id: "tanim.combo.\(k.rawValue)") { setCombo(k) }
                            }
                        }
                    }
                }
                .frame(maxHeight: 190)
                if tab != .combo {
                    LabeledSlider(title: "Length", value: Binding(
                        get: { tab == .entrance ? anim.inDuration : anim.outDuration },
                        set: { v in
                            let out = tab == .exit
                            model.editCoalescing("Text animation length", key: "talen-\(tab.rawValue)-\(textID)") { p in
                                p.updateText(textID) { t in
                                    var a = t.animation ?? ClipAnimation()
                                    if out { a.outDuration = v } else { a.inDuration = v }
                                    t.animation = a
                                }
                            }
                        }), range: 0.2...3, format: { String(format: "%.1fs", $0) })
                }
            }
        }
    }

    private func change(_ label: String, _ f: @escaping (inout ClipAnimation) -> Void, previewAtEnd: Bool) {
        model.edit(label) { p in
            p.updateText(textID) { t in
                var a = t.animation ?? ClipAnimation()
                f(&a)
                t.animation = a
                t.animationIn = .none
                t.animationOut = .none
            }
        }
        guard let overlay else { return }
        let lead = MediaTime(seconds: min(1.5, overlay.range.duration.seconds))
        model.seek(to: previewAtEnd ? max(overlay.range.start, overlay.range.end - lead) : overlay.range.start)
        model.play()
    }

    private func setEntrance(_ k: ClipEntrance?) {
        let out = tab == .exit
        change(out ? "Text out animation" : "Text in animation", { a in if out { a.exit = k } else { a.entrance = k } }, previewAtEnd: out)
    }

    private func setCombo(_ k: ClipCombo?) {
        change("Text combo", { $0.combo = k }, previewAtEnd: false)
    }
}

struct AnimationTile: View {
    let title: String
    let icon: String
    let selected: Bool
    let id: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 17, weight: .semibold))
                Text(title).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 9)
            .background(selected ? Theme.accent : Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 10))
            .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/// 3×3 grid of fixed spots, shared by text and watermark.
struct AnchorGrid: View {
    let selected: OverlayAnchor?
    let idPrefix: String
    let onPick: (OverlayAnchor) -> Void
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
            ForEach(OverlayAnchor.allCases) { a in
                Button { onPick(a) } label: {
                    Text(a.displayName).font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background(selected == a ? Theme.accent : Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 8))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("\(idPrefix).\(a.rawValue)")
            }
        }
    }
}

struct TextPositionPanel: View {
    @Bindable var model: EditorModel
    let textID: UUID
    private var overlay: TextOverlay? { model.project.textOverlays.first { $0.id == textID } }

    /// Pause on a frame where the text is visible, so it can be placed or dragged.
    private func showText() {
        model.pause()
        guard let overlay else { return }
        if !overlay.range.contains(model.currentTime) {
            model.seek(to: overlay.range.start + MediaTime(seconds: min(0.5, overlay.range.duration.seconds / 2)))
        }
    }

    var body: some View {
        PanelContainer(title: "Text Position", onDone: { model.panel = nil }) {
            VStack(spacing: 10) {
                AnchorGrid(selected: overlay?.anchor, idPrefix: "tpos") { a in
                    model.edit("Text position") { $0.setTextAnchor(textID, a) }
                    showText()
                }
                HStack {
                    ChipButton(title: "Custom", isSelected: overlay?.anchor == nil) {
                        model.edit("Text position") { $0.setTextAnchor(textID, nil) }
                        showText()
                    }
                    Spacer()
                }
                Text("Fixed spots keep the text inside the video at that edge. For any other spot, drag the text on the video – that sets Custom.")
                    .font(.caption2).foregroundStyle(Theme.secondaryText)
            }
        }
    }
}

// MARK: - Watermark

struct WatermarkPanel: View {
    @Bindable var model: EditorModel
    @State private var imageItem: PhotosPickerItem?
    private var mark: Watermark? { model.project.watermark }

    var body: some View {
        PanelContainer(title: "Watermark", onDone: { model.panel = nil }) {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    ChipButton(title: "Text", isSelected: mark?.kind == .text) {
                        model.setWatermark { $0.kind = .text }
                    }
                    PhotosPicker(selection: $imageItem, matching: .images) {
                        Text(mark?.kind == .image ? "Change Image" : "Image")
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(mark?.kind == .image ? Theme.accent : Theme.surfaceRaised, in: Capsule())
                            .foregroundStyle(.white)
                    }
                    .accessibilityIdentifier("watermark.image")
                    Spacer()
                    if mark != nil {
                        Button("Remove", role: .destructive) { model.removeWatermark() }
                            .font(.subheadline).accessibilityIdentifier("watermark.remove")
                    }
                }
                if let mark {
                    if mark.kind == .text {
                        TextField("Watermark text", text: Binding(get: { mark.text }, set: { v in
                            model.editCoalescing("Watermark text", key: "wm-text") { p in p.watermark?.text = v }
                        }))
                        .submitLabel(.done)
                        .padding(10)
                        .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityIdentifier("watermark.text")
                    }
                    AnchorGrid(selected: mark.anchor, idPrefix: "wmpos") { a in model.setWatermark { $0.anchor = a } }
                    LabeledSlider(title: "Size", value: Binding(get: { mark.size }, set: { v in
                        model.editCoalescing("Watermark size", key: "wm-size") { p in p.watermark?.size = v }
                    }), range: 0.08...0.5, format: { String(format: "%.0f%%", $0 * 100) })
                    LabeledSlider(title: "Opacity", value: Binding(get: { mark.opacity }, set: { v in
                        model.editCoalescing("Watermark opacity", key: "wm-opacity") { p in p.watermark?.opacity = v }
                    }), range: 0.1...1, format: { String(format: "%.0f%%", $0 * 100) })
                } else {
                    Text("Stamp your name or logo on the whole video, including exports.")
                        .font(.footnote).foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .onChange(of: imageItem) { _, item in
            guard let item else { return }
            imageItem = nil
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) { model.setWatermarkImage(data) }
                else { model.showToast("Couldn't load that image", systemImage: "exclamationmark.triangle") }
            }
        }
    }
}

// MARK: - Opening / closing slides

struct TitleCardPanel: View {
    @Bindable var model: EditorModel
    let placement: TitleCard.Placement
    @State private var draft: TitleCard?
    @State private var seconds: Double = 3

    private var existing: VideoClip? { model.project.titleCardClip(placement) }

    /// The ✓ button adds the slide or saves changes, then closes the panel.
    private func save() {
        if let d = draft {
            let unchanged = existing?.titleCard == d && abs((existing?.sourceRange.duration.seconds ?? -1) - seconds) < 0.05
            if !unchanged { model.applyTitleCard(d, duration: MediaTime(seconds: seconds)) }
        }
        model.panel = nil
    }
    private var name: String { placement == .opening ? "Opening Slide" : "Closing Slide" }

    var body: some View {
        // Swiping down closes without adding or saving the slide (only ✓ does that).
        PanelContainer(title: name, onDone: save, onSwipeDown: { model.panel = nil }) {
            if let card = draft {
                VStack(spacing: 10) {
                    TextField("Title", text: Binding(get: { card.title }, set: { draft?.title = $0 }))
                        .submitLabel(.done).padding(10)
                        .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityIdentifier("titleCard.title")
                    TextField("Subtitle (optional)", text: Binding(get: { card.subtitle }, set: { draft?.subtitle = $0 }))
                        .submitLabel(.done).padding(10)
                        .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityIdentifier("titleCard.subtitle")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(TitleCard.presets) { preset in
                                Button { draft?.apply(preset) } label: {
                                    TitleStyleTile(preset: preset, selected: card.preset?.id == preset.id)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("titleStyle.\(preset.id)")
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    LabeledSlider(title: "Duration", value: $seconds, range: 1...10, format: { String(format: "%.1fs", $0) })
                    HStack(spacing: 10) {
                        Text(existing == nil ? "Tap ✓ to add the slide" : "Tap ✓ to save changes")
                            .font(.caption).foregroundStyle(Theme.secondaryText)
                        Spacer()
                        if existing != nil {
                            Button(role: .destructive) {
                                model.removeTitleCard(placement)
                                model.panel = nil
                            } label: {
                                Label("Remove", systemImage: "trash").font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 12).padding(.vertical, 8)
                                    .background(Theme.surfaceRaised, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("titleCard.remove")
                        }
                    }
                }
            }
        }
        .onAppear {
            if let clip = existing, let card = clip.titleCard {
                draft = card
                seconds = clip.sourceRange.duration.seconds
            } else {
                draft = TitleCard(placement: placement, title: placement == .opening ? model.project.name : "Thanks for watching")
                seconds = 3
            }
        }
    }
}

/// Small preview of a slide style: background, accent bar and sample text.
struct TitleStyleTile: View {
    let preset: TitleCard.Preset
    let selected: Bool
    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                RoundedRectangle(cornerRadius: 8).fill(preset.background.color)
                if preset.gradient {
                    RadialGradient(colors: [preset.accent.color.opacity(0.45), .clear], center: .center,
                                   startRadius: 0, endRadius: 40)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                VStack(spacing: 3) {
                    Text("Aa").font(.system(size: 16, weight: .bold)).foregroundStyle(preset.textColor.color)
                    Capsule().fill(preset.accent.color).frame(width: 14, height: 3)
                }
            }
            .frame(width: 62, height: 46)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(selected ? Theme.accent : Theme.stroke, lineWidth: selected ? 2.5 : 1))
            Text(preset.name).font(.caption2.weight(.medium)).foregroundStyle(selected ? Theme.accent : .white)
        }
    }
}
