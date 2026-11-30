import SwiftUI
import AVKit
import EditorKit

struct ExportView: View {
    let model: EditorModel
    @Environment(\.dismiss) private var dismiss
    @Environment(AppReviewPrompt.self) private var reviews
    @State private var settings = ExportSettings()
    @State private var progress: Double?
    @State private var outputURL: URL?
    @State private var error: String?
    @State private var saved = false
    @State private var elapsed: TimeInterval = 0
    @State private var player: AVPlayer?
    /// Open the share sheet as soon as the export finishes ("Export & Share").
    @State private var shareWhenDone = false
    @State private var sharing: ShareItem?

    var body: some View {
        @Bindable var reviews = reviews
        NavigationStack {
            VStack(spacing: 22) {
                if let outputURL {
                    done(outputURL)
                } else if let progress {
                    exporting(progress)
                } else {
                    options
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }.disabled(progress != nil && outputURL == nil)
                        .accessibilityIdentifier("export.close")
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(item: $sharing, onDismiss: { reviews.presentDeferredAskIfNeeded() }) { item in
            ActivityView(items: [item.url])
                .presentationDetents([.medium, .large])
                .ignoresSafeArea()
        }
        // ASK-2: soft ask only after a successful export when ASK-1 holds.
        .alert("Enjoying Cut & Weld?", isPresented: $reviews.showsAsk) {
            Button("Rate") { reviews.chooseRate() }
            Button("Not really", role: .cancel) { reviews.chooseNotReally() }
        } message: {
            Text("A quick rating on the App Store helps a lot.")
        }
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 20) {
            section("Resolution") {
                ForEach(ExportSettings.Resolution.allCases) { r in
                    ChipButton(title: r.label, isSelected: settings.resolution == r) { settings.resolution = r }
                }
            }
            section("Frame rate") {
                ForEach([24, 30, 60], id: \.self) { f in
                    ChipButton(title: "\(f) fps", isSelected: settings.frameRate == f) { settings.frameRate = f }
                }
            }
            section("Format") {
                ForEach(ExportSettings.Codec.allCases) { c in
                    ChipButton(title: c.label, isSelected: settings.codec == c) { settings.codec = c }
                }
            }
            let size = model.project.aspectRatio.renderSize(shortEdge: settings.resolution.rawValue)
            Text("\(Int(size.width))×\(Int(size.height)) · \(model.duration.timecode) · hardware encoded")
                .font(.footnote).foregroundStyle(Theme.secondaryText)
            HStack(spacing: 6) {
                Image(systemName: "internaldrive")
                Text("Estimated size ≈ \(Self.format(bytes: settings.estimatedBytes(duration: model.duration)))")
                    .monospacedDigit()
            }
            .font(.subheadline.weight(.semibold))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("export.estimate")
            Button { start(share: false) } label: {
                Text("Export Video").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("export.start")
            Button { start(share: true) } label: {
                Label("Export & Share", systemImage: "square.and.arrow.up")
                    .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("export.startShare")
            Text("Share to WhatsApp, Instagram, TikTok, Messages, AirDrop and more.")
                .font(.footnote).foregroundStyle(Theme.secondaryText)
                .frame(maxWidth: .infinity)
            if let error { Text(error).foregroundStyle(.red).font(.footnote) }
        }
    }

    private func section(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.secondaryText)
            HStack(spacing: 10) { content() }
        }
    }

    private func exporting(_ p: Double) -> some View {
        VStack(spacing: 18) {
            Spacer(minLength: 60)
            ZStack {
                Circle().stroke(Theme.surfaceRaised, lineWidth: 10)
                Circle().trim(from: 0, to: p).stroke(Theme.accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int(p * 100))%").font(.title.monospacedDigit().weight(.bold))
            }
            .frame(width: 150, height: 150)
            .accessibilityIdentifier("export.progress")
            Text("Rendering with the Metal compositor and hardware encoder").font(.footnote)
                .multilineTextAlignment(.center).foregroundStyle(Theme.secondaryText)
        }
    }

    private func done(_ url: URL) -> some View {
        VStack(spacing: 16) {
            if let player {
                VideoPlayer(player: player)
                    .aspectRatio(model.project.aspectRatio.value, contentMode: .fit)
                    .frame(maxHeight: 360)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            Label("Exported in \(String(format: "%.1f", elapsed))s · \(Self.format(bytes: Self.fileSize(url)))", systemImage: "checkmark.circle.fill")
                .font(.headline).foregroundStyle(.green)
                .accessibilityIdentifier("export.done")
            HStack(spacing: 12) {
                Button {
                    Task {
                        do { try await Exporter.saveToPhotos(url); saved = true }
                        catch { self.error = error.localizedDescription }
                    }
                } label: {
                    Label(saved ? "Saved" : "Save to Photos", systemImage: saved ? "checkmark" : "square.and.arrow.down")
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("export.save")
                Button { sharing = ShareItem(url: url) } label: {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("export.share")
            }
            if let error { Text(error).foregroundStyle(.red).font(.footnote) }
        }
    }

    private func start(share: Bool) {
        // A folder per export so the shared file can carry a clean name ("My Trip.mp4").
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("export-\(Int(Date().timeIntervalSince1970))", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("\(Self.fileName(for: model.project.name)).mp4")
        shareWhenDone = share
        progress = 0
        error = nil
        let started = Date()
        let project = model.project
        let resolver = model.resolver
        let settings = settings
        Task {
            do {
                try await Exporter.export(project: project, resolver: resolver, settings: settings, to: url) { p in
                    Task { @MainActor in self.progress = max(self.progress ?? 0, p) }
                }
                elapsed = Date().timeIntervalSince(started)
                outputURL = url
                player = AVPlayer(url: url)
                if shareWhenDone {
                    sharing = ShareItem(url: url)
                } else {
                    player?.play()
                }
                if !LaunchOptions.isUITesting {
                    reviews.considerAfterExport(deferAsk: shareWhenDone)
                }
            } catch {
                self.error = "Export failed: \(error.localizedDescription)"
                progress = nil
            }
        }
    }

    /// Project name made safe for a file name.
    static func fileName(for name: String) -> String {
        let cleaned = name.components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>")).joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Cut & Weld Video" : cleaned
    }

    static func format(bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func fileSize(_ url: URL) -> Int64 {
        ((try? FileManager.default.attributesOfItem(atPath: url.path)[.size]) as? NSNumber)?.int64Value ?? 0
    }
}

struct ShareItem: Identifiable {
    let url: URL
    var id: URL { url }
}

/// The system share sheet (WhatsApp, Instagram, Messages, AirDrop, Save Video…).
struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
