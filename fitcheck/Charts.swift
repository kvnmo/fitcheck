import SwiftUI

// MARK: - Canvas helpers

private extension GraphicsContext {
    /// Draws 11 pt text with its baseline at `point.y`.
    func label(_ string: String, at point: CGPoint, anchor: UnitPoint = .bottom,
               color: Color = Theme.ink, bold: Bool = false) {
        let text = Text(string)
            .font(.system(size: 11, weight: bold ? .semibold : .regular))
            .monospacedDigit()
            .foregroundStyle(color)
        draw(text, at: CGPoint(x: point.x, y: point.y + 3), anchor: anchor)
    }

    func dot(at point: CGPoint, radius: CGFloat, color: Color = Theme.ink) {
        fill(Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)),
             with: .color(color))
    }

    func line(from start: CGPoint, to end: CGPoint, color: Color = Theme.ink, width: CGFloat = 1, dash: [CGFloat] = []) {
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, dash: dash))
    }
}

private func polyline(_ points: [CGPoint]) -> Path {
    var path = Path()
    path.addLines(points)
    return path
}

// MARK: - Weight over time, split into fat and lean

/// Weight as a line with the area beneath split into fat (above the lean line) and
/// muscle + bone (below it), over a torn-off baseline, with the goal as a dashed line.
struct WeightAreaChart: View {
    enum Labels {
        /// First, last, highest and lowest points.
        case extremes(lowestBelow: Bool)
        case all
    }

    /// x is 0...1 across the plot.
    let weight: [SeriesPoint]
    let lean: [SeriesPoint]
    var goal: Double?
    /// Space left of the plot, matching a table's label column.
    var leading: CGFloat = 0
    var trailing: CGFloat = 0
    /// Points sit at column centres and the areas run flat out to the plot edges.
    var columns = false
    var labels: Labels = .extremes(lowestBelow: true)
    let summary: String

    private let height: CGFloat = 180
    private let floorY: CGFloat = 170
    /// The heaviest value sits here, leaving room for its label.
    private let topY: CGFloat = 24
    /// The lightest value sits here: the lean line, or the weight line when lean is unknown.
    private let bottomY: CGFloat = 143

