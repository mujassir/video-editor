import SwiftUI
import EditorKit

/// App-wide state: the project library.
@Observable
final class AppModel {
    let store: ProjectStore
    var projects: [Project] = []
    var openProject: Project?

    init(store: ProjectStore = .defaultStore()) {
        self.store = store
        pruneEmptyProjects()
    }

    func reload() {
        projects = store.listProjects()
    }

    /// Projects that were opened but never given any content are removed, so the
    /// library never shows empty "0:00" cards. `keeping` protects the open project.
    func pruneEmptyProjects(keeping openID: UUID? = nil) {
        for p in store.listProjects() where p.isEmptyEdit && p.id != openID {
            try? store.delete(p.id)
        }
        reload()
    }

    func createProject() throws -> Project {
        let count = projects.count + 1
        let project = try store.create(name: "Project \(count)")
        reload()
        return project
    }

    func delete(_ project: Project) {
        try? store.delete(project.id)
        reload()
    }

    func duplicate(_ project: Project) {
        _ = try? store.duplicate(project.id)
        reload()
    }

    func rename(_ project: Project, to name: String) {
        guard var p = try? store.load(project.id) else { return }
        p.name = name
        try? store.save(p)
        reload()
    }
}

/// UI-test / demo hooks driven by launch arguments. Debug builds only: in Release (TestFlight and
/// the App Store) every option is off and none of the flag names are in the binary, so the shipped
/// app has no hidden modes (App Review guideline 5.6).
enum LaunchOptions {
#if DEBUG
    static var arguments: [String] { ProcessInfo.processInfo.arguments }
    /// Start from an empty library.
    static var resetLibrary: Bool { arguments.contains("-resetLibrary") }
    /// Import bundled sample clips without the photo picker (UI tests / demo).
    static var useSampleMedia: Bool { arguments.contains("-sampleMedia") }
    /// Folder with demo clips to import instead of generated samples.
    static var demoMediaFolder: URL? {
        guard let i = arguments.firstIndex(of: "-demoMedia"), i + 1 < arguments.count else { return nil }
        return URL(fileURLWithPath: arguments[i + 1])
    }
    static var isUITesting: Bool { arguments.contains("-sampleMedia") }
    static var disableAnimations: Bool { arguments.contains("-noAnimations") }
    /// UI tests: give the sample project a few captions (the simulator can't transcribe speech).
    static var sampleCaptions: Bool { arguments.contains("-sampleCaptions") }
#else
    static let resetLibrary = false
    static let useSampleMedia = false
    static let demoMediaFolder: URL? = nil
    static let isUITesting = false
    static let disableAnimations = false
    static let sampleCaptions = false
#endif
}
