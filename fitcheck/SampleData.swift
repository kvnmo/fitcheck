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

/// A made-up but self-consistent person, used until Apple Health, Hevy, Renpho
/// and DEXA imports are wired up. The numbers differ from the design mock-ups.
enum SampleData {
    // Profile and goals
    static let startWeight = 84.0
    static let goalWeight = 76.0
    static let goalBodyFat = 15.0
    static let heightCm = 178.0
    static let weekdayLimit = 1800
    static let weekendLimit = 2100
    static let proteinTarget = 150

    static let todayLabel = "Thu Dec 3"
    static let weekLabel = "Nov 29 – Dec 5"
    static let scaleDateLabel = "Dec 2"

    static let body = BodyComposition(weight: 79.6, bone: 3.4, muscle: 60.3, heightCm: heightCm)
    static var goalBMI: Double { BodyComposition.index(goalWeight, heightCm) }

    static let changeFromLastWeek = -0.3
    static let lastWeekWeight = 80.1
    static let predictedWeight = 79.5
    static let goalDateAtLimits = "Jan 17"

    // MARK: Week

    static let week: [DayLog] = [
        DayLog(id: 0, letter: "S", dayOfMonth: 29, eaten: 1917, limit: 1800, weight: 80.0, bodyFat: 20.4,
               protein: 128, carbs: 205, fat: 65, exerciseMinutes: 24, steps: 6240),
        DayLog(id: 1, letter: "M", dayOfMonth: 30, eaten: 1640, limit: 1800, weight: 79.9, bodyFat: 20.3,
               protein: 142, carbs: 160, fat: 48, exerciseMinutes: 58, steps: 8410),
        DayLog(id: 2, letter: "T", dayOfMonth: 1, eaten: 1713, limit: 1800, weight: 79.8, bodyFat: 20.2,
               protein: 150, carbs: 168, fat: 49, exerciseMinutes: 12, steps: 7150),
        DayLog(id: 3, letter: "W", dayOfMonth: 2, eaten: 1989, limit: 1800, weight: 79.6, bodyFat: 20.0,
               protein: 136, carbs: 215, fat: 65, exerciseMinutes: 64, steps: 9320),
        DayLog(id: 4, letter: "T", dayOfMonth: 3, eaten: 1421, limit: 1800,
               protein: 118, carbs: 136, fat: 45, exerciseMinutes: 35, steps: 5480, isToday: true),
        DayLog(id: 5, letter: "F", dayOfMonth: 4, limit: 2100),
        DayLog(id: 6, letter: "S", dayOfMonth: 5, limit: 2100),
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
        .init(0.0000, 84.00), .init(0.0209, 83.91), .init(0.0453, 83.74), .init(0.0665, 83.70), .init(0.0944, 83.27),
        .init(0.1188, 83.54), .init(0.1397, 83.44), .init(0.1644, 83.19), .init(0.1924, 83.25), .init(0.2168, 82.78),
        .init(0.2376, 82.92), .init(0.2553, 83.09), .init(0.3426, 83.44), .init(0.3600, 83.78), .init(0.3915, 83.64),
        .init(0.4091, 83.69), .init(0.4894, 84.44), .init(0.5106, 84.15), .init(0.5315, 84.30), .init(0.5594, 84.03),
        .init(0.5838, 83.61), .init(0.6082, 83.79), .init(0.6224, 83.54), .init(0.6853, 83.33), .init(0.7062, 83.25),
        .init(0.7309, 82.62), .init(0.7518, 82.66), .init(0.7797, 82.34), .init(0.8041, 82.09), .init(0.8285, 82.12),
        .init(0.8532, 81.45), .init(0.8776, 81.23), .init(0.9021, 80.95), .init(0.9229, 80.56), .init(0.9544, 80.61),
        .init(0.9685, 80.20), .init(0.9929, 79.90), .init(0.9965, 79.80), .init(1.0000, 79.60),
    ]

    static let leanHistory: [SeriesPoint] = [
        .init(0.0000, 64.23), .init(0.0209, 64.28), .init(0.0453, 64.24), .init(0.0665, 64.03), .init(0.0944, 64.48),
        .init(0.1188, 64.28), .init(0.1397, 64.19), .init(0.1644, 64.27), .init(0.1924, 63.90), .init(0.2168, 64.25),
        .init(0.2376, 64.29), .init(0.2553, 64.11), .init(0.3426, 64.26), .init(0.3600, 63.85), .init(0.3915, 63.97),
        .init(0.4091, 64.21), .init(0.4894, 63.95), .init(0.5106, 64.21), .init(0.5315, 63.90), .init(0.5594, 63.75),
        .init(0.5838, 64.07), .init(0.6082, 63.85), .init(0.6224, 64.10), .init(0.6853, 63.99), .init(0.7062, 63.62),
        .init(0.7309, 63.92), .init(0.7518, 63.76), .init(0.7797, 63.89), .init(0.8041, 64.07), .init(0.8285, 63.61),
        .init(0.8532, 63.79), .init(0.8776, 63.70), .init(0.9021, 63.67), .init(0.9229, 64.05), .init(0.9544, 63.66),
        .init(0.9929, 63.75), .init(0.9965, 63.72), .init(1.0000, 63.70),
    ]