    var body: some View {
        Canvas { context, size in
            // Fit the scale to what is drawn. With a lean line the chart runs from the heaviest
            // weight down to the lightest lean mass; without one, down to the lightest weight.
            let tops = weight.map(\.y) + (goal.map { [$0] } ?? [])
            let lows = lean.isEmpty ? tops : lean.map(\.y)
            let high = tops.max() ?? 0
            let lightest = min(lows.min() ?? high, high - 1)
            let pointsPerKg = (bottomY - topY) / (high - lightest)
            func y(_ kg: Double) -> CGFloat { topY + (high - kg) * pointsPerKg }
            let goalY = goal.map(y)

            let plot = CGRect(x: leading, y: 0, width: size.width - leading - trailing, height: height)
            let inset: CGFloat = columns ? 0 : 5
            func point(_ p: SeriesPoint) -> CGPoint {
                CGPoint(x: plot.minX + inset + p.x * (plot.width - inset * 2), y: y(p.y))
            }
            let weightLine = weight.map(point)
            let leanLine = lean.map(point)
            guard let lastWeight = weightLine.last else { return }

            func runOut(_ line: [CGPoint]) -> [CGPoint] {
                guard columns, let first = line.first, let last = line.last else { return line }
                return [CGPoint(x: plot.minX, y: first.y)] + line + [CGPoint(x: plot.maxX, y: last.y)]
            }
            let weightEdge = runOut(weightLine)
            // Without lean mass the whole area under the weight line is one tone.
            let leanEdge = runOut(leanLine.isEmpty ? weightLine : leanLine)
            let leftX = leanEdge[0].x

            // Muscle + bone, down to a torn edge: the axis does not start at zero.
            var torn: [CGPoint] = []
            var x = leanEdge[leanEdge.count - 1].x
            var low = false
            while x > leftX {
                torn.append(CGPoint(x: x, y: low ? floorY + 4 : floorY))
                low.toggle()
                x -= 10
            }
            torn.append(CGPoint(x: leftX, y: low ? floorY + 4 : floorY))
            var leanArea = polyline(leanEdge + torn)
            leanArea.closeSubpath()
            context.fill(leanArea, with: .color(leanLine.isEmpty ? Theme.fillLight : Theme.fillMid))

            var fatArea = polyline(weightEdge + leanEdge.reversed())
            fatArea.closeSubpath()
            context.fill(fatArea, with: .color(Theme.fillLight))

            // Goal
            if let goal, let goalY {
                let goalStart = columns ? plot.minX : plot.minX + inset
                context.line(from: CGPoint(x: goalStart, y: goalY), to: CGPoint(x: plot.maxX - inset, y: goalY), dash: [2, 4])
                if leading >= 48 {
                    context.label("goal \(Format.one(goal))", at: CGPoint(x: 2, y: goalY + 4), anchor: .bottomLeading, color: Theme.secondary)
                } else {
                    context.label("goal \(Format.one(goal))", at: CGPoint(x: plot.minX + 4 + (columns ? 0 : 4), y: goalY + 14),
                                  anchor: .bottomLeading, color: Theme.secondary)
                }
            }

            if !leanLine.isEmpty { context.stroke(polyline(leanLine), with: .color(Theme.ink), lineWidth: 1) }
            context.stroke(polyline(weightLine), with: .color(Theme.ink), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            if columns {
                for p in weightLine { context.dot(at: p, radius: 2.5) }
            } else {
                context.dot(at: lastWeight, radius: 3)
            }

            // Value labels
            let lowest = weight.indices.min { weight[$0].y < weight[$1].y }
            let highest = weight.indices.max { weight[$0].y < weight[$1].y }
            let labelled: [Int]
            var lowestBelow = false
            switch labels {
            case .all:
                labelled = Array(weight.indices)
            case .extremes(let below):
                lowestBelow = below
                // The ends are always labelled; a peak or trough is only when it is clear of them.
                let ends = [0, weight.count - 1]
                let clear = [lowest, highest].compactMap { $0 }.filter { index in
                    ends.contains(index) || ends.allSatisfy { abs(weightLine[$0].x - weightLine[index].x) > 44 }
                }
                labelled = Array(Set(ends + clear)).sorted()
            }
            for index in labelled {
                let p = weightLine[index]
                let text = Format.one(weight[index].y)
                if lowestBelow && index == lowest {
                    // At the right edge a centred label would run off the plot.
                    if index == weight.count - 1 {
                        context.label(text, at: CGPoint(x: p.x + 3, y: p.y + 1), anchor: .topTrailing)
                    } else {
                        context.label(text, at: CGPoint(x: p.x, y: p.y + 13))
                    }
                } else if !columns && index == 0 {
                    context.label(text, at: CGPoint(x: p.x - 1, y: p.y - 8), anchor: .bottomLeading)
                } else if !columns && index == weight.count - 1 {
                    context.label(text, at: CGPoint(x: p.x - 1, y: p.y - 11), anchor: .bottomTrailing)
                } else {
                    context.label(text, at: CGPoint(x: p.x, y: p.y - 8))
                }
            }

            // Name the two areas where there is room between the lines.
            if let leanTop = leanLine.map(\.y).min() {
                let fatFloor = max(weightLine.map(\.y).max() ?? topY, goalY ?? topY)
                if leanTop - fatFloor >= 28 {
                    context.label("fat", at: CGPoint(x: plot.midX, y: (leanTop + fatFloor) / 2 + 4))
                }
                context.label("muscle + bone", at: CGPoint(x: plot.midX, y: 159))
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel(summary)
    }
}

// MARK: - Sparkline

/// Twelve weekly averages with the first, lowest and latest values called out.
struct WeeklySparkline: View {
    let values: [Double]
    let axisLabels: [(index: Int, text: String)]

    private func x(_ index: Int, width: CGFloat) -> CGFloat {
        4 + CGFloat(index) * (width - 8) / CGFloat(max(1, values.count - 1))
    }

    var body: some View {
        VStack(spacing: 2) {
            Canvas { context, size in
                guard let high = values.max(), let low = values.min(), values.count > 1 else { return }
                let points = values.enumerated().map { index, value in
                    CGPoint(x: x(index, width: size.width), y: 2.2 + (high > low ? (high - value) / (high - low) : 0.5) * 38)
                }
                context.stroke(polyline(points), with: .color(Theme.ink), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                if let last = points.last, let lastValue = values.last {
                    context.dot(at: last, radius: 3)
                    context.label(Format.one(lastValue), at: CGPoint(x: last.x, y: last.y - 7.5), anchor: .bottomTrailing)
                }
                context.label(Format.one(values[0]), at: CGPoint(x: points[0].x, y: points[0].y + 14),
                              anchor: .bottomLeading, color: Theme.secondary)
                if let lowIndex = values.firstIndex(of: low), lowIndex != 0, lowIndex != values.count - 1 {
                    context.label(Format.one(low), at: CGPoint(x: points[lowIndex].x, y: points[lowIndex].y + 14), color: Theme.secondary)
                }
            }
            .frame(height: 60)
            .accessibilityElement()
            .accessibilityLabel("Weekly average weight, last \(values.count) weeks")

            GeometryReader { geo in
                ForEach(axisLabels, id: \.index) { label in
                    let text = Text(label.text).fixedSize()
                    if label.index == 0 {
                        text.frame(maxWidth: .infinity, alignment: .leading)
                    } else if label.index == values.count - 1 {
                        text.frame(maxWidth: .infinity, alignment: .trailing)
                    } else {
                        text.position(x: x(label.index, width: geo.size.width), y: 7)
                    }
                }
            }
            .font(.caption11)
            .foregroundStyle(Theme.secondary)
            .frame(height: 14)
        }
    }
}

// MARK: - Calories by day

/// One bar per day against a stepped limit line. Logged days are solid, days without a
/// log are a dotted estimate, days still to come are an empty bar up to their limit.
struct CalorieWeekChart: View {
    let days: [DayLog]
    var height: CGFloat = 140
    /// kcal at the top of the chart; raised when a day or limit would not fit under it.
    var ceiling: Double = 3500
    var barWidth: CGFloat = 28
    var gutter: CGFloat = 28
    var showsLimitValues = true

    var body: some View {
        VStack(spacing: 0) {
            Canvas { context, size in
                let tallest = Double(days.map { max($0.eaten ?? 0, $0.limit) }.max() ?? 0)
                let ceiling = max(ceiling, tallest * 1.1)
                let column = (size.width - gutter) / CGFloat(max(1, days.count))
                func top(_ kcal: Int) -> CGFloat { size.height - CGFloat(Double(kcal) / ceiling) * size.height }

                for (index, day) in days.enumerated() {
                    let midX = gutter + column * (CGFloat(index) + 0.5)
                    let value = day.eaten ?? day.limit
                    let rect = CGRect(x: midX - barWidth / 2, y: top(value), width: barWidth, height: size.height - top(value))
                    if day.eaten != nil && !day.isEstimate {
                        context.fill(Path(rect), with: .color(Theme.ink))
                    } else {
                        let outline = polyline([
                            CGPoint(x: rect.minX + 0.5, y: rect.maxY), CGPoint(x: rect.minX + 0.5, y: rect.minY + 0.5),
                            CGPoint(x: rect.maxX - 0.5, y: rect.minY + 0.5), CGPoint(x: rect.maxX - 0.5, y: rect.maxY),
                        ])
                        if day.isEstimate {
                            context.stroke(outline, with: .color(Theme.muted), style: StrokeStyle(lineWidth: 1, dash: [1, 2]))
                        } else {
                            context.stroke(outline, with: .color(Theme.ink), lineWidth: 1)
                        }
                    }
                }

                // Limit: one segment per run of days sharing a limit.
                var start = 0
                while start < days.count {
                    var end = start
                    while end + 1 < days.count && days[end + 1].limit == days[start].limit { end += 1 }
                    let y = top(days[start].limit)
                    let x0 = start == 0 ? gutter : gutter + column * CGFloat(start)
                    let x1 = gutter + column * CGFloat(end + 1)
                    context.line(from: CGPoint(x: x0, y: y), to: CGPoint(x: x1, y: y))
                    if showsLimitValues {
                        let inset: CGFloat = end == days.count - 1 ? 0 : 4
                        context.label(Format.int(days[start].limit), at: CGPoint(x: x1 - inset, y: y - 5), anchor: .bottomTrailing)
                    }
                    start = end + 1
                }
            }
            .frame(height: height)
            .accessibilityElement()
            .accessibilityLabel(summary)

            WeekAlignedRow(gutter: gutter, cells: days.map {
                TableCell(text: $0.letter, color: $0.isToday ? Theme.ink : Theme.secondary, bold: $0.isToday)
            })
            .frame(height: 20)
            .rule(.top)
        }
        .font(.caption11)
    }

    private var summary: String {
        let parts = days.compactMap { day -> String? in
            guard let eaten = day.eaten else { return nil }
            return "\(day.letter) \(day.dayOfMonth): \(day.isEstimate ? "about " : "")\(eaten) of \(day.limit)"
        }
        return "Calories eaten against the daily limit. " + parts.joined(separator: ", ")
    }
}

/// A row of seven cells aligned to the day columns of `CalorieWeekChart`.
struct WeekAlignedRow: View {
    var gutter: CGFloat = 28
    var label: String?
    let cells: [TableCell]

    var body: some View {
        HStack(spacing: 0) {
            if gutter > 0 {
                Text(label ?? "")
                    .foregroundStyle(Theme.secondary)
                    .frame(width: gutter, alignment: .leading)
            }
            ForEach(cells.indices, id: \.self) { index in
                Text(cells[index].text)
                    .foregroundStyle(cells[index].color)
                    .fontWeight(cells[index].bold ? .semibold : .regular)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
        }
        .font(.caption11)
    }
}

// MARK: - Calories by week or month

/// Average intake per period as bars under a single limit line.
struct PeriodCalorieChart: View {
    let periods: [PeriodSummary]
    let labels: [String]
    let limit: Int
    var leading: CGFloat = 28
    var trailing: CGFloat = 0
    var barWidth: CGFloat = 18

    private let height: CGFloat = 110

    var body: some View {
        VStack(spacing: 0) {
            Canvas { context, size in
                let tallest = Double(max(limit, periods.compactMap(\.intake).max() ?? 0))
                let ceiling = max(2770, tallest * 1.3)
                let plotWidth = size.width - leading - trailing
                let column = plotWidth / CGFloat(max(1, periods.count))
                func top(_ kcal: Int) -> CGFloat { size.height - CGFloat(Double(kcal) / ceiling) * size.height }

                for (index, period) in periods.enumerated() {
                    guard let intake = period.intake else { continue }
                    let midX = leading + column * (CGFloat(index) + 0.5)
                    context.fill(Path(CGRect(x: midX - barWidth / 2, y: top(intake), width: barWidth, height: size.height - top(intake))),
                                 with: .color(Theme.ink))
                }
                let y = top(limit)
                context.line(from: CGPoint(x: leading, y: y), to: CGPoint(x: leading + plotWidth, y: y))
                if leading >= 48 {
                    context.label(Format.int(limit), at: CGPoint(x: leading - 6, y: y + 4), anchor: .bottomTrailing)
                } else {
                    context.label("limit \(Format.int(limit))", at: CGPoint(x: leading, y: y - 5), anchor: .bottomLeading)
                }
            }
            .frame(height: height)
            .accessibilityElement()
            .accessibilityLabel("Average calories per day against a limit of \(limit)")

            PeriodAxis(labels: labels, leading: leading, trailing: trailing)
                .frame(height: 20)
                .rule(.top)
        }
        .font(.caption11)
    }
}

/// Period names centred under their chart columns.
struct PeriodAxis: View {
    let labels: [String]
    var leading: CGFloat = 28
    var trailing: CGFloat = 0

    var body: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: leading, height: 1)
            ForEach(labels.indices, id: \.self) { index in
                Text(labels[index]).frame(maxWidth: .infinity)
            }
            Color.clear.frame(width: trailing, height: 1)
        }
        .font(.caption11)
        .foregroundStyle(Theme.secondary)
    }
}

// MARK: - Forecast

/// Recent weigh-ins and their trend, then a fan of paths down to the goal weight.
struct ForecastChart: View {
    let weighIns: [SeriesPoint]
    var trend: (start: Double, end: Double)?
    let startWeight: Double
    let goal: Double
    let paths: [ForecastPath]
    let origin: Date
    let originLabel: String

    /// The lowest weight drawn sits here; that is the goal when losing.
    private let baseY: CGFloat = 141.3
    private let topY: CGFloat = 34
    /// Days ahead the chart always has room for.
    private let minimumDaysAhead = 56.0

    static func daysToGoal(from start: Double, to goal: Double, ratePerWeek: Double) -> Int? {
        guard ratePerWeek < 0, start > goal else { return nil }
        return Int(((start - goal) / -ratePerWeek * 7).rounded())
    }

    static func dateLabel(_ origin: Date, days: Int) -> String {
        let date = Calendar(identifier: .gregorian).date(byAdding: .day, value: days, to: origin) ?? origin
        return date.formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier: "en_US")))
    }

    var body: some View {
        Canvas { context, size in
            let ends = paths.compactMap { path in
                Self.daysToGoal(from: startWeight, to: goal, ratePerWeek: path.ratePerWeek).map { (path, $0) }
            }
            let firstDay = min(weighIns.map(\.x).min() ?? -42, -7)

            // Fit both axes: back to the first weigh-in and ahead to the slowest path,
            // from the lightest weight shown up to the heaviest.
            let originX = size.width * 100 / 350
            let daysAhead = max(minimumDaysAhead, Double(ends.map(\.1).max() ?? 0))
            let perDay = min((originX - 6) / -firstDay, (size.width - originX - 8) / daysAhead)
            let drawn = weighIns.map(\.y) + [startWeight, goal] + (trend.map { [$0.start, $0.end] } ?? [])
            let low = drawn.min() ?? goal
            let high = max(drawn.max() ?? goal, low + 1)
            let pointsPerKg = min(16.667, (baseY - topY) / (high - low))
            let goalY = baseY - (goal - low) * pointsPerKg
            func x(_ day: Double) -> CGFloat { originX + day * perDay }
            func y(_ kg: Double) -> CGFloat { baseY - (kg - low) * pointsPerKg }

            // Grid: at most five lines.
            let step = [1.0, 2, 5, 10, 20, 50].first { (high - low) / $0 <= 5 } ?? 100
            var kg = (low / step).rounded(.up) * step
            if kg - low < step * 0.4 { kg += step }
            while y(kg) > 24 {
                context.line(from: CGPoint(x: 4, y: y(kg)), to: CGPoint(x: size.width - 22, y: y(kg)), color: Theme.fillLight)
                context.label(String(Int(kg)), at: CGPoint(x: size.width, y: y(kg) + 4), anchor: .bottomTrailing, color: Theme.secondary)
                kg += step
            }

            let start = CGPoint(x: originX, y: y(startWeight))
            if let fastest = ends.first, let slowest = ends.last {
                var fan = polyline([start, CGPoint(x: x(Double(fastest.1)), y: goalY), CGPoint(x: x(Double(slowest.1)), y: goalY)])
                fan.closeSubpath()
                context.fill(fan, with: .color(Theme.fillLight))
            }

            context.line(from: CGPoint(x: 4, y: goalY), to: CGPoint(x: size.width, y: goalY), dash: [2, 4])
            context.line(from: CGPoint(x: originX, y: 8), to: CGPoint(x: originX, y: baseY), color: Theme.fillMid)

            for (index, end) in ends.enumerated().reversed() {
                let target = CGPoint(x: x(Double(end.1)), y: goalY)
                context.line(from: start, to: target,
                             color: index == ends.count - 1 && ends.count > 2 ? Theme.muted : Theme.ink,
                             width: index == 0 ? 2.5 : 1)
            }

            // Trend through the weigh-ins, projected forward until it leaves the chart.
            if let trend {
                let slope = (trend.end - trend.start) / -firstDay
                var ahead = min(42, daysAhead * 0.45)
                if slope != 0 {
                    let toEdge = slope < 0 ? (low - trend.end) / slope : (high - trend.end) / slope
                    ahead = min(ahead, max(0, toEdge))
                }
                let trendEnd = CGPoint(x: x(ahead), y: y(trend.end + slope * ahead))
                context.line(from: CGPoint(x: x(firstDay), y: y(trend.start)), to: CGPoint(x: originX, y: y(trend.end)), width: 1.5)
                context.line(from: CGPoint(x: originX, y: y(trend.end)), to: trendEnd, width: 1.5, dash: [1, 4])
                context.label("trend", at: CGPoint(x: trendEnd.x + 5, y: trendEnd.y + 4), anchor: .bottomLeading)
            }

            for weighIn in weighIns {
                context.dot(at: CGPoint(x: x(weighIn.x), y: y(weighIn.y)), radius: 1.6)
            }

            // Axis
            context.label("goal \(Int(goal))", at: CGPoint(x: 4, y: 160), anchor: .bottomLeading, color: Theme.secondary)
            context.label(originLabel, at: CGPoint(x: originX, y: 160), color: Theme.secondary)
            for (index, end) in ends.enumerated() {
                let tickX = x(Double(end.1))
                context.line(from: CGPoint(x: tickX, y: goalY - 4), to: CGPoint(x: tickX, y: goalY + 5), width: 1.5)
                let text = Self.dateLabel(origin, days: end.1)
                if index == ends.count - 1 && ends.count > 1 {
                    context.label(text, at: CGPoint(x: size.width, y: 160), anchor: .bottomTrailing)
                } else {
                    context.label(text, at: CGPoint(x: tickX, y: 160))
                }
            }
        }
        .frame(height: 170)
        .accessibilityElement()
        .accessibilityLabel("Weight forecast: six weeks of weigh-ins, their trend, and \(paths.count) paths to \(Format.one(goal)) kilograms depending on how much of the weekly deficit goal is met")
    }
}

