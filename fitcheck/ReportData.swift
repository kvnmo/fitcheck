import Foundation

/// What the user told the app about themselves. Stored on the device only.
struct Goals: Codable, Equatable {
    /// kg. Falls back to the earliest weigh-in in Apple Health.
    var startWeight: Double?
    var goalWeight: Double?
    /// Percent.
    var goalBodyFat: Double?
    /// Falls back to the height in Apple Health.
    var heightCm: Double?
    /// kcal on Sunday to Thursday.
    var weekdayLimit = 2000
    /// kcal on Friday and Saturday.
    var weekendLimit = 2000
    /// Grams of protein a day.
    var proteinTarget: Int?

    private static let key = "goals"

    static func load(from defaults: UserDefaults = .standard) -> Goals {
        guard let data = defaults.data(forKey: key), let goals = try? JSONDecoder().decode(Goals.self, from: data) else {
            return Goals()
        }
        return goals
    }

    func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }
}

/// Everything the four tabs show, already worked out. Built from Apple Health by
/// `ReportBuilder`; anything a source did not supply is nil or empty and its
/// section says so instead of showing a number.
struct ReportData {
    // Profile and goals
    var startWeight: Double?
    var goalWeight: Double?
    var goalBodyFat: Double?
    var heightCm: Double?
    var weekdayLimit = 2000
    var weekendLimit = 2000
    var proteinTarget: Int?

    var todayLabel = ""
    var weekLabel = ""
    var weeksLabel = ""
    /// Day of the latest weigh-in.
    var scaleDateLabel: String?

    /// The latest weigh-in; nil until there is one.
    var body: BodyComposition?
    var goalBMI: Double? {
        guard let goalWeight, let heightCm else { return nil }
        return BodyComposition.index(goalWeight, heightCm)
    }

    /// This week's average weight minus last week's.
    var changeFromLastWeek: Double?
    var lastWeekWeight: Double?
    /// Expected weight at the end of this week.
    var predictedWeight: Double?
    var goalDateAtLimits: String?

    // MARK: Week

    /// Seven days, Sunday first.
    var week: [DayLog] = []

    var today: DayLog? { week.first(where: \.isToday) }
    var weekDelta: Int? {
        let deltas = week.compactMap(\.delta)
        return deltas.isEmpty ? nil : deltas.reduce(0, +)
    }
    var weekDeltaPerDay: Int? { Self.average(week.compactMap(\.delta)) }

    var todayMacros: [Macro] {
        guard let today, today.protein != nil || today.carbs != nil || today.fat != nil else { return [] }
        return [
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

    // MARK: Weight history (x: fraction of the period shown)

    var historyLabels: [String] = []
    var weightHistory: [SeriesPoint] = []
    var leanHistory: [SeriesPoint] = []

    /// Weekly averages for up to the last twelve weeks, oldest first.
    var weeklyAverages: [Double] = []
    var weeklyAverageLabels: [(index: Int, text: String)] = []

    // MARK: Forecast (x: days from the origin)

    var forecastOrigin = Date.now
    var forecastOriginLabel = ""
    var forecastStartWeight: Double?
    var weighIns: [SeriesPoint] = []
    /// Trend through the weigh-ins: weight at the first weigh-in's day and at day 0.
    var trend: (start: Double, end: Double)?
    var trendPerWeek: Double?
    var forecastPaths: [ForecastPath] = []

    // MARK: Week by week

    var recentWeeks: [PeriodSummary] = []
    var recentWeeksAverage = PeriodSummary(id: "Avg")

    // MARK: Training

    var sessionsThisMonth: (count: Int, month: String) = (0, "")
    var weeklySessions: [(label: String, count: Int, isCurrent: Bool)] = []
    var sessionsThisWeek: Int { weeklySessions.last?.count ?? 0 }
    var exerciseMinutesThisWeek: Int { week.compactMap(\.exerciseMinutes).reduce(0, +) }
    var bodyweightLb: Double? { body.map { $0.weight * 2.20462 } }

    /// Lifts need a training log; Apple Health records workouts but not sets.
    var lifts: [Lift] = []
    var liftChartLabels: (start: String, end: String) = ("", "")
    var accessoryLifts: [AccessoryLift] = []

    // MARK: Body

    /// The latest DEXA scan, if one has been added.
    var dexa: DexaScan?
    /// Extra readings some scales export that Apple Health has no place for.
    var bodyStats: [(value: String, label: String)] = []
    var segmentsDateLabel = ""
    var segments: [BodySegment] = []

    /// True when Apple Health returned nothing the report can use.
    var isEmpty: Bool {
        body == nil && week.allSatisfy { $0.eaten == nil && $0.steps == nil && $0.exerciseMinutes == nil }
            && weightHistory.isEmpty
    }
}
