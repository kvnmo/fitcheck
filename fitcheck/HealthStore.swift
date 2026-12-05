import Foundation
import HealthKit

/// What was read from Apple Health, reduced to one value per day. Keys are the
/// start of each day in the calendar the snapshot was read with.
nonisolated struct HealthSnapshot: Sendable {
    /// kg, the day's average weigh-in.
    var weight: [Date: Double] = [:]
    /// Percent, 0–100.
    var bodyFat: [Date: Double] = [:]
    /// kg.
    var lean: [Date: Double] = [:]
    /// kcal eaten.
    var energyIn: [Date: Double] = [:]
    /// Grams.
    var protein: [Date: Double] = [:]
    var carbs: [Date: Double] = [:]
    var fat: [Date: Double] = [:]
    var exerciseMinutes: [Date: Double] = [:]
    var steps: [Date: Double] = [:]
    /// kcal burned.
    var activeEnergy: [Date: Double] = [:]
    var basalEnergy: [Date: Double] = [:]
    /// Start times of strength-training workouts.
    var strengthWorkouts: [Date] = []
    var heightCm: Double?
    var dateOfBirth: DateComponents?
    var sex: String?
}

/// Reads from Apple Health. The app never writes to it.
nonisolated struct HealthStore: Sendable {
    enum Failure: Error {
        case unavailable
    }

    /// How far back body measurements and daily totals are read.
    static let bodyHistoryDays = 365
    static let dailyHistoryDays = 91

    private let store = HKHealthStore()

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private static let dailyAverages: [HKQuantityTypeIdentifier] = [.bodyMass, .bodyFatPercentage, .leanBodyMass]
    private static let dailySums: [HKQuantityTypeIdentifier] = [
        .dietaryEnergyConsumed, .dietaryProtein, .dietaryCarbohydrates, .dietaryFatTotal,
        .appleExerciseTime, .stepCount, .activeEnergyBurned, .basalEnergyBurned,
    ]

    private static var readTypes: Set<HKObjectType> {
        var types = Set<HKObjectType>((dailyAverages + dailySums + [.height]).map { HKQuantityType($0) })
        types.insert(HKObjectType.workoutType())
        types.insert(HKCharacteristicType(.dateOfBirth))
        types.insert(HKCharacteristicType(.biologicalSex))
        return types
    }

    /// True when the system would show its permission sheet. Apple Health does not
    /// say whether reading was allowed, only whether the question has been asked.
    func needsToAsk() async -> Bool {
        guard Self.isAvailable else { return false }
        let status = try? await store.statusForAuthorizationRequest(toShare: [], read: Self.readTypes)
        return status != .unnecessary
    }

    /// Shows the system permission sheet if it has not been answered yet.
    func requestAccess() async throws {
        guard Self.isAvailable else { throw Failure.unavailable }
        try await store.requestAuthorization(toShare: [], read: Self.readTypes)
    }

    func snapshot(now: Date = .now, calendar: Calendar = .current) async throws -> HealthSnapshot {
        guard Self.isAvailable else { throw Failure.unavailable }
        let today = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        let bodyStart = calendar.date(byAdding: .day, value: -Self.bodyHistoryDays, to: today) ?? today
        let dailyStart = calendar.date(byAdding: .day, value: -Self.dailyHistoryDays, to: today) ?? today

        var snapshot = HealthSnapshot()

        // A type the user did not allow simply comes back empty, so one failed query must not lose the rest.
        async let weight = daily(.bodyMass, unit: .gramUnit(with: .kilo), options: .discreteAverage, from: bodyStart, to: end, calendar: calendar)
        async let bodyFat = daily(.bodyFatPercentage, unit: .percent(), options: .discreteAverage, from: bodyStart, to: end, calendar: calendar)
        async let lean = daily(.leanBodyMass, unit: .gramUnit(with: .kilo), options: .discreteAverage, from: bodyStart, to: end, calendar: calendar)
        async let energyIn = daily(.dietaryEnergyConsumed, unit: .kilocalorie(), options: .cumulativeSum, from: dailyStart, to: end, calendar: calendar)
        async let protein = daily(.dietaryProtein, unit: .gram(), options: .cumulativeSum, from: dailyStart, to: end, calendar: calendar)
        async let carbs = daily(.dietaryCarbohydrates, unit: .gram(), options: .cumulativeSum, from: dailyStart, to: end, calendar: calendar)
        async let fat = daily(.dietaryFatTotal, unit: .gram(), options: .cumulativeSum, from: dailyStart, to: end, calendar: calendar)
        async let exercise = daily(.appleExerciseTime, unit: .minute(), options: .cumulativeSum, from: dailyStart, to: end, calendar: calendar)
        async let steps = daily(.stepCount, unit: .count(), options: .cumulativeSum, from: dailyStart, to: end, calendar: calendar)
        async let active = daily(.activeEnergyBurned, unit: .kilocalorie(), options: .cumulativeSum, from: dailyStart, to: end, calendar: calendar)
        async let basal = daily(.basalEnergyBurned, unit: .kilocalorie(), options: .cumulativeSum, from: dailyStart, to: end, calendar: calendar)
        async let workouts = strengthWorkouts(from: dailyStart, to: end)
        async let height = latestHeight()

        snapshot.weight = await weight
        snapshot.bodyFat = await bodyFat.mapValues { $0 * 100 }
        snapshot.lean = await lean
        snapshot.energyIn = await energyIn
        snapshot.protein = await protein
        snapshot.carbs = await carbs
        snapshot.fat = await fat
        snapshot.exerciseMinutes = await exercise
        snapshot.steps = await steps
        snapshot.activeEnergy = await active
        snapshot.basalEnergy = await basal
        snapshot.strengthWorkouts = await workouts
        snapshot.heightCm = await height

        snapshot.dateOfBirth = try? store.dateOfBirthComponents()
        switch (try? store.biologicalSex())?.biologicalSex {
        case .female: snapshot.sex = "Female"
        case .male: snapshot.sex = "Male"
        case .other: snapshot.sex = "Other"
        default: snapshot.sex = nil
        }
        return snapshot
    }

    /// One value per day that has samples: the day's sum or average.
    private func daily(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit, options: HKStatisticsOptions,
                       from start: Date, to end: Date, calendar: Calendar) async -> [Date: Double] {
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(identifier),
                                       predicate: HKQuery.predicateForSamples(withStart: start, end: end)),
            options: options,
            anchorDate: start,
            intervalComponents: DateComponents(day: 1)
        )
        guard let collection = try? await descriptor.result(for: store) else { return [:] }
        var values: [Date: Double] = [:]
        collection.enumerateStatistics(from: start, to: end) { statistics, _ in
            let quantity = options.contains(.cumulativeSum) ? statistics.sumQuantity() : statistics.averageQuantity()
            if let quantity {
                values[calendar.startOfDay(for: statistics.startDate)] = quantity.doubleValue(for: unit)
            }
        }
        return values
    }

    private func strengthWorkouts(from start: Date, to end: Date) async -> [Date] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workout(HKQuery.predicateForSamples(withStart: start, end: end))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        guard let workouts = try? await descriptor.result(for: store) else { return [] }
        return workouts
            .filter { [.traditionalStrengthTraining, .functionalStrengthTraining].contains($0.workoutActivityType) }
            .map(\.startDate)
    }

    private func latestHeight() async -> Double? {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.height))],
            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)],
            limit: 1
        )
        return (try? await descriptor.result(for: store))?.first?.quantity.doubleValue(for: .meterUnit(with: .centi))
    }
}