struct ForecastLegend: View {
    let startWeight: Double
    let goal: Double
    let paths: [ForecastPath]
    let origin: Date
    var trendPerWeek: Double?

    private func rate(_ value: Double) -> String {
        if abs(value) < 0.005 { return "0.0 kg/wk" }
        let digits = String(format: value == (value * 10).rounded() / 10 ? "%.1f" : "%.2f", abs(value))
        return "\(value < 0 ? "−" : "+")\(digits) kg/wk"
    }

    private func row(_ swatch: LegendItem.Swatch, _ name: String, _ rate: String, _ date: String, bold: Bool = false) -> some View {
        HStack(spacing: 0) {
            LegendItem(swatch: swatch, text: name, gap: 8)
            Spacer(minLength: 0)
            Text(rate).frame(width: 90, alignment: .trailing)
            Text(date).frame(width: 56, alignment: .trailing)
        }
        .fontWeight(bold ? .semibold : .regular)
        .frame(height: 24)
        .accessibilityElement(children: .combine)
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(paths.enumerated()), id: \.element.id) { index, path in
                let days = ForecastChart.daysToGoal(from: startWeight, to: goal, ratePerWeek: path.ratePerWeek)
                row(.line(index == 0 ? 2.5 : 1, index == paths.count - 1 && paths.count > 2 ? Theme.muted : Theme.ink),
                    path.id, rate(path.ratePerWeek),
                    days.map { ForecastChart.dateLabel(origin, days: $0) } ?? "—",
                    bold: index == 0)
            }
            if let trendPerWeek {
                row(.dottedLine, "6-week trend", rate((trendPerWeek * 10).rounded() / 10), "—")
                    .rule(.top, color: paths.isEmpty ? .clear : Theme.rule)
            }
        }
    }
}

