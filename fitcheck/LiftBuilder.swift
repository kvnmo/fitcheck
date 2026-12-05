import Foundation

/// Turns Hevy workouts into what the Workout tab shows. Weights arrive in kg
/// and are shown in lb, like the rest of the lifts.
nonisolated enum LiftBuilder {
    /// The trend charts cover this many days.
    static let windowDays = 91
    /// The current estimated max and the other-lifts table look this far back.
    static let recentDays = 42
    private static let lbPerKg = 2.20462

    private struct Definition {
        let id: String
        /// Hevy exercise names counted as this lift, lowercased.
        let titles: Set<String>
        /// Lower bound of beginner, novice, intermediate, advanced, elite as multiples of
        /// bodyweight. Rules of thumb for a one-rep max, not an official standard.
        let male: [Double]
        let female: [Double]
        let planSets: Int
        let planStep: Double
    }

    private static let bigThree = [
        Definition(id: "Bench", titles: ["bench press (barbell)", "bench press"],
                   male: [0.58, 0.87, 1.23, 1.65, 2.11], female: [0.30, 0.50, 0.75, 1.05, 1.40],
                   planSets: 3, planStep: 2.5),
        Definition(id: "Squat", titles: ["squat (barbell)", "squat", "back squat"],
                   male: [0.80, 1.17, 1.63, 2.16, 2.74], female: [0.50, 0.80, 1.15, 1.55, 2.00],
                   planSets: 3, planStep: 5),
        Definition(id: "Deadlift", titles: ["deadlift (barbell)", "deadlift"],
                   male: [0.98, 1.40, 1.91, 2.50, 3.14], female: [0.60, 1.00, 1.40, 1.85, 2.40],
                   planSets: 1, planStep: 5),
    ]

    private struct WorkSet {
        let lb: Double
        let reps: Int
        /// Epley estimate of the one-rep max.
        var estimatedMax: Double { reps == 1 ? lb : lb * (1 + Double(reps) / 30) }
        var label: String { "\(Int(lb.rounded())) × \(reps)" }
    }

    /// Fills in the lift sections of `data`. Leaves them empty when Hevy has nothing recent.
    static func apply(_ workouts: [HevyWorkout], to data: inout ReportData, sex: String?,
                      now: Date = .now, calendar: Calendar = .current) {
        let end = now
        let start = end.addingTimeInterval(-Double(windowDays) * 86_400)
        let recentStart = end.addingTimeInterval(-Double(recentDays) * 86_400)
        let inWindow = workouts.filter { $0.startTime >= start && $0.startTime <= end }.sorted { $0.startTime < $1.startTime }

        // Without a weigh-in the levels assume 80 kg.
        let bodyweightLb = data.bodyweightLb ?? 80 * lbPerKg
        let month = Date.FormatStyle.dateTime.month(.abbreviated).locale(Locale(identifier: "en_US"))
        data.liftChartLabels = (start.formatted(month), end.formatted(month))

        data.lifts = bigThree.compactMap { definition in
            // Each session's best estimated max, and its heaviest working set.
            let sessions: [(date: Date, best: Double, top: WorkSet)] = inWindow.compactMap { workout in
                let sets = workout.exercises
                    .filter { definition.titles.contains($0.title.lowercased()) }
                    .flatMap(workSets)
                guard let best = sets.map(\.estimatedMax).max(), let top = sets.max(by: { $0.lb < $1.lb }) else { return nil }
                return (workout.startTime, best, top)
            }
            guard let latest = sessions.last else { return nil }

            let points = sessions.map { session in
                SeriesPoint(session.date.timeIntervalSince(start) / end.timeIntervalSince(start), session.best.rounded())
            }
            let recent = sessions.filter { $0.date >= recentStart }.map(\.best).max() ?? latest.best
            let fit = line(through: points)
            let trend = fit.map { (start: $0.intercept, end: $0.intercept + $0.slope) } ?? (recent, recent)
            let thresholds = (sex == "Female" ? definition.female : definition.male).map { ($0 * bodyweightLb).rounded() }

            return Lift(
                id: definition.id,
                estimatedMax: Int(recent.rounded()),
                scale: (thresholds[0] * 0.6).rounded()...max(thresholds[4] * 1.08, recent * 1.05).rounded(),
                thresholds: thresholds,
                sessions: points,
                trend: trend,
                topSet: latest.top.label,
                ratePerWeek: (fit?.slope ?? 0) / (Double(windowDays) / 7),
                planSets: definition.planSets, planReps: 5, planStep: definition.planStep
            )
        }

        // Everything else lifted recently, the most-trained first.
        let mainTitles = bigThree.reduce(into: Set<String>()) { $0.formUnion($1.titles) }
        var others: [String: (sessions: Int, best: WorkSet)] = [:]
        for workout in inWindow where workout.startTime >= recentStart {
            for exercise in workout.exercises where !mainTitles.contains(exercise.title.lowercased()) {
                guard let best = workSets(exercise).max(by: { $0.estimatedMax < $1.estimatedMax }) else { continue }
                let name = exercise.title.replacingOccurrences(of: " (Barbell)", with: "")
                let known = others[name]
                others[name] = ((known?.sessions ?? 0) + 1,
                                known.map { $0.best.estimatedMax >= best.estimatedMax ? $0.best : best } ?? best)
            }
        }
        data.accessoryLifts = others
            .sorted { ($0.value.sessions, $1.key) > ($1.value.sessions, $0.key) }
            .prefix(5)
            .map { name, entry in
                AccessoryLift(id: name, bestSet: entry.best.label, estimatedMax: Int(entry.best.estimatedMax.rounded()),
                              next: "\(Int(entry.best.lb.rounded()) + 5) × \(entry.best.reps)")
            }
    }

    /// Sets that say something about strength: weighted, 1 to 12 reps, not warm-ups.
    private static func workSets(_ exercise: HevyExercise) -> [WorkSet] {
        exercise.sets.compactMap { set in
            guard set.type != "warmup", let kg = set.weightKg, kg > 0, let reps = set.reps, (1...12).contains(reps) else { return nil }
            return WorkSet(lb: kg * lbPerKg, reps: Int(reps))
        }
    }

    /// Least squares; nil with fewer than two distinct x values.
    private static func line(through points: [SeriesPoint]) -> (slope: Double, intercept: Double)? {
        guard points.count >= 2 else { return nil }
        let n = Double(points.count)
        let meanX = points.map(\.x).reduce(0, +) / n
        let meanY = points.map(\.y).reduce(0, +) / n
        let spread = points.map { ($0.x - meanX) * ($0.x - meanX) }.reduce(0, +)
        guard spread > 0 else { return nil }
        let slope = points.map { ($0.x - meanX) * ($0.y - meanY) }.reduce(0, +) / spread
        return (slope, meanY - slope * meanX)
    }
}
