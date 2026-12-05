import Foundation
import Observation

/// Holds the report the tabs show and keeps it in step with Apple Health and the user's goals.
@Observable
final class AppModel {
    enum HealthState: Equatable {
        /// This device has no Apple Health (for example an iPad without it).
        case unavailable
        /// The permission sheet has not been answered yet.
        case notAsked
        case loading
        /// Read finished. Apple Health does not reveal whether access was refused, so
        /// an empty report can mean either "no data" or "not allowed".
        case ready
    }

    private(set) var data = ReportData()
    private(set) var healthState: HealthState = HealthStore.isAvailable ? .notAsked : .unavailable
    /// From Apple Health, for the profile screen.
    private(set) var dateOfBirth: DateComponents?
    private(set) var sex: String?
    private(set) var healthHeightCm: Double?

    var goals: Goals {
        didSet {
            guard goals != oldValue, !isDemo else { return }
            goals.save()
            rebuild()
        }
    }

    /// Showing the made-up person instead of Apple Health. Debug builds only.
    let isDemo: Bool

    private let health = HealthStore()
    private var snapshot = HealthSnapshot()

    init() {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "demoData") {
            isDemo = true
            goals = .demo
            data = .demo
            healthState = .ready
            sex = "Male"
            return
        }
        if UserDefaults.standard.bool(forKey: "demoHealth") {
            isDemo = true
            goals = .demo
            snapshot = .sample()
            healthState = .ready
            sex = snapshot.sex
            healthHeightCm = snapshot.heightCm
            rebuild()
            return
        }
        #endif
        isDemo = false
        goals = Goals.load()
        rebuild()
    }

    /// For Xcode previews: the made-up person in debug builds. Previews still
    /// compile in release builds, where there is no demo data to show.
    static let preview: AppModel = {
        #if DEBUG
        UserDefaults.standard.set(true, forKey: "demoData")
        defer { UserDefaults.standard.removeObject(forKey: "demoData") }
        #endif
        return AppModel()
    }()

    /// Whether Apple Health has been asked; decides if set-up can continue.
    var healthWasAsked: Bool { healthState == .loading || healthState == .ready }

    /// Called at launch and whenever the app comes to the front.
    func refresh() async {
        guard !isDemo, healthState != .unavailable else { return }
        if await health.needsToAsk() {
            healthState = .notAsked
            return
        }
        await load()
    }

    /// Shows the system permission sheet, then reads.
    func connectHealth() async {
        guard !isDemo, healthState != .unavailable else { return }
        do {
            try await health.requestAccess()
            await load()
        } catch {
            healthState = .notAsked
        }
    }

    private func load() async {
        if healthState != .ready { healthState = .loading }
        if let snapshot = try? await health.snapshot() {
            self.snapshot = snapshot
            dateOfBirth = snapshot.dateOfBirth
            sex = snapshot.sex
            healthHeightCm = snapshot.heightCm
            rebuild()
        }
        healthState = .ready
    }

    private func rebuild() {
        data = ReportBuilder.build(snapshot: snapshot, goals: goals)
    }
}
