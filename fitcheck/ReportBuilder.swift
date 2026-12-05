import Foundation

/// Turns a `HealthSnapshot` and the user's goals into the numbers the tabs show.
/// Pure: the same inputs always give the same report.
enum ReportBuilder {
    /// Energy in a kilogram of body weight, kcal.
    private static let kcalPerKg = 7700.0
    private static let weeksOfAverages = 12
    private static let weeksInTable = 5
    private static let weeksOfSessions = 6
    private static let trendDays = 42

    static func build(snapshot: HealthSnapshot, goals: Goals, now: Date = .now, calendar base: Calendar = .current) -> ReportData {
        var calendar = base
        calendar.firstWeekday = 1
        let locale = Locale(identifier: "en_US")
        func label(_ date: Date, _ style: Date.FormatStyle) -> String {
            var style = style.locale(locale)
            style.timeZone = calendar.timeZone
            style.calendar = calendar
            return date.formatted(style)
        }
        let monthDay = Date.FormatStyle().month(.abbreviated).day()
        func day(_ offset: Int, from date: Date) -> Date {
            calendar.date(byAdding: .day, value: offset, to: date) ?? date
        }
        func one(_ value: Double) -> Double { (value * 10).rounded() / 10 }

        let today = calendar.startOfDay(for: now)
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        func limit(on date: Date) -> Int {
            [6, 7].contains(calendar.component(.weekday, from: date)) ? goals.weekendLimit : goals.weekdayLimit
        }
        /// Lean mass on a day: measured, or worked out from weight and body fat.
        func lean(on date: Date) -> Double? {
            if let lean = snapshot.lean[date] { return lean }
            guard let weight = snapshot.weight[date], let bodyFat = snapshot.bodyFat[date] else { return nil }
            return weight * (1 - bodyFat / 100)
        }
        func bodyFat(on date: Date) -> Double? {
            if let bodyFat = snapshot.bodyFat[date] { return bodyFat }
            guard let weight = snapshot.weight[date], let lean = snapshot.lean[date], weight > 0 else { return nil }
            return (1 - lean / weight) * 100
        }
        func whole(_ values: [Date: Double], _ date: Date) -> Int? {
            guard date <= today, let value = values[date], value > 0 else { return nil }
            return Int(value.rounded())
        }
        func days(inWeekStarting start: Date) -> [Date] { (0..<7).map { day($0, from: start) } }
        func average(_ values: [Double]) -> Double? { ReportData.average(values) }

        var data = ReportData()
        data.goalWeight = goals.goalWeight
        data.goalBodyFat = goals.goalBodyFat
        data.heightCm = goals.heightCm ?? snapshot.heightCm
        data.weekdayLimit = goals.weekdayLimit
        data.weekendLimit = goals.weekendLimit
        data.proteinTarget = goals.proteinTarget

        data.todayLabel = label(today, .dateTime.weekday(.abbreviated).month(.abbreviated).day()).replacingOccurrences(of: ",", with: "")
        data.weekLabel = "\(label(weekStart, monthDay)) – \(label(day(6, from: weekStart), monthDay))"

        // MARK: Latest weigh-in

        let weighDays = snapshot.weight.keys.filter { $0 <= today }.sorted()
        if let latest = weighDays.last, let weight = snapshot.weight[latest] {
            // Composition from the same weigh-in, or the most recent one within two weeks.
            let recentLean = weighDays.reversed().lazy
                .filter { latest.timeIntervalSince($0) <= 14 * 86_400 }
                .compactMap { date in lean(on: date).map { $0 / (snapshot.weight[date] ?? weight) } }
                .first
            data.body = BodyComposition(weight: one(weight), lean: recentLean.map { one(weight * $0) }, heightCm: data.heightCm)
            data.scaleDateLabel = label(latest, monthDay)
        }
        data.startWeight = goals.startWeight ?? weighDays.first.flatMap { snapshot.weight[$0] }.map(one)

        // MARK: This week

        let letters = ["S", "M", "T", "W", "T", "F", "S"]
        data.week = days(inWeekStarting: weekStart).enumerated().map { index, date in
            DayLog(
                id: index,
                letter: letters[(calendar.component(.weekday, from: date) - 1) % 7],
                dayOfMonth: calendar.component(.day, from: date),
                eaten: whole(snapshot.energyIn, date),
                // A past day with nothing logged is drawn as a dotted bar at its limit.
                isEstimate: date < today && whole(snapshot.energyIn, date) == nil,
                limit: limit(on: date),
                weight: date <= today ? snapshot.weight[date].map(one) : nil,
                bodyFat: date <= today ? bodyFat(on: date).map(one) : nil,
                protein: whole(snapshot.protein, date),
                carbs: whole(snapshot.carbs, date),
                fat: whole(snapshot.fat, date),
                exerciseMinutes: whole(snapshot.exerciseMinutes, date),
                steps: whole(snapshot.steps, date),
                isToday: date == today
            )
        }

        // MARK: Weekly averages

        func averageWeight(weekStarting start: Date) -> Double? {
            average(days(inWeekStarting: start).compactMap { $0 <= today ? snapshot.weight[$0] : nil })
        }
        let averaged: [(start: Date, value: Double)] = (0..<weeksOfAverages).reversed().compactMap { back in
            let start = day(-7 * back, from: weekStart)
            return averageWeight(weekStarting: start).map { (start, one($0)) }
        }
        data.weeklyAverages = averaged.map(\.value)
        if !averaged.isEmpty {
            let last = averaged.count - 1
            var marks = Set([0, last])
            if averaged.count >= 8 { marks.formUnion([averaged.count / 3, averaged.count * 2 / 3]) }
            data.weeklyAverageLabels = marks.sorted().map { index in
                (index, index == last && averaged[index].start == weekStart ? "this week" : label(averaged[index].start, monthDay))
            }
        }
        let lastWeek = averageWeight(weekStarting: day(-7, from: weekStart))
        data.lastWeekWeight = lastWeek.map(one)
        if let lastWeek, let thisWeek = averageWeight(weekStarting: weekStart) {
            data.changeFromLastWeek = one(thisWeek) - one(lastWeek)
        }

        // MARK: Weight history

        if let first = weighDays.first, let last = weighDays.last, last > first {
            let span = last.timeIntervalSince(first)
            func x(_ date: Date) -> Double { date.timeIntervalSince(first) / span }
            // Over a long stretch daily weigh-ins are mostly noise, so show one point a week,
            // keeping the latest weigh-in as the end of the line.
            let weekly = span > 90 * 86_400
            func series(_ value: (Date) -> Double?) -> [SeriesPoint] {
                guard weekly else { return weighDays.compactMap { date in value(date).map { SeriesPoint(x(date), $0) } } }
                let byWeek = Dictionary(grouping: weighDays.dropLast().filter { value($0) != nil }) {
                    calendar.dateInterval(of: .weekOfYear, for: $0)?.start ?? $0
                }
                var points = byWeek.keys.sorted().compactMap { week -> SeriesPoint? in
                    guard let dates = byWeek[week], let mean = average(dates.compactMap(value)) else { return nil }
                    let middle = dates.map(\.timeIntervalSinceReferenceDate).reduce(0, +) / Double(dates.count)
                    return SeriesPoint(x(Date(timeIntervalSinceReferenceDate: middle)), mean)
                }
                if let latest = value(last) { points.append(SeriesPoint(1, latest)) }
                return points
            }
            data.weightHistory = series { snapshot.weight[$0] }
            data.leanHistory = series(lean(on:))
            let middle = first.addingTimeInterval(span / 2)
            let longSpan = span > 60 * 86_400
            data.historyLabels = [
                label(first, monthDay),
                label(middle, longSpan ? .dateTime.month(.abbreviated) : monthDay),
                label(last, monthDay),
            ]
        }

        // MARK: Trend and forecast

        data.forecastOrigin = today
        data.forecastOriginLabel = label(today, monthDay)
        let recent = weighDays.filter { today.timeIntervalSince($0) <= Double(trendDays) * 86_400 }
        data.weighIns = recent.compactMap { date in
            snapshot.weight[date].map { SeriesPoint((date.timeIntervalSince(today) / 86_400).rounded(), $0) }
        }
        var slopePerDay: Double?
        if let fit = line(through: data.weighIns), let firstDay = data.weighIns.first?.x, firstDay <= -7, data.weighIns.count >= 4 {
            data.trend = (start: fit.intercept + fit.slope * firstDay, end: fit.intercept)
            data.trendPerWeek = fit.slope * 7
            slopePerDay = fit.slope
        }
        data.forecastStartWeight = (data.trend?.end ?? data.body?.weight).map(one)

        let averageLimit = Double(goals.weekdayLimit * 5 + goals.weekendLimit * 2) / 7
        let burned = dailyBurn(snapshot: snapshot, today: today, slopePerDay: slopePerDay, day: day)
        if let burned, burned > averageLimit {
            let atLimits = -(burned - averageLimit) * 7 / kcalPerKg
            data.forecastPaths = [
                ForecastPath(id: "limits every day", ratePerWeek: atLimits),
                ForecastPath(id: "75 % of deficit goal", ratePerWeek: atLimits * 0.75),
                ForecastPath(id: "50 % of deficit goal", ratePerWeek: atLimits * 0.5),
            ]
            if let start = data.forecastStartWeight, let goal = goals.goalWeight, start > goal {
                let daysToGoal = Int(((start - goal) / -atLimits * 7).rounded())
                data.goalDateAtLimits = label(day(daysToGoal, from: today), monthDay)
            }
        }

        // Where this week ends: last week's average plus what was eaten against what was burned,
        // with days not logged yet taken at their limit. Without a burn figure, follow the trend.
        if let lastWeek {
            if let burned {
                let balance = data.week.reduce(0.0) { $0 + Double($1.eaten ?? $1.limit) - burned }
                data.predictedWeight = one(lastWeek + balance / kcalPerKg)
            } else if let slopePerDay, let trendEnd = data.trend?.end {
                let daysLeft = day(6, from: weekStart).timeIntervalSince(today) / 86_400
                data.predictedWeight = one(trendEnd + slopePerDay * daysLeft)
            }
        }

        // MARK: Week by week

        let tableWeeks = (0..<weeksInTable).reversed().map { day(-7 * $0, from: weekStart) }
        data.recentWeeks = tableWeeks.enumerated().map { index, start in
            let all = days(inWeekStarting: start)
            let past = all.filter { $0 <= today }
            let logged = past.filter { (snapshot.energyIn[$0] ?? 0) > 0 }
            func mean(_ values: [Date: Double], over dates: [Date]) -> Int? {
                average(dates.compactMap { values[$0] }.filter { $0 > 0 }).map { Int($0.rounded()) }
            }
            let exercise = past.compactMap { snapshot.exerciseMinutes[$0] }
            return PeriodSummary(
                id: index == 0 ? label(start, monthDay) : String(calendar.component(.day, from: start)),
                weight: average(past.compactMap { snapshot.weight[$0] }).map(one),
                lean: average(past.compactMap { lean(on: $0) }).map(one),
                bodyFat: average(past.compactMap { bodyFat(on: $0) }).map(one),
                intake: mean(snapshot.energyIn, over: logged),
                limit: Int((Double(all.map { limit(on: $0) }.reduce(0, +)) / 7).rounded()),
                delta: logged.isEmpty ? nil : logged.reduce(0) { $0 + Int((snapshot.energyIn[$1] ?? 0).rounded()) - limit(on: $1) },
                protein: mean(snapshot.protein, over: logged),
                carbs: mean(snapshot.carbs, over: logged),
                fat: mean(snapshot.fat, over: logged),
                exerciseMinutes: exercise.isEmpty ? nil : Int(exercise.reduce(0, +).rounded()),
                steps: mean(snapshot.steps, over: past)
            )
        }
        let weeks = data.recentWeeks
        func overall(_ value: KeyPath<PeriodSummary, Int?>) -> Int? { ReportData.average(weeks.compactMap { $0[keyPath: value] }) }
        data.recentWeeksAverage = PeriodSummary(
            id: "Avg",
            weight: average(weeks.compactMap(\.weight)).map(one),
            bodyFat: average(weeks.compactMap(\.bodyFat)).map(one),
            intake: overall(\.intake), limit: overall(\.limit), delta: overall(\.delta),
            protein: overall(\.protein), carbs: overall(\.carbs), fat: overall(\.fat),
            exerciseMinutes: overall(\.exerciseMinutes), steps: overall(\.steps)
        )
        if let first = tableWeeks.first {
            data.weeksLabel = "\(label(first, monthDay)) – \(label(day(6, from: weekStart), monthDay))"
        }

        // MARK: Training

        var previousMonth: Int?
        data.weeklySessions = (0..<weeksOfSessions).reversed().map { back in
            let start = day(-7 * back, from: weekStart)
            let end = day(7, from: start)
            let month = calendar.component(.month, from: start)
            let dayNumber = String(calendar.component(.day, from: start))
            let text = month == previousMonth ? dayNumber : String(label(start, .dateTime.month(.narrow)).prefix(1)) + dayNumber
            previousMonth = month
            return (text, snapshot.strengthWorkouts.filter { $0 >= start && $0 < end }.count, back == 0)
        }
        if let thisMonth = calendar.dateInterval(of: .month, for: today),
           let lastMonth = calendar.dateInterval(of: .month, for: day(-1, from: thisMonth.start)) {
            data.sessionsThisMonth = (
                snapshot.strengthWorkouts.filter { lastMonth.contains($0) }.count,
                label(lastMonth.start, .dateTime.month(.abbreviated))
            )
        }
        return data
    }