    /// Weekly averages for the last twelve weeks, oldest first.
    static let weeklyAverages: [Double] = [82.6, 82.3, 82.1, 81.6, 81.4, 81.5, 81.0, 80.8, 80.6, 80.3, 80.1, 79.8]
    static let weeklyAverageLabels: [(index: Int, text: String)] = [(0, "Sep 13"), (3, "Oct 4"), (7, "Nov 1"), (11, "this week")]

    // MARK: Forecast (x: days from Dec 1)

    static let forecastOriginLabel = "Dec 1"
    static let forecastOrigin = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 12, day: 1).date ?? .now
    static let forecastStartWeight = 79.7

    static let weighIns: [SeriesPoint] = [
        .init(-41, 81.35), .init(-40, 81.05), .init(-39, 81.50), .init(-38, 81.20), .init(-37, 80.80), .init(-36, 81.15),
        .init(-35, 80.80), .init(-34, 81.15), .init(-32, 81.20), .init(-31, 80.65), .init(-30, 80.90), .init(-29, 80.60),
        .init(-28, 80.70), .init(-27, 81.15), .init(-25, 80.55), .init(-24, 80.70), .init(-23, 80.50), .init(-22, 80.25),
        .init(-21, 80.85), .init(-20, 80.50), .init(-19, 80.50), .init(-18, 80.50), .init(-17, 79.95), .init(-15, 80.45),
        .init(-14, 80.40), .init(-13, 80.20), .init(-12, 80.45), .init(-11, 79.80), .init(-10, 80.05), .init(-8, 80.20),
        .init(-7, 79.95), .init(-6, 80.30), .init(-4, 79.95), .init(-3, 80.25), .init(-2, 80.00), .init(-1, 79.90),
        .init(0, 79.80),
    ]

    /// Six-week trend through the weigh-ins: weight at day -41 and day 0.
    static let trend = (start: 81.25, end: 79.75)
    static var trendPerWeek: Double { (trend.end - trend.start) / 41 * 7 }

    static let forecastPaths: [ForecastPath] = [
        ForecastPath(id: "limits every day", ratePerWeek: -0.55),
        ForecastPath(id: "75 % of deficit goal", ratePerWeek: -0.4125),
        ForecastPath(id: "50 % of deficit goal", ratePerWeek: -0.275),
    ]

    // MARK: Week by week

    static let weeksLabel = "Nov 1 – Dec 5"
    static let recentWeeks: [PeriodSummary] = [
        PeriodSummary(id: "Nov 1", weight: 80.8, lean: 63.9, bodyFat: 20.9, intake: 1850, limit: 1886, delta: -252,
                      protein: 131, carbs: 198, fat: 62, exerciseMinutes: 185, steps: 7420),
        PeriodSummary(id: "8", weight: 80.6, lean: 63.8, bodyFat: 20.8, intake: 1840, limit: 1886, delta: -322,
                      protein: 138, carbs: 182, fat: 58, exerciseMinutes: 210, steps: 8010),
        PeriodSummary(id: "15", weight: 80.3, lean: 63.8, bodyFat: 20.5, intake: 1925, limit: 1886, delta: 273,
                      protein: 127, carbs: 210, fat: 66, exerciseMinutes: 150, steps: 6890),
        PeriodSummary(id: "22", weight: 80.1, lean: 63.7, bodyFat: 20.5, intake: 1830, limit: 1886, delta: -392,
                      protein: 135, carbs: 190, fat: 60, exerciseMinutes: 195, steps: 7630),
        PeriodSummary(id: "29", weight: 79.8, lean: 63.7, bodyFat: 20.2, intake: 1736, limit: 1886, delta: -320,
                      protein: 135, carbs: 177, fat: 54, exerciseMinutes: 193, steps: 7320),
    ]
    static let recentWeeksAverage = PeriodSummary(id: "Avg", weight: 80.3, bodyFat: 20.6, intake: 1836, limit: 1886, delta: -203,
                                                  protein: 133, carbs: 191, fat: 60, exerciseMinutes: 187, steps: 7454)

    // MARK: Training

    static let sessionsThisMonth = (count: 12, month: "Nov")
    static let weeklySessions: [(label: String, count: Int, isCurrent: Bool)] = [
        ("O25", 3, false), ("N1", 3, false), ("8", 3, false), ("15", 2, false), ("22", 3, false), ("29", 2, true),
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
        ("36.1 kg", "skeletal muscle"), ("58.4 %", "body water"), ("7", "visceral fat"),
        ("1,745 kcal", "BMR"), ("31", "metabolic age"), ("0.86", "waist-to-hip"),
    ]

    static let segmentsDateLabel = "scale · Dec 2"
    static let segments: [BodySegment] = [
        BodySegment(id: "L arm", fatKg: 0.92, fatPosition: 0.38, muscleKg: 3.62, musclePosition: 0.55),
        BodySegment(id: "R arm", fatKg: 0.9, fatPosition: 0.37, muscleKg: 3.7, musclePosition: 0.58),
        BodySegment(id: "Trunk", fatKg: 8.4, fatPosition: 0.70, muscleKg: 28.6, musclePosition: 0.62),
        BodySegment(id: "L leg", fatKg: 2.52, fatPosition: 0.48, muscleKg: 10.35, musclePosition: 0.64),
        BodySegment(id: "R leg", fatKg: 2.5, fatPosition: 0.47, muscleKg: 10.45, musclePosition: 0.66),
    ]
}
