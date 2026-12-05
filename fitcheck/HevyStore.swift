import CryptoKit
import Foundation
import Security

/// Hevy needs a server to sign in (its client secret cannot ship in an app),
/// so the app talks to a small Worker, see `worker/`. Until its address is
/// filled in, the Hevy screens say the connection is not available.
nonisolated enum HevyConfig {
    /// For example "https://fitcheck-hevy.example.workers.dev". Set after the Worker is deployed.
    private static let workerAddress = "https://fitcheck-hevy.kmo.workers.dev"
    /// The scheme the Worker sends the sign-in result back on.
    static let callbackScheme = "fitcheck"

    static var workerURL: URL? {
        #if DEBUG
        // `-hevyWorker http://127.0.0.1:8787` points a debug build at `wrangler dev`.
        if let local = UserDefaults.standard.string(forKey: "hevyWorker") { return URL(string: local) }
        #endif
        return workerAddress.isEmpty ? nil : URL(string: workerAddress)
    }
}

// MARK: - What Hevy returns

nonisolated struct HevySet: Codable, Sendable, Equatable {
    /// "normal", "warmup", "dropset" or "failure".
    var type: String?
    var weightKg: Double?
    var reps: Double?

    enum CodingKeys: String, CodingKey {
        case type, reps
        case weightKg = "weight_kg"
    }
}

nonisolated struct HevyExercise: Codable, Sendable, Equatable {
    var title: String
    var sets: [HevySet]
}

nonisolated struct HevyWorkout: Codable, Sendable, Equatable, Identifiable {
    var id: String
    var startTime: Date
    var exercises: [HevyExercise]

    enum CodingKeys: String, CodingKey {
        case id, exercises
        case startTime = "start_time"
    }
}

/// A page of changes: workouts saved or edited, and ids of workouts deleted.
nonisolated struct HevyEventPage: Decodable, Sendable {
    var pageCount: Int
    var updated: [HevyWorkout] = []
    var deleted: [String] = []

    private enum CodingKeys: String, CodingKey {
        case events
        case pageCount = "page_count"
    }

    private struct Event: Decodable {
        var type: String
        var workout: HevyWorkout?
        var id: String?
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pageCount = try container.decode(Int.self, forKey: .pageCount)
        for event in try container.decode([Event].self, forKey: .events) {
            if event.type == "deleted", let id = event.id {
                deleted.append(id)
            } else if let workout = event.workout {
                updated.append(workout)
            }
        }
    }
}

// MARK: - Talking to the Worker