    /// Average kcal burned per day over the last four weeks. Uses the active and resting
    /// energy in Apple Health when it is there; otherwise works backwards from what was
    /// eaten and how weight moved.
    private static func dailyBurn(snapshot: HealthSnapshot, today: Date, slopePerDay: Double?, day: (Int, Date) -> Date) -> Double? {
        let window = (1...28).map { day(-$0, today) }
        let measured = window.compactMap { date -> Double? in
            guard let basal = snapshot.basalEnergy[date], basal > 0 else { return nil }
            return basal + (snapshot.activeEnergy[date] ?? 0)
        }
        if measured.count >= 7 { return ReportData.average(measured) }

        let eaten = window.compactMap { snapshot.energyIn[$0] }.filter { $0 > 0 }
        if eaten.count >= 14, let slopePerDay, let intake = ReportData.average(eaten) {
            return intake - slopePerDay * kcalPerKg
        }
        return nil
    }

    /// Least-squares line through the points; `intercept` is the value at x = 0.
    private static func line(through points: [SeriesPoint]) -> (slope: Double, intercept: Double)? {
        guard points.count >= 2 else { return nil }
        let n = Double(points.count)
        let meanX = points.map(\.x).reduce(0, +) / n
        let meanY = points.map(\.y).reduce(0, +) / n
        let spread = points.reduce(0) { $0 + ($1.x - meanX) * ($1.x - meanX) }
        guard spread > 0 else { return nil }
        let slope = points.reduce(0) { $0 + ($1.x - meanX) * ($1.y - meanY) } / spread
        return (slope, meanY - slope * meanX)
    }
}
