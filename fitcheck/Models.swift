import Foundation

// MARK: - Models

struct SeriesPoint: Hashable {
    let x: Double
    let y: Double

    init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }
}

/// A weigh-in and what is known about what it is made of. Apple Health supplies
/// weight and, from a smart scale, lean mass; bone only comes from richer sources.
struct BodyComposition {
    let weight: Double
    /// Everything that is not fat, kg.
    var lean: Double?
    var bone: Double?
    var heightCm: Double?

    /// Lean mass without bone; the whole of lean mass when bone is unknown.
    var muscle: Double? { lean.map { $0 - (bone ?? 0) } }
    var fat: Double? { lean.map { max(0, weight - $0) } }
    var bodyFatPercent: Double? { fat.map { $0 / weight * 100 } }
    var bmi: Double? { heightCm.map { Self.index(weight, $0) } }
    var ffmi: Double? {
        guard let lean, let heightCm else { return nil }
        return Self.index(lean, heightCm)
    }

    static func index(_ kg: Double, _ heightCm: Double) -> Double {
        let m = heightCm / 100
        return kg / (m * m)
    }
}

/// A DEXA scan entered by hand or imported. Values stay nil until they are filled in.
struct DexaScan {
    /// Shown beside the source switch, e.g. "BodySpec · Nov · every 3 mo".
    let label: String
    /// Shown in the legend, e.g. "DEXA · Nov".
    let legend: String
    var bodyFatPercent: Double?
    var ffmi: Double?
}

struct DayLog: Identifiable {
    let id: Int
    let letter: String
    let dayOfMonth: Int
    /// kcal eaten; for days without a food log this is an estimate.
    var eaten: Int?
    var isEstimate = false
    let limit: Int
    var weight: Double?
    var bodyFat: Double?
    var protein: Int?
    var carbs: Int?
    var fat: Int?
    var exerciseMinutes: Int?
    var steps: Int?
    var isToday = false

    var delta: Int? { eaten.map { $0 - limit } }
}

struct Macro: Identifiable {
    let id: String
    let grams: Int
    let kcalPerGram: Int
    var targetGrams: Int?

    var kcal: Int { grams * kcalPerGram }
}

struct PeriodSummary: Identifiable {
    let id: String
    var weight: Double?
    var lean: Double?
    var bodyFat: Double?
    var intake: Int?
    var limit: Int?
    var delta: Int?
    var protein: Int?
    var carbs: Int?
    var fat: Int?
    var exerciseMinutes: Int?
    var steps: Int?
}

struct ForecastPath: Identifiable {
    let id: String
    /// kg per week, negative when losing.
    let ratePerWeek: Double
}

struct Lift: Identifiable {
    let id: String
    let estimatedMax: Int
    /// Strength-standard scale ends, lb.
    let scale: ClosedRange<Double>
    /// Lower bound of beginner, novice, intermediate, advanced, elite.
    let thresholds: [Double]
    /// x is the fraction of the Sep–Dec window, y the session's estimated 1RM.
    let sessions: [SeriesPoint]
    let trend: (start: Double, end: Double)
    let topSet: String
    let ratePerWeek: Double
    let planSets: Int
    let planReps: Int
    /// lb added per week by the suggested plan, before rounding to 5 lb plates.
    let planStep: Double

    static let levels = ["", "beginner", "novice", "intermediate", "advanced", "elite"]

    /// The next level above the current estimated max.
    var nextLevel: (name: String, value: Int) {
        let index = thresholds.firstIndex { $0 > Double(estimatedMax) } ?? thresholds.count - 1
        return (Self.levels[index + 1], Int(thresholds[index]))
    }
}

struct PlanWeek: Hashable {
    var sets: Int
    var reps: Int
    var weight: Int

    /// Epley estimate.
    var estimatedMax: Int { Int((Double(weight) * (1 + Double(reps) / 30)).rounded()) }
    var volume: Int { sets * reps * weight }
}

extension Lift {
    var suggestedPlan: [PlanWeek] {
        let base = Int((Double(estimatedMax) / (1 + Double(planReps) / 30) + 0.01) / 5) * 5
        return (0..<6).map { week in
            PlanWeek(sets: planSets, reps: planReps, weight: base + 5 * Int(Double(week) * planStep / 5))
        }
    }

    /// 1-based week in which `plan` first reaches the next level, if it does.
    func weekReachingNextLevel(in plan: [PlanWeek]) -> Int? {
        plan.firstIndex { $0.estimatedMax >= nextLevel.value }.map { $0 + 1 }
    }
}

struct AccessoryLift: Identifiable {
    let id: String
    let bestSet: String
    let estimatedMax: Int
    let next: String
}

enum SegmentLevel {
    case low, standard, high
}

struct BodySegment: Identifiable {
    let id: String
    let fatKg: Double
    /// Marker position along the low–std–high scale, 0...1.
    let fatPosition: Double
    let muscleKg: Double
    let musclePosition: Double

    var fatLevel: SegmentLevel { Self.level(fatPosition) }
    var muscleLevel: SegmentLevel { Self.level(musclePosition) }

    private static func level(_ position: Double) -> SegmentLevel {
        position < 1.0 / 3 ? .low : position < 2.0 / 3 ? .standard : .high
    }
}