nonisolated struct HevyClient: Sendable {
    enum Failure: Error {
        /// The session is gone: the user disconnected in Hevy, or it expired.
        case signedOut
        case server(Int)
        case badResponse
    }

    let base: URL

    /// A fresh secret for one sign-in and the value derived from it that the Worker is shown first.
    static func makeVerifier() -> (verifier: String, challenge: String) {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let verifier = base64URL(Data(bytes))
        return (verifier, base64URL(Data(SHA256.hash(data: Data(verifier.utf8)))))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    func signInURL(challenge: String) -> URL {
        base.appending(path: "oauth/start").appending(queryItems: [URLQueryItem(name: "challenge", value: challenge)])
    }

    /// Trades what the sign-in sheet came back with for a session token.
    func redeem(grant: String, verifier: String) async throws -> String {
        var request = URLRequest(url: base.appending(path: "session"))
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(["grant": grant, "verifier": verifier])
        let data = try await send(request)
        guard let session = try? JSONDecoder().decode([String: String].self, from: data)["session"] else {
            throw Failure.badResponse
        }
        return session
    }

    func username(session: String) async throws -> String {
        let data = try await send(authorized("hevy/me", session: session))
        return (try? JSONDecoder().decode([String: String].self, from: data)["username"]) ?? ""
    }

    func events(session: String, since: Date, page: Int) async throws -> HevyEventPage {
        var request = authorized("hevy/workouts/events", session: session)
        request.url?.append(queryItems: [
            URLQueryItem(name: "since", value: since.formatted(.iso8601)),
            URLQueryItem(name: "page", value: String(page)),
        ])
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = Self.date(text) { return date }
            throw Failure.badResponse
        }
        do {
            return try decoder.decode(HevyEventPage.self, from: try await send(request))
        } catch is DecodingError {
            throw Failure.badResponse
        }
    }

    /// Hevy writes times with and without fractional seconds.
    static func date(_ text: String) -> Date? {
        (try? Date(text, strategy: .iso8601))
            ?? (try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
    }

    func disconnect(session: String) async throws {
        var request = authorized("session", session: session)
        request.httpMethod = "DELETE"
        _ = try await send(request)
    }

    private func authorized(_ path: String, session: String) -> URLRequest {
        var request = URLRequest(url: base.appending(path: path))
        request.setValue("Bearer \(session)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func send(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200..<300: return data
        case 401: throw Failure.signedOut
        default: throw Failure.server(status)
        }
    }
}

// MARK: - What is kept on the device

/// The session token lives in the Keychain; workouts are cached in a file so
/// the Workout tab has something to show before the next sync.
nonisolated struct HevyStore: Sendable {
    /// How far back workouts are kept.
    static let historyDays = 200

    private static let service = "moe.kvn.fitcheck.hevy"
    private static let account = "session"

    private struct Cache: Codable {
        var lastSync: Date
        var workouts: [HevyWorkout]
    }

    private var cacheURL: URL {
        URL.applicationSupportDirectory.appending(path: "hevy-workouts.json")
    }

    // Session token

    var session: String? {
        var item: CFTypeRef?
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword, kSecAttrService: Self.service, kSecAttrAccount: Self.account,
            kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne,
        ]
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func save(session: String) {
        forgetSession()
        let item: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword, kSecAttrService: Self.service, kSecAttrAccount: Self.account,
            kSecValueData: Data(session.utf8), kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock,
        ]
        SecItemAdd(item as CFDictionary, nil)
    }

    func forgetSession() {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword, kSecAttrService: Self.service, kSecAttrAccount: Self.account,
        ]
        SecItemDelete(query as CFDictionary)
    }

    // Workouts

    func cachedWorkouts() -> [HevyWorkout] {
        readCache()?.workouts ?? []
    }

    func forgetWorkouts() {
        try? FileManager.default.removeItem(at: cacheURL)
    }

    /// Asks for everything saved, edited or deleted since the last sync and folds it into the cache.
    func sync(using client: HevyClient, session: String, now: Date = .now) async throws -> [HevyWorkout] {
        let cache = readCache()
        let oldest = now.addingTimeInterval(-Double(Self.historyDays) * 86_400)
        // An hour of overlap, in case a workout was saved while the last sync ran.
        let since = cache.map { max(oldest, $0.lastSync.addingTimeInterval(-3_600)) } ?? oldest

        var workouts = Dictionary(uniqueKeysWithValues: (cache?.workouts ?? []).map { ($0.id, $0) })
        var updated: [HevyWorkout] = []
        var deleted: [String] = []
        var page = 1
        var pageCount = 1
        repeat {
            let result = try await client.events(session: session, since: since, page: page)
            updated += result.updated
            deleted += result.deleted
            pageCount = result.pageCount
            page += 1
        } while page <= pageCount && page <= 60

        // Pages run newest first, so apply them oldest first to end on the latest version.
        for workout in updated.reversed() { workouts[workout.id] = workout }
        for id in deleted { workouts[id] = nil }

        let kept = workouts.values.filter { $0.startTime >= oldest }.sorted { $0.startTime < $1.startTime }
        writeCache(Cache(lastSync: now, workouts: kept))
        return kept
    }

    private func readCache() -> Cache? {
        guard let data = try? Data(contentsOf: cacheURL) else { return nil }
        return try? JSONDecoder().decode(Cache.self, from: data)
    }

    private func writeCache(_ cache: Cache) {
        try? FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(cache).write(to: cacheURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
