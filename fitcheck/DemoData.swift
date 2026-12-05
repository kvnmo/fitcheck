#if DEBUG
import Foundation

extension Goals {
    static let demo = Goals(startWeight: 84, goalWeight: 76, goalBodyFat: 15, heightCm: 178,
                            weekdayLimit: 1800, weekendLimit: 2100, proteinTarget: 150)
}

/// A made-up person for Xcode previews and App Store screenshots. Compiled into
/// debug builds only; release builds show nothing but the user's own data.
/// Launch with `-demoData YES` to see it in the simulator.
extension ReportData {
    static let demo: ReportData = {
        var data = ReportData()
        data.startWeight = 84.0
        data.goalWeight = 76.0
        data.goalBodyFat = 15
        data.heightCm = 178
        data.weekdayLimit = 1800
        data.weekendLimit = 2100
        data.proteinTarget = 150

        data.todayLabel = "Thu Dec 3"
        data.weekLabel = "Nov 29 – Dec 5"
        data.weeksLabel = "Nov 1 – Dec 5"
        data.scaleDateLabel = "Dec 2"

        data.body = BodyComposition(weight: 79.6, lean: 63.7, bone: 3.4, heightCm: 178)
        data.changeFromLastWeek = -0.3
        data.lastWeekWeight = 80.1
        data.predictedWeight = 79.5
        data.goalDateAtLimits = "Jan 17"

        data.week = [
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

        data.historyLabels = ["Feb 18", "Jul", "Dec 2"]
        data.weightHistory = [
        .init(0.0000, 84.00), .init(0.0209, 83.91), .init(0.0453, 83.74), .init(0.0665, 83.70), .init(0.0944, 83.27),
        .init(0.1188, 83.54), .init(0.1397, 83.44), .init(0.1644, 83.19), .init(0.1924, 83.25), .init(0.2168, 82.78),
        .init(0.2376, 82.92), .init(0.2553, 83.09), .init(0.3426, 83.44), .init(0.3600, 83.78), .init(0.3915, 83.64),
        .init(0.4091, 83.69), .init(0.4894, 84.44), .init(0.5106, 84.15), .init(0.5315, 84.30), .init(0.5594, 84.03),
        .init(0.5838, 83.61), .init(0.6082, 83.79), .init(0.6224, 83.54), .init(0.6853, 83.33), .init(0.7062, 83.25),
        .init(0.7309, 82.62), .init(0.7518, 82.66), .init(0.7797, 82.34), .init(0.8041, 82.09), .init(0.8285, 82.12),
        .init(0.8532, 81.45), .init(0.8776, 81.23), .init(0.9021, 80.95), .init(0.9229, 80.56), .init(0.9544, 80.61),
        .init(0.9685, 80.20), .init(0.9929, 79.90), .init(0.9965, 79.80), .init(1.0000, 79.60),
    ]
        data.leanHistory = [
        .init(0.0000, 64.23), .init(0.0209, 64.28), .init(0.0453, 64.24), .init(0.0665, 64.03), .init(0.0944, 64.48),
        .init(0.1188, 64.28), .init(0.1397, 64.19), .init(0.1644, 64.27), .init(0.1924, 63.90), .init(0.2168, 64.25),
        .init(0.2376, 64.29), .init(0.2553, 64.11), .init(0.3426, 64.26), .init(0.3600, 63.85), .init(0.3915, 63.97),
        .init(0.4091, 64.21), .init(0.4894, 63.95), .init(0.5106, 64.21), .init(0.5315, 63.90), .init(0.5594, 63.75),
        .init(0.5838, 64.07), .init(0.6082, 63.85), .init(0.6224, 64.10), .init(0.6853, 63.99), .init(0.7062, 63.62),
        .init(0.7309, 63.92), .init(0.7518, 63.76), .init(0.7797, 63.89), .init(0.8041, 64.07), .init(0.8285, 63.61),
        .init(0.8532, 63.79), .init(0.8776, 63.70), .init(0.9021, 63.67), .init(0.9229, 64.05), .init(0.9544, 63.66),
        .init(0.9929, 63.75), .init(0.9965, 63.72), .init(1.0000, 63.70),
    ]
        data.weeklyAverages = [82.6, 82.3, 82.1, 81.6, 81.4, 81.5, 81.0, 80.8, 80.6, 80.3, 80.1, 79.8]
        data.weeklyAverageLabels = [(0, "Sep 13"), (3, "Oct 4"), (7, "Nov 1"), (11, "this week")]

        data.forecastOriginLabel = "Dec 1"
        data.forecastOrigin = DateComponents(calendar: .init(identifier: .gregorian), year: 2026, month: 12, day: 1).date ?? .now
        data.forecastStartWeight = 79.7
        data.weighIns = [
        .init(-41, 81.35), .init(-40, 81.05), .init(-39, 81.50), .init(-38, 81.20), .init(-37, 80.80), .init(-36, 81.15),
        .init(-35, 80.80), .init(-34, 81.15), .init(-32, 81.20), .init(-31, 80.65), .init(-30, 80.90), .init(-29, 80.60),
        .init(-28, 80.70), .init(-27, 81.15), .init(-25, 80.55), .init(-24, 80.70), .init(-23, 80.50), .init(-22, 80.25),
        .init(-21, 80.85), .init(-20, 80.50), .init(-19, 80.50), .init(-18, 80.50), .init(-17, 79.95), .init(-15, 80.45),
        .init(-14, 80.40), .init(-13, 80.20), .init(-12, 80.45), .init(-11, 79.80), .init(-10, 80.05), .init(-8, 80.20),
        .init(-7, 79.95), .init(-6, 80.30), .init(-4, 79.95), .init(-3, 80.25), .init(-2, 80.00), .init(-1, 79.90),
        .init(0, 79.80),
    ]
        data.trend = (start: 81.25, end: 79.75)
        data.trendPerWeek = (79.75 - 81.25) / 41 * 7
        data.forecastPaths = [
            ForecastPath(id: "limits every day", ratePerWeek: -0.55),
            ForecastPath(id: "75 % of deficit goal", ratePerWeek: -0.4125),
            ForecastPath(id: "50 % of deficit goal", ratePerWeek: -0.275),
        ]

        data.recentWeeks = [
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
        data.recentWeeksAverage = PeriodSummary(id: "Avg", weight: 80.3, bodyFat: 20.6, intake: 1836, limit: 1886, delta: -203,
                                                protein: 133, carbs: 191, fat: 60, exerciseMinutes: 187, steps: 7454)

        data.sessionsThisMonth = (count: 12, month: "Nov")
        data.weeklySessions = [
            ("O25", 3, false), ("N1", 3, false), ("8", 3, false), ("15", 2, false), ("22", 3, false), ("29", 2, true),
        ]

        data.lifts = [
            Lift(id: "Bench", estimatedMax: 185, scale: 60...400, thresholds: [103, 154, 217, 291, 372],
                 sessions: [.init(0.000, 168), .init(0.083, 172), .init(0.167, 170), .init(0.250, 175), .init(0.333, 173),
                            .init(0.417, 178), .init(0.542, 177), .init(0.625, 181), .init(0.708, 185), .init(0.833, 183)],
                 trend: (168.5, 186.0), topSet: "165 × 4", ratePerWeek: 1.4, planSets: 3, planReps: 5, planStep: 2.5),
            Lift(id: "Squat", estimatedMax: 245, scale: 80...520, thresholds: [141, 206, 287, 381, 483],
                 sessions: [.init(0.010, 222), .init(0.060, 228), .init(0.090, 224), .init(0.140, 219), .init(0.210, 231),
                            .init(0.290, 229), .init(0.360, 238), .init(0.440, 235), .init(0.590, 245), .init(0.670, 242)],
                 trend: (221.0, 247.5), topSet: "215 × 4", ratePerWeek: 2.1, planSets: 3, planReps: 5, planStep: 5),
            Lift(id: "Deadlift", estimatedMax: 295, scale: 100...600, thresholds: [173, 246, 336, 440, 552],
                 sessions: [.init(0.000, 262), .init(0.083, 270), .init(0.167, 266), .init(0.250, 259), .init(0.333, 275),
                            .init(0.417, 281), .init(0.542, 278), .init(0.625, 288), .init(0.708, 295), .init(0.833, 284)],
                 trend: (261.0, 293.0), topSet: "275 × 2", ratePerWeek: 2.5, planSets: 1, planReps: 5, planStep: 5),
        ]
        data.liftChartLabels = (start: "Sep", end: "Dec")
        data.accessoryLifts = [
            AccessoryLift(id: "Front squat", bestSet: "165 × 5", estimatedMax: 193, next: "170 × 5"),
            AccessoryLift(id: "Barbell row", bestSet: "145 × 8", estimatedMax: 184, next: "150 × 8"),
            AccessoryLift(id: "Overhead press", bestSet: "95 × 6", estimatedMax: 114, next: "100 × 5"),
            AccessoryLift(id: "Romanian deadlift", bestSet: "185 × 8", estimatedMax: 234, next: "190 × 8"),
            AccessoryLift(id: "Lat pulldown", bestSet: "120 × 10", estimatedMax: 160, next: "125 × 10"),
        ]

        data.dexa = DexaScan(label: "Clinic · Nov · every 3 mo", legend: "DEXA · Nov")
        data.bodyStats = [
            ("36.1 kg", "skeletal muscle"), ("58.4 %", "body water"), ("7", "visceral fat"),
            ("1,745 kcal", "BMR"), ("31", "metabolic age"), ("0.86", "waist-to-hip"),
        ]
        data.segmentsDateLabel = "scale · Dec 2"
        data.segments = [
        BodySegment(id: "L arm", fatKg: 0.92, fatPosition: 0.38, muscleKg: 3.62, musclePosition: 0.55),
        BodySegment(id: "R arm", fatKg: 0.9, fatPosition: 0.37, muscleKg: 3.7, musclePosition: 0.58),
        BodySegment(id: "Trunk", fatKg: 8.4, fatPosition: 0.70, muscleKg: 28.6, musclePosition: 0.62),
        BodySegment(id: "L leg", fatKg: 2.52, fatPosition: 0.48, muscleKg: 10.35, musclePosition: 0.64),
        BodySegment(id: "R leg", fatKg: 2.5, fatPosition: 0.47, muscleKg: 10.45, musclePosition: 0.66),
    ]
        return data
    }()
}

/// Made-up Apple Health readings ending today, to exercise `ReportBuilder` in the
/// simulator without a Health database. Launch with `-demoHealth YES`.
extension HealthSnapshot {
    static func sample(now: Date = .now, calendar: Calendar = .current) -> HealthSnapshot {
        var snapshot = HealthSnapshot()
        let today = calendar.startOfDay(for: now)
        // The same wobble every run, so the screens do not change between launches.
        func wobble(_ seed: Int) -> Double {
            let x = sin(Double(seed) * 12.9898) * 43758.5453
            return (x - x.rounded(.down)) * 2 - 1
        }
        for back in 0...240 {
            guard let date = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
            // A slow start, then a steady cut over the last three months.
            let weight = 79.7 + (back > 90 ? 4.0 + Double(back - 90) * 0.004 : Double(back) * 0.045) + wobble(back) * 0.3
            if back % 7 != 5, back != 0 {
                snapshot.weight[date] = weight
                snapshot.lean[date] = 63.7 + wobble(back + 500) * 0.25
            }
            guard back <= 90 else { continue }
            let weekend = [6, 7].contains(calendar.component(.weekday, from: date))
            if back % 11 != 4 {
                snapshot.energyIn[date] = (weekend ? 2150 : 1760) + wobble(back + 100) * 230
                snapshot.protein[date] = 135 + wobble(back + 200) * 18
                snapshot.carbs[date] = 180 + wobble(back + 300) * 35
                snapshot.fat[date] = 57 + wobble(back + 400) * 10
            }
            snapshot.steps[date] = 7400 + wobble(back + 600) * 2100
            snapshot.exerciseMinutes[date] = max(0, 30 + wobble(back + 700) * 28)
            snapshot.basalEnergy[date] = 1745
            snapshot.activeEnergy[date] = 560 + wobble(back + 800) * 140
            if [2, 4, 6].contains(calendar.component(.weekday, from: date)), back % 13 != 0 {
                snapshot.strengthWorkouts.append(date.addingTimeInterval(18 * 3600))
            }
        }
        snapshot.heightCm = 178
        snapshot.sex = "Male"
        return snapshot
    }
}
#endif

#if DEBUG
extension HevyWorkout {
    /// Three made-up sessions a week for four months, slowly getting stronger. For `-demoHevy YES`.
    nonisolated static func sample(now: Date = .now) -> [HevyWorkout] {
        func sets(_ kg: Double, reps: Double, count: Int) -> [HevySet] {
            [HevySet(type: "warmup", weightKg: (kg * 0.5 / 2.5).rounded() * 2.5, reps: 8)]
                + Array(repeating: HevySet(type: "normal", weightKg: (kg / 2.5).rounded() * 2.5, reps: reps), count: count)
        }
        return (0..<48).map { index in
            let daysAgo = Double(47 - index) * 7 / 3
            let gain = Double(index) / 47
            var exercises: [HevyExercise]
            switch index % 3 {
            case 0:
                exercises = [
                    HevyExercise(title: "Bench Press (Barbell)", sets: sets(70 + 7.5 * gain, reps: 5, count: 3)),
                    HevyExercise(title: "Overhead Press (Barbell)", sets: sets(42.5 + 2.5 * gain, reps: 6, count: 3)),
                ]
            case 1:
                exercises = [
                    HevyExercise(title: "Squat (Barbell)", sets: sets(95 + 12.5 * gain, reps: 5, count: 3)),
                    HevyExercise(title: "Bent Over Row (Barbell)", sets: sets(65 + 5 * gain, reps: 8, count: 3)),
                ]
            default:
                exercises = [
                    HevyExercise(title: "Deadlift (Barbell)", sets: sets(120 + 15 * gain, reps: 5, count: 1)),
                    HevyExercise(title: "Pull Up", sets: [HevySet(type: "normal", weightKg: nil, reps: 8)]),
                    HevyExercise(title: "Lat Pulldown (Cable)", sets: sets(55 + 5 * gain, reps: 10, count: 3)),
                ]
            }
            return HevyWorkout(id: "sample-\(index)", startTime: now.addingTimeInterval(-daysAgo * 86_400 - 3_600), exercises: exercises)
        }
    }
}
#endif
