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

struct BodyComposition {
    let weight: Double
    let bone: Double
    let muscle: Double
    let heightCm: Double

    var lean: Double { bone + muscle }
    var fat: Double { max(0, weight - lean) }
    var bodyFatPercent: Double { fat / weight * 100 }
    var bmi: Double { Self.index(weight, heightCm) }
    var ffmi: Double { Self.index(lean, heightCm) }

    static func index(_ kg: Double, _ heightCm: Double) -> Double {
        let m = heightCm / 100
        return kg / (m * m)
    }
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

// MARK: - Sample data

/// Stand-in data matching the design until Apple Health, Hevy, Renpho and
/// DEXA imports are wired up.
enum SampleData {
    // Profile and goals
    static let startWeight = 80.0
    static let goalWeight = 72.0
    static let goalBodyFat = 16.0
    static let heightCm = 171.0
    static let weekdayLimit = 1650
    static let weekendLimit = 1950
    static let proteinTarget = 150

    static let todayLabel = "Thu Dec 3"
    static let weekLabel = "Nov 29 – Dec 5"
    static let scaleDateLabel = "Dec 2"

    static let body = BodyComposition(weight: 77.3, bone: 4.2, muscle: 55.0, heightCm: heightCm)
    static var goalBMI: Double { BodyComposition.index(goalWeight, heightCm) }

    static let changeFromLastWeek = 0.1
    static let lastWeekWeight = 77.5
    static let predictedWeight = 76.8
    static let goalDateAtLimits = "Jan 20"

    // MARK: Week

    static let week: [DayLog] = [
        DayLog(id: 0, letter: "S", dayOfMonth: 29, eaten: 2034, isEstimate: true, limit: 1650,
               exerciseMinutes: 5, steps: 2419),
        DayLog(id: 1, letter: "M", dayOfMonth: 30, eaten: 1015, limit: 1650, weight: 77.9, bodyFat: 23.8,
               protein: 38, carbs: 82, fat: 59, exerciseMinutes: 2, steps: 1261),
        DayLog(id: 2, letter: "T", dayOfMonth: 1, eaten: 1374, limit: 1650, weight: 77.6, bodyFat: 23.6,
               protein: 67, carbs: 151, fat: 57, exerciseMinutes: 92, steps: 8319),
        DayLog(id: 3, letter: "W", dayOfMonth: 2, eaten: 2147, isEstimate: true, limit: 1650, weight: 77.3,
               bodyFat: 23.4, steps: 1721),
        DayLog(id: 4, letter: "T", dayOfMonth: 3, eaten: 1230, limit: 1650,
               protein: 37, carbs: 93, fat: 81, exerciseMinutes: 2, steps: 2060, isToday: true),
        DayLog(id: 5, letter: "F", dayOfMonth: 4, limit: 1950),
        DayLog(id: 6, letter: "S", dayOfMonth: 5, limit: 1950),
    ]

    static var today: DayLog { week.first(where: \.isToday) ?? week[0] }
    static var weekDelta: Int { week.compactMap(\.delta).reduce(0, +) }
    static var weekDeltaPerDay: Int { average(week.compactMap(\.delta)) ?? 0 }

    static var todayMacros: [Macro] {
        [
            Macro(id: "Protein", grams: today.protein ?? 0, kcalPerGram: 4, targetGrams: proteinTarget),
            Macro(id: "Carbs", grams: today.carbs ?? 0, kcalPerGram: 4),
            Macro(id: "Fat", grams: today.fat ?? 0, kcalPerGram: 9),
        ]
    }

    static func average(_ values: [Int]) -> Int? {
        values.isEmpty ? nil : Int((Double(values.reduce(0, +)) / Double(values.count)).rounded())
    }

    static func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    // MARK: Weight history (x: fraction of Feb 18 – Dec 2)

    static let historyLabels = ["Feb 18", "Jul", "Dec 2"]

    static let weightHistory: [SeriesPoint] = [
        .init(0.0000, 79.24), .init(0.0209, 79.54), .init(0.0453, 78.75), .init(0.0665, 78.88), .init(0.0944, 78.75),
        .init(0.1188, 79.89), .init(0.1397, 78.66), .init(0.1644, 79.08), .init(0.1924, 78.37), .init(0.2168, 77.77),
        .init(0.2376, 78.05), .init(0.2553, 78.88), .init(0.3426, 79.94), .init(0.3600, 80.20), .init(0.3915, 80.50),
        .init(0.4091, 80.35), .init(0.4894, 80.70), .init(0.5106, 80.38), .init(0.5315, 80.08), .init(0.5594, 79.74),
        .init(0.5838, 79.44), .init(0.6082, 78.95), .init(0.6224, 79.22), .init(0.6853, 79.62), .init(0.7062, 79.44),
        .init(0.7309, 79.45), .init(0.7518, 78.91), .init(0.7797, 77.55), .init(0.8041, 76.65), .init(0.8285, 76.54),
        .init(0.8532, 76.15), .init(0.8776, 76.47), .init(0.9021, 75.83), .init(0.9229, 76.20), .init(0.9544, 76.91),
        .init(0.9685, 77.56), .init(0.9929, 77.92), .init(0.9965, 77.62), .init(1.0000, 77.30),
    ]