// MARK: - Lift trend

/// Estimated 1RM per session with its trend, under the next level as a dashed line.
struct LiftTrendChart: View {
    let lift: Lift
    let axis: (start: String, end: String)

    var body: some View {
        Canvas { context, size in
            let target = Double(lift.nextLevel.value)
            let low = min(lift.sessions.map(\.y).min() ?? target, lift.trend.start)
            let targetY: CGFloat = 8
            let perLb = 38 / max(1, target - low)
            func y(_ lb: Double) -> CGFloat { targetY + (target - lb) * perLb }
            func x(_ fraction: Double) -> CGFloat { 4 + fraction * (size.width - 8) }

            context.line(from: CGPoint(x: 4, y: targetY), to: CGPoint(x: size.width - 4, y: targetY), dash: [2, 4])
            context.line(from: CGPoint(x: 4, y: y(lift.trend.start)), to: CGPoint(x: size.width - 4, y: y(lift.trend.end)), width: 1.5)
            for session in lift.sessions {
                context.dot(at: CGPoint(x: x(session.x), y: y(session.y)), radius: 2.5)
            }
            context.label("\(lift.nextLevel.name) \(lift.nextLevel.value)", at: CGPoint(x: 4, y: targetY + 12),
                          anchor: .bottomLeading, color: Theme.secondary)
            context.label(axis.start, at: CGPoint(x: 4, y: 56), anchor: .bottomLeading, color: Theme.secondary)
            context.label(axis.end, at: CGPoint(x: size.width - 4, y: 56), anchor: .bottomTrailing, color: Theme.secondary)
        }
        .frame(height: 58)
        .accessibilityElement()
        .accessibilityLabel("\(lift.id) estimated one-rep max by session since \(axis.start), with trend line and the \(lift.nextLevel.name) level at \(lift.nextLevel.value) pounds")
    }
}

