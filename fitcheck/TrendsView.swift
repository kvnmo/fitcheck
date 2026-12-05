import SwiftUI

struct TrendsView: View {
    enum Period: String, CaseIterable, Identifiable {
        /// One week, day by day.
        case daily = "Daily"
        /// The last several weeks, week by week.
        case weekly = "Weekly"

        var id: String { rawValue }
    }

    enum DeltaMode {
        case vsGoal, total
    }

    @State private var period: Period
    @State private var deltaMode: DeltaMode = .vsGoal

    init(period: Period = .daily) {
        _period = State(initialValue: period)
    }

    private var periodLabel: String {
        switch period {
        case .daily: SampleData.weekLabel
        case .weekly: SampleData.weeksLabel
        }
    }

    var body: some View {
        ReportScreen {
            ScreenHeader(title: "Trends") {
                Menu {
                    Picker("View", selection: $period) {
                        ForEach(Period.allCases) { Text($0.rawValue).tag($0) }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(period.rawValue).fontWeight(.semibold)
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold))
                    }
                }
                .accessibilityLabel("View: \(period.rawValue). Change view")
            } trailing: {
                HStack(spacing: 0) {
                    // Only one sample period exists until the data sources are wired up.
                    stepButton("chevron.left", label: period == .daily ? "Previous week" : "Earlier weeks")
                    Text(periodLabel)
                    stepButton("chevron.right", label: period == .daily ? "Next week" : "Later weeks")
                }
            }
        } content: {
            switch period {
            case .daily: daily
            case .weekly: weekly
            }
        }
    }

    private func stepButton(_ symbol: String, label: String) -> some View {
        Button {} label: {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 28, height: Theme.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: Daily

    @ViewBuilder private var daily: some View {
        let days = SampleData.week

        ReportSection {
            SectionTitle("Weight")
            WeightAreaChart(
                weight: SampleData.weightHistory, lean: SampleData.leanHistory, goal: SampleData.goalWeight,
                summary: "Weight from \(SampleData.historyLabels.first ?? "") to \(SampleData.historyLabels.last ?? "") as a line, with the area under it split into fat on top and muscle plus bone below, and a goal line at \(Format.one(SampleData.goalWeight)) kilograms"
            )
            HStack {
                ForEach(Array(SampleData.historyLabels.enumerated()), id: \.offset) { index, label in
                    if index > 0 { Spacer() }
                    Text(label)
                }
            }
            .font(.caption11)
            .foregroundStyle(Theme.secondary)
            .frame(height: 16)
        }

        ReportSection(spacing: 12) {
            SectionTitle("Calories · week")
            VStack(spacing: 0) {
                CalorieWeekChart(days: days)
                WeekAlignedRow(label: "in", cells: days.map { day in
                    guard let eaten = day.eaten else { return .empty }
                    return day.isEstimate
                        ? TableCell(text: "~" + Format.int(eaten), color: Theme.secondary)
                        : TableCell(text: Format.int(eaten), bold: day.isToday)
                })
                .frame(height: 16)
                WeekAlignedRow(label: "Δ", cells: days.map { TableCell.delta($0.delta) })
                    .frame(height: 16)
                calorieLegend {
                    LegendItem(swatch: .fill(Theme.ink), text: "eaten")
                    LegendItem(swatch: .line(1, Theme.ink), text: "limit")
                    LegendItem(swatch: .dotted, text: "no log")
                }
            }
            StatRow(stats: [
                Stat(value: Format.delta(SampleData.weekDelta, spaced: true), label: "under limit so far",
                     valueColor: Format.deltaColor(SampleData.weekDelta)),
                Stat(value: Format.delta(SampleData.weekDeltaPerDay, spaced: true), label: "avg per day",
                     valueColor: Format.deltaColor(SampleData.weekDeltaPerDay)),
                Stat(value: "\(Format.one(SampleData.predictedWeight)) kg", label: "predicted Sat"),
            ])
        }

        ReportSection(spacing: 4) {
            SectionTitle("By day")
            DataTable(
                header: days.map { "\($0.letter)\n\($0.dayOfMonth)" } + ["Wk"],
                headerHeight: 36,
                rows: weekRows(days),
                labelWidth: 50,
                summaryWidth: 41,
                highlightedColumn: days.firstIndex(where: \.isToday)
            )
        }

        forecast
    }

    /// Chart legend on the left, the delta switch on the right.
    private func calorieLegend(@ViewBuilder items: () -> some View) -> some View {
        HStack(spacing: 10) {
            items()
            Spacer(minLength: 0)
            SegmentedToggle(options: [(DeltaMode.vsGoal, "vs goal"), (DeltaMode.total, "total")],
                            selection: $deltaMode, segmentWidth: 52, onCard: true)
                .foregroundStyle(Theme.ink)
        }
        .font(.caption11)
        .foregroundStyle(Theme.secondary)
        .frame(height: Theme.tapTarget)
        .padding(.top, 4)
    }

    private var forecast: some View {
        ReportSection {
            SectionTitle("Forecast")
            ForecastChart(
                weighIns: SampleData.weighIns, trend: SampleData.trend, startWeight: SampleData.forecastStartWeight,
                goal: SampleData.goalWeight, paths: SampleData.forecastPaths,
                origin: SampleData.forecastOrigin, originLabel: SampleData.forecastOriginLabel
            )
            ForecastLegend(
                startWeight: SampleData.forecastStartWeight, goal: SampleData.goalWeight,
                paths: SampleData.forecastPaths, origin: SampleData.forecastOrigin,
                trendPerWeek: SampleData.trendPerWeek
            )
        }
    }

    private func weekRows(_ days: [DayLog]) -> [TableRow] {
        func ints(_ values: [Int?], summary: Int?, boldMax: Bool = false) -> [TableCell] {
            let peak = boldMax ? values.compactMap { $0 }.max() : nil
            return values.map { value in TableCell.value(value.map(Format.int), bold: value != nil && value == peak) }
                + [.value(summary.map(Format.int), bold: true)]
        }
        func decimals(_ values: [Double?]) -> [TableCell] {
            values.map { .value($0.map(Format.one)) }
                + [.value(SampleData.average(values.compactMap { $0 }).map(Format.one), bold: true)]
        }
        let intake: [TableCell] = days.map { day in
            guard let eaten = day.eaten else { return .empty }
            return day.isEstimate
                ? TableCell(text: "~" + Format.int(eaten), color: Theme.secondary)
                : TableCell(text: Format.int(eaten), bold: true)
        }
        let exercise = days.map(\.exerciseMinutes)

        return [
            TableRow(id: "Weight", cells: decimals(days.map(\.weight)), startsGroup: true),
            TableRow(id: "Body fat", cells: decimals(days.map(\.bodyFat))),
            TableRow(id: "In", cells: intake + [.value(SampleData.average(days.compactMap(\.eaten)).map(Format.int), bold: true)],
                     startsGroup: true),
            TableRow(id: "Limit", cells: ints(days.map(\.limit), summary: SampleData.today.limit)),
            TableRow(id: "Δ", cells: days.map { .delta($0.delta) } + [.delta(SampleData.weekDelta)]),
            TableRow(id: "Protein g", cells: ints(days.map(\.protein), summary: SampleData.average(days.compactMap(\.protein))),
                     startsGroup: true),
            TableRow(id: "Carbs g", cells: ints(days.map(\.carbs), summary: SampleData.average(days.compactMap(\.carbs)))),
            TableRow(id: "Fat g", cells: ints(days.map(\.fat), summary: SampleData.average(days.compactMap(\.fat)))),
            TableRow(id: "Exercise", cells: ints(exercise, summary: exercise.compactMap { $0 }.reduce(0, +), boldMax: true),
                     startsGroup: true),
            TableRow(id: "Steps", cells: ints(days.map(\.steps), summary: SampleData.average(days.compactMap(\.steps)), boldMax: true)),
        ]
    }

    // MARK: Weekly

    /// The Daily view's sections with weeks in place of days.
    @ViewBuilder private var weekly: some View {
        let weeks = SampleData.recentWeeks
        let total = SampleData.recentWeeksAverage
        let labels = weeks.map(\.id)
        let logged = weeks.compactMap(\.delta)
        let sum = logged.reduce(0, +)
        let perWeek = SampleData.average(logged) ?? 0

        ReportSection {
            SectionTitle("Weight · weekly average")
            WeightAreaChart(
                weight: columnSeries(weeks, \.weight), lean: columnSeries(weeks, \.lean), goal: SampleData.goalWeight,
                leading: 28, columns: true, labels: .all,
                summary: "Weekly average weight for the \(weeks.count) weeks from \(labels.first ?? ""), with the area under it split into fat and muscle plus bone, and a goal line at \(Format.one(SampleData.goalWeight)) kilograms"
            )
            PeriodAxis(labels: labels, leading: 28).frame(height: 16)
        }

        ReportSection(spacing: 12) {
            SectionTitle("Calories · by week")
            VStack(spacing: 0) {
                PeriodCalorieChart(periods: weeks, labels: labels, limit: total.limit ?? 0, barWidth: 30)
                WeekAlignedRow(label: "in", cells: weeks.map { .value($0.intake.map(Format.int), bold: true) })
                    .frame(height: 16)
                WeekAlignedRow(label: "Δ", cells: weeks.map { TableCell.delta($0.delta) })
                    .frame(height: 16)
                calorieLegend {
                    LegendItem(swatch: .fill(Theme.ink), text: "eaten, avg per day")
                    LegendItem(swatch: .line(1, Theme.ink), text: "limit")
                }
            }
            StatRow(stats: [
                Stat(value: Format.delta(sum, spaced: true), label: "under limit, \(weeks.count) wk",
                     valueColor: Format.deltaColor(sum)),
                Stat(value: Format.delta(perWeek, spaced: true), label: "avg per week",
                     valueColor: Format.deltaColor(perWeek)),
                Stat(value: "\(Format.one(SampleData.predictedWeight)) kg", label: "predicted Sat"),
            ])
        }

        ReportSection(spacing: 4) {
            SectionTitle("By week")
            DataTable(header: labels + [total.id], headerHeight: 24, rows: periodRows(weeks, total: total),
                      labelWidth: 50, summaryWidth: 45)
        }

        forecast
    }

    /// Rows are measures, columns are periods.
    private func periodRows(_ periods: [PeriodSummary], total: PeriodSummary) -> [TableRow] {
        func row(_ id: String, _ text: (PeriodSummary) -> String?, startsGroup: Bool = false, bold: Bool = false) -> TableRow {
            TableRow(id: id, cells: periods.map { .value(text($0), bold: bold) } + [.value(text(total), bold: true)],
                     startsGroup: startsGroup)
        }
        return [
            row("Weight", { $0.weight.map(Format.one) }, startsGroup: true),
            row("Body fat", { $0.bodyFat.map(Format.one) }),
            row("In", { $0.intake.map(Format.int) }, startsGroup: true, bold: true),
            row("Limit", { $0.limit.map(Format.int) }),
            TableRow(id: "Δ", cells: periods.map { .delta($0.delta) } + [.delta(total.delta)]),
            row("Protein g", { $0.protein.map(Format.int) }, startsGroup: true),
            row("Carbs g", { $0.carbs.map(Format.int) }),
            row("Fat g", { $0.fat.map(Format.int) }),
            row("Exercise", { $0.exerciseMinutes.map(Format.int) }, startsGroup: true),
            row("Steps", { $0.steps.map(Format.int) }),
        ]
    }

    /// Places each period's value at the centre of its column.
    private func columnSeries(_ periods: [PeriodSummary], _ value: KeyPath<PeriodSummary, Double?>) -> [SeriesPoint] {
        periods.enumerated().compactMap { index, period in
            period[keyPath: value].map { SeriesPoint((Double(index) + 0.5) / Double(periods.count), $0) }
        }
    }
}

#Preview {
    TrendsView()
}
