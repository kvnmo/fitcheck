import AuthenticationServices
import Foundation
import Observation
import SwiftUI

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

    enum HevyState: Equatable {
        /// This build has no Worker address, so there is nothing to sign in through.
        case unavailable
        case disconnected
        case connecting
        case connected
    }

    private(set) var data = ReportData()
    private(set) var healthState: HealthState = HealthStore.isAvailable ? .notAsked : .unavailable
    /// From Apple Health, for the profile screen.
    private(set) var dateOfBirth: DateComponents?
    private(set) var sex: String?
    private(set) var healthHeightCm: Double?

    private(set) var hevyState: HevyState = HevyConfig.workerURL == nil ? .unavailable : .disconnected
    private(set) var hevyUsername: String? = UserDefaults.standard.string(forKey: "hevyUsername")
    private(set) var hevySyncing = false
    /// The last thing that went wrong with Hevy, in words for the Hevy screen.
    private(set) var hevyProblem: String?
    var hevyWorkoutCount: Int { workouts.count }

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
    private let hevy = HevyStore()
    private var workouts: [HevyWorkout] = []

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
            if UserDefaults.standard.bool(forKey: "demoHevy") {
                workouts = HevyWorkout.sample()
                hevyState = .connected
                hevyUsername = "sample"
            }
            rebuild()
            return
        }
        #endif
        isDemo = false
        goals = Goals.load()
        if hevyState != .unavailable, hevy.session != nil {
            hevyState = .connected
            workouts = hevy.cachedWorkouts()
        }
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
        guard !isDemo else { return }
        async let hevyDone: Void = syncHevy()
        if healthState != .unavailable {
            if await health.needsToAsk() {
                healthState = .notAsked
            } else {
                await load()
            }
        }
        await hevyDone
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
        var snapshot = snapshot
        // Hevy is the training log when it is connected, so sessions are counted from it
        // rather than from whatever reached Apple Health.
        if hevyState == .connected { snapshot.strengthWorkouts = workouts.map(\.startTime) }
        var data = ReportBuilder.build(snapshot: snapshot, goals: goals)
        if !workouts.isEmpty { LiftBuilder.apply(workouts, to: &data, sex: sex) }
        self.data = data
    }

    // MARK: - Hevy

    private var hevyClient: HevyClient? { HevyConfig.workerURL.map(HevyClient.init) }

    /// Opens Hevy's sign-in sheet, then fetches the workouts.
    func connectHevy(using web: WebAuthenticationSession) async {
        guard !isDemo, hevyState == .disconnected, let client = hevyClient else { return }
        let (verifier, challenge) = HevyClient.makeVerifier()
        hevyProblem = nil
        hevyState = .connecting
        do {
            let callback = try await web.authenticate(
                using: client.signInURL(challenge: challenge),
                callback: .customScheme(HevyConfig.callbackScheme),
                additionalHeaderFields: [:])
            let answer = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
            guard let grant = answer.first(where: { $0.name == "grant" })?.value else {
                let refused = answer.first { $0.name == "error" }?.value == "access_denied"
                hevyProblem = refused ? "Hevy access was not allowed." : "Hevy sign-in did not finish. Try again."
                hevyState = .disconnected
                return
            }
            hevy.save(session: try await client.redeem(grant: grant, verifier: verifier))
            hevyUsername = try? await client.username(session: hevy.session ?? "")
            UserDefaults.standard.set(hevyUsername, forKey: "hevyUsername")
            hevyState = .connected
            await syncHevy()
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            hevyState = .disconnected
        } catch {
            hevyProblem = "Could not connect to Hevy. Check the connection and try again."
            hevyState = .disconnected
        }
    }

    /// Fetches what changed in Hevy since the last sync.
    func syncHevy() async {
        guard !isDemo, hevyState == .connected, !hevySyncing, let client = hevyClient, let session = hevy.session else { return }
        hevySyncing = true
        defer { hevySyncing = false }
        do {
            workouts = try await hevy.sync(using: client, session: session)
            hevyProblem = nil
            rebuild()
        } catch HevyClient.Failure.signedOut {
            forgetHevy()
            hevyProblem = "Hevy signed this app out. Connect again to keep lifts up to date."
        } catch {
            hevyProblem = "Could not reach Hevy. Showing the workouts from the last sync."
        }
    }

    /// Deletes the Hevy sign-in from the server and everything from Hevy on this device.
    func disconnectHevy() async {
        guard !isDemo, hevyState == .connected else { return }
        if let client = hevyClient, let session = hevy.session {
            try? await client.disconnect(session: session)
        }
        forgetHevy()
        hevyProblem = nil
    }

    private func forgetHevy() {
        hevy.forgetSession()
        hevy.forgetWorkouts()
        UserDefaults.standard.removeObject(forKey: "hevyUsername")
        hevyUsername = nil
        workouts = []
        hevyState = .disconnected
        rebuild()
    }
}