// MARK: - Sessions per week

struct SessionBars: View {
    let weeks: [(label: String, count: Int, isCurrent: Bool)]
    var barWidth: CGFloat = 16
    var pointsPerSession: CGFloat = 20
    /// Tallest a bar may be before all bars are scaled down together.
    var maxBarHeight: CGFloat = 72

    private var perSession: CGFloat {
        min(pointsPerSession, maxBarHeight / CGFloat(max(1, weeks.map(\.count).max() ?? 1)))
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(weeks, id: \.label) { week in
                VStack(spacing: 2) {
                    Theme.ink.frame(width: barWidth, height: max(1, CGFloat(week.count) * perSession))
                    Text(week.label)
                        .fontWeight(week.isCurrent ? .semibold : .regular)
                        .foregroundStyle(week.isCurrent ? Theme.ink : Theme.secondary)
                        .frame(height: 16)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .font(.caption11)
        .accessibilityElement()
        .accessibilityLabel("Sessions per week: " + weeks.map { "\($0.label), \($0.count)" }.joined(separator: "; "))
    }
}

// MARK: - Body figure

/// Block figure coloured by how each segment sits on the low–standard–high scale.
struct BodyFigure: View {
    enum Measure {
        case fat, muscle
    }

    let segments: [BodySegment]
    let measure: Measure

    private func segment(_ id: String) -> BodySegment? { segments.first { $0.id == id } }

    private func kg(_ segment: BodySegment?) -> Double {
        guard let segment else { return 0 }
        return measure == .fat ? segment.fatKg : segment.muscleKg
    }

    private func level(_ segment: BodySegment?) -> SegmentLevel {
        guard let segment else { return .standard }
        return measure == .fat ? segment.fatLevel : segment.muscleLevel
    }

    private func color(_ segment: BodySegment?) -> Color {
        switch (measure, level(segment)) {
        case (_, .standard): Theme.bandNeutral
        case (.fat, .low), (.muscle, .high): Theme.bandGood
        case (.fat, .high), (.muscle, .low): Theme.bandWarn
        }
    }

    private func text(_ segment: BodySegment?) -> String {
        var string = String(format: "%.2f", kg(segment))
        if string.hasSuffix("0") { string.removeLast() }
        return string
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(measure == .fat ? "fat kg" : "muscle kg")
                .font(.caption11)
                .foregroundStyle(Theme.secondary)
                .frame(height: 14)
            Canvas { context, _ in
                let rightArm = segment("R arm"), leftArm = segment("L arm"), trunk = segment("Trunk")
                let rightLeg = segment("R leg"), leftLeg = segment("L leg")

                context.stroke(Path(ellipseIn: CGRect(x: 76.5, y: 5, width: 22, height: 22)), with: .color(Theme.ink), lineWidth: 1)
                context.fill(Path(CGRect(x: 48, y: 34, width: 14, height: 64)), with: .color(color(rightArm)))
                context.fill(Path(CGRect(x: 113, y: 34, width: 14, height: 64)), with: .color(color(leftArm)))
                context.fill(Path(CGRect(x: 66, y: 32, width: 43, height: 72)), with: .color(color(trunk)))
                context.fill(Path(CGRect(x: 66, y: 108, width: 20, height: 78)), with: .color(color(rightLeg)))
                context.fill(Path(CGRect(x: 89, y: 108, width: 20, height: 78)), with: .color(color(leftLeg)))

                context.label(text(rightArm), at: CGPoint(x: 44, y: 70), anchor: .bottomTrailing)
                context.label(text(leftArm), at: CGPoint(x: 131, y: 70), anchor: .bottomLeading)
                context.label(text(trunk), at: CGPoint(x: 87.5, y: 72),
                              color: color(trunk) == Theme.bandGood ? Theme.paper : Theme.ink)
                context.label(text(rightLeg), at: CGPoint(x: 62, y: 151), anchor: .bottomTrailing)
                context.label(text(leftLeg), at: CGPoint(x: 113, y: 151), anchor: .bottomLeading)
                context.label("R", at: CGPoint(x: 76, y: 200), color: Theme.secondary)
                context.label("L", at: CGPoint(x: 99, y: 200), color: Theme.secondary)
            }
            .frame(width: 175, height: 204)
        }
        .accessibilityElement()
        .accessibilityLabel("Body figure, \(measure == .fat ? "fat" : "muscle") by segment: "
                            + segments.map { "\($0.id) \(text($0)) kilograms" }.joined(separator: ", "))
    }
}