    static let leanHistory: [SeriesPoint] = [
        .init(0.0000, 62.12), .init(0.0209, 61.54), .init(0.0453, 60.85), .init(0.0665, 60.92), .init(0.0944, 61.26),
        .init(0.1188, 63.50), .init(0.1397, 61.53), .init(0.1644, 61.16), .init(0.1924, 61.17), .init(0.2168, 60.79),
        .init(0.2376, 61.11), .init(0.2553, 62.93), .init(0.3426, 61.97), .init(0.3600, 61.43), .init(0.3915, 61.58),
        .init(0.4091, 61.49), .init(0.4894, 61.12), .init(0.5106, 61.07), .init(0.5315, 61.33), .init(0.5594, 60.92),
        .init(0.5838, 60.97), .init(0.6082, 60.89), .init(0.6224, 61.54), .init(0.6853, 60.99), .init(0.7062, 61.06),
        .init(0.7309, 60.99), .init(0.7518, 60.63), .init(0.7797, 60.94), .init(0.8041, 61.33), .init(0.8285, 60.92),
        .init(0.8532, 60.52), .init(0.8776, 60.99), .init(0.9021, 61.24), .init(0.9229, 61.17), .init(0.9544, 61.81),
        .init(0.9929, 59.25), .init(0.9965, 59.25), .init(1.0000, 59.15),
    ]

    /// Weekly averages for the last twelve weeks, oldest first.
    static let weeklyAverages: [Double] = [79.4, 78.9, 77.5, 76.6, 76.5, 76.1, 76.4, 75.8, 76.2, 76.9, 77.5, 77.6]
    static let weeklyAverageLabels: [(index: Int, text: String)] = [(0, "Sep 13"), (3, "Oct 4"), (7, "Nov 1"), (11, "this week")]

    // MARK: Forecast (x: days from Dec 1)

    static let forecastOriginLabel = "Dec 1"
    static let forecastOrigin = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 12, day: 1).date ?? .now
    static let forecastStartWeight = 77.35

    static let weighIns: [SeriesPoint] = [
        .init(-41, 76.10), .init(-40, 76.30), .init(-39, 75.35), .init(-38, 75.85), .init(-37, 75.90), .init(-36, 76.80),
        .init(-35, 76.45), .init(-34, 75.55), .init(-33, 77.10), .init(-32, 76.50), .init(-31, 76.60), .init(-30, 76.40),
        .init(-29, 76.35), .init(-28, 75.95), .init(-27, 75.35), .init(-26, 75.40), .init(-25, 75.30), .init(-24, 75.75),
        .init(-23, 76.10), .init(-22, 76.65), .init(-21, 76.10), .init(-20, 75.90), .init(-19, 76.00), .init(-18, 76.65),
        .init(-17, 77.48), .init(-15, 77.70), .init(-14, 77.95), .init(-13, 77.10), .init(-12, 76.25), .init(-11, 76.20),
        .init(-10, 76.75), .init(-8, 77.50), .init(-1, 77.85), .init(0, 77.55),
    ]

    /// Six-week trend through the weigh-ins: weight at day -41 and day 0.
    static let trend = (start: 75.77, end: 77.20)
    static var trendPerWeek: Double { (trend.end - trend.start) / 41 * 7 }

    static let forecastPaths: [ForecastPath] = [
        ForecastPath(id: "limits every day", ratePerWeek: -0.75),
        ForecastPath(id: "75 % of deficit goal", ratePerWeek: -0.5625),
        ForecastPath(id: "50 % of deficit goal", ratePerWeek: -0.375),
    ]

    // MARK: Week by week

    static let weeksLabel = "Nov 1 – Dec 5"
    static let recentWeeks: [PeriodSummary] = [
        PeriodSummary(id: "Nov 1", weight: 75.8, lean: 61.27, bodyFat: 19.0, limit: 1736),
        PeriodSummary(id: "8", weight: 76.2, lean: 61.21, bodyFat: 19.5, limit: 1736),
        PeriodSummary(id: "15", weight: 76.9, lean: 61.87, bodyFat: 19.4, limit: 1736),
        PeriodSummary(id: "22", weight: 77.5, limit: 1736),
        PeriodSummary(id: "29", weight: 77.6, lean: 59.22, bodyFat: 23.6, intake: 1560, limit: 1650, delta: -450,
                      protein: 47, carbs: 109, fat: 66, exerciseMinutes: 101, steps: 3156),
    ]
    static let recentWeeksAverage = PeriodSummary(id: "Avg", weight: 76.5, bodyFat: 19.9, intake: 1560, limit: 1736, delta: -450,
                                                  protein: 47, carbs: 109, fat: 66, exerciseMinutes: 101, steps: 3156)

