import SwiftUI

struct TodayView: View {
    /// Jumps to the tab holding a section's detail.
    let showTab: (AppTab) -> Void

    private let body_ = SampleData.body
    private let today = SampleData.today

    var body: some View {
        ReportScreen {
            ScreenHeader(title: "Today", subtitle: SampleData.todayLabel) {
                NavigationLink(value: Route.settings) {
                    Image(systemName: "slider.horizontal.3")
                }
                .accessibilityLabel("Settings")
            }
        } content: {
            weight
            calories
            bodySection
            training
        }
    }

    // MARK: Weight

    private var weight: some View {
        ReportSection(spacing: 0, topPadding: 4) {
            SectionLink(title: "Weight") { showTab(.trends) }
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(Format.one(body_.weight)).font(.hero34)
                Text(" kg").font(.system(size: 15))
                let change = SampleData.changeFromLastWeek
                Text("\(change > 0 ? "▲" : "▼") \(Format.one(abs(change))) kg")
                    .fontWeight(.semibold)
                    .foregroundStyle(change > 0 ? Theme.bad : Theme.good)
                    .padding(.leading, 10)
                Text(" from last week").foregroundStyle(Theme.secondary)
            }
            .frame(height: 40)
            CompositionBar(body_, start: SampleData.startWeight, goal: SampleData.goalWeight)
                .padding(.top, 8)
            WeeklySparkline(values: SampleData.weeklyAverages, axisLabels: SampleData.weeklyAverageLabels)
                .padding(.top, 8)
            PredictionCard(from: SampleData.lastWeekWeight, to: SampleData.predictedWeight,
                           weighIns: SampleData.week.map(\.weight))
                .padding(.top, 12)
            HStack {
                Text("\(Format.one(SampleData.goalWeight)) kg at limits every day").foregroundStyle(Theme.secondary)
                Spacer()
                Text(SampleData.goalDateAtLimits)
            }
            .frame(height: 32)
        }
    }

    // MARK: Calories

    private var calories: some View {
        ReportSection(spacing: 0, topPadding: 4) {
            SectionLink(title: "Calories") { showTab(.trends) }
            HStack(alignment: .bottom) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(Format.int(today.eaten ?? 0)).font(.hero26)
                    Text(" / \(Format.int(today.limit)) kcal").foregroundStyle(Theme.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    if let delta = today.delta {
                        Text(Format.delta(delta, spaced: true))
                            .fontWeight(.semibold)
                            .foregroundStyle(Format.deltaColor(delta))
                    }
                    HStack(spacing: 3) {
                        Text("week").foregroundStyle(Theme.secondary)
                        Text(Format.delta(SampleData.weekDelta, spaced: true))
                            .fontWeight(.semibold)
                            .foregroundStyle(Format.deltaColor(SampleData.weekDelta))
                    }
                    .font(.caption11)
                }
            }
            .frame(height: 32)
            CalorieWeekChart(days: SampleData.week, height: 70, ceiling: 2310, barWidth: 30, gutter: 0, showsLimitValues: false)
                .padding(.top, 8)
            WeekAlignedRow(gutter: 0, cells: SampleData.week.map { TableCell.delta($0.delta) })
                .frame(height: 16)
            MacroBreakdown(macros: SampleData.todayMacros)
                .padding(.top, 12)
        }
    }

    // MARK: Body

    private var bodySection: some View {
        ReportSection(spacing: 0, topPadding: 4) {
            SectionLink(title: "Body") { showTab(.body) }
            StatRow(stats: [
                Stat(value: "\(Format.one(body_.bodyFatPercent)) %", label: "body fat · scale"),
                Stat(value: "\(Format.one(body_.muscle)) kg", label: "muscle · scale"),
                Stat(value: Format.one(body_.bmi), label: "BMI"),
            ])
            BodyFatGauge(value: body_.bodyFatPercent, goal: SampleData.goalBodyFat)
                .padding(.top, 12)
        }
    }

    // MARK: Training

    private var training: some View {
        ReportSection(spacing: 0, topPadding: 4) {
            SectionLink(title: "Training") { showTab(.workout) }
            StatRow(stats: SampleData.lifts.map {
                Stat(value: "\($0.estimatedMax) lb", label: "\($0.id.lowercased()) 1RM")
            })
            HStack {
                Text("This week").foregroundStyle(Theme.secondary)
                Spacer()
                Text("\(SampleData.sessionsThisWeek) logged · \(SampleData.exerciseMinutesThisWeek) exercise min")
            }
            .frame(height: 32)
            .rule(.top, color: Theme.rule)
            .padding(.top, 8)
        }
    }
}

/// Body fat on a 0–35 % scale: bands by category, faded past the current value, with the goal marked.
struct BodyFatGauge: View {
    let value: Double
    let goal: Double

    private let edges: [Double] = [0, 6, 14, 18, 25, 35]
    private let names = ["", "athlete", "fit", "average", "high"]
    private var top: Double { edges[edges.count - 1] }

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                Text("Body fat")
                    .foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("goal \(Int(goal))")
                    .font(.caption11)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize()
                    .position(x: geo.size.width * goal / top, y: 8)
                Text("\(Format.one(value)) %")
                    .fontWeight(.semibold)
                    .fixedSize()
                    .position(x: geo.size.width * value / top, y: 8)
            }
            .frame(height: 16)

            WeightedHStack(spacing: 2) {
                Color.clear.outlined(Theme.bandNeutral).flex(edges[1] - edges[0])
                Theme.bandGood.flex(edges[2] - edges[1])
                Theme.bandGood.flex(edges[3] - edges[2])
                Theme.bandNeutral.flex(edges[4] - edges[3])
                Theme.bandWarn.flex(edges[5] - edges[4])
            }
            .frame(height: 16)
            .overlay {
                GeometryReader { geo in
                    let valueX = geo.size.width * value / top
                    Theme.paper.opacity(0.7)
                        .frame(width: max(0, geo.size.width - valueX), height: 16)
                        .offset(x: valueX)
                    Theme.ink.frame(width: 1, height: 22).position(x: geo.size.width * goal / top, y: 8)
                    Theme.ink.frame(width: 3, height: 24).position(x: valueX, y: 8)
                }
            }

            WeightedHStack(spacing: 2) {
                ForEach(names.indices, id: \.self) { index in
                    HStack(spacing: 3) {
                        Text(String(Int(edges[index]))).foregroundStyle(index == 0 ? Theme.secondary : Theme.ink)
                        Text(names[index])
                        if index == names.count - 1 {
                            Spacer(minLength: 0)
                            Text(String(Int(top)))
                        }
                    }
                    .fixedSize(horizontal: index != names.count - 1, vertical: false)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .flex(edges[index + 1] - edges[index])
                }
            }
            .font(.caption11)
            .foregroundStyle(Theme.secondary)
            .frame(height: 16)
        }
        .accessibilityElement()
        .accessibilityLabel("Body fat \(Format.one(value)) percent, goal \(Int(goal)) percent")
    }
}

#Preview {
    NavigationStack { TodayView { _ in } }
}