    // MARK: Training

    static let sessionsThisMonth = (count: 9, month: "Nov")
    static let weeklySessions: [(label: String, count: Int, isCurrent: Bool)] = [
        ("O25", 3, false), ("N1", 3, false), ("8", 2, false), ("15", 3, false), ("22", 1, false), ("29", 0, true),
    ]
    static var sessionsThisWeek: Int { weeklySessions.last?.count ?? 0 }
    static var exerciseMinutesThisWeek: Int { week.compactMap(\.exerciseMinutes).reduce(0, +) }
    static var bodyweightLb: Double { body.weight * 2.20462 }

    static let lifts: [Lift] = [
        Lift(id: "Bench", estimatedMax: 149, scale: 60...400, thresholds: [103, 154, 217, 291, 372],
             sessions: [.init(0.000, 125), .init(0.077, 136), .init(0.154, 120), .init(0.231, 135), .init(0.308, 135),
                        .init(0.385, 140), .init(0.539, 139), .init(0.615, 143), .init(0.692, 149), .init(0.846, 147)],
             trend: (126.6, 153.5), topSet: "135 × 3", ratePerWeek: 2.3, planSets: 3, planReps: 5, planStep: 2.5),
        Lift(id: "Squat", estimatedMax: 274, scale: 80...520, thresholds: [141, 206, 287, 381, 483],
             sessions: [.init(0.011, 259), .init(0.055, 270), .init(0.088, 259), .init(0.132, 241), .init(0.209, 260),
                        .init(0.286, 253), .init(0.363, 273), .init(0.439, 263), .init(0.593, 274), .init(0.670, 270)],
             trend: (255.6, 278.5), topSet: "245 × 3", ratePerWeek: 1.8, planSets: 3, planReps: 5, planStep: 5),
        Lift(id: "Deadlift", estimatedMax: 315, scale: 100...600, thresholds: [173, 246, 336, 440, 552],
             sessions: [.init(0.000, 226), .init(0.077, 274), .init(0.154, 255), .init(0.231, 222), .init(0.308, 263),
                        .init(0.385, 278), .init(0.539, 261), .init(0.615, 289), .init(0.692, 315), .init(0.846, 239)],
             trend: (246.2, 287.8), topSet: "305 × 1", ratePerWeek: 3.2, planSets: 1, planReps: 5, planStep: 5),
    ]
    static let liftChartLabels = (start: "Sep", end: "Dec")

    static let accessoryLifts: [AccessoryLift] = [
        AccessoryLift(id: "Pause squat", bestSet: "200 × 5", estimatedMax: 233, next: "205 × 5"),
        AccessoryLift(id: "Bent-over row", bestSet: "135 × 8", estimatedMax: 171, next: "140 × 8"),
        AccessoryLift(id: "DB bench, pair", bestSet: "100 × 10", estimatedMax: 133, next: "110 × 8"),
        AccessoryLift(id: "DB Romanian DL, pair", bestSet: "90 × 12", estimatedMax: 126, next: "100 × 10"),
        AccessoryLift(id: "Lat pulldown", bestSet: "77 × 12", estimatedMax: 108, next: "82 × 12"),
    ]

    // MARK: Body

    static let bodyStats: [(value: String, label: String)] = [
        ("35.2 kg", "skeletal muscle"), ("59.2 %", "body water"), ("5", "visceral fat"),
        ("1,708 kcal", "BMR"), ("24", "metabolic age"), ("0.76", "waist-to-hip"),
    ]

    static let segmentsDateLabel = "scale · Feb"
    static let segments: [BodySegment] = [
        BodySegment(id: "L arm", fatKg: 0.96, fatPosition: 0.30, muscleKg: 3.55, musclePosition: 0.36),
        BodySegment(id: "R arm", fatKg: 0.96, fatPosition: 0.30, muscleKg: 3.55, musclePosition: 0.36),
        BodySegment(id: "Trunk", fatKg: 9.06, fatPosition: 0.82, muscleKg: 27.35, musclePosition: 0.72),
        BodySegment(id: "L leg", fatKg: 2.64, fatPosition: 0.52, muscleKg: 10.3, musclePosition: 0.60),
        BodySegment(id: "R leg", fatKg: 2.64, fatPosition: 0.52, muscleKg: 10.3, musclePosition: 0.60),
    ]
}
