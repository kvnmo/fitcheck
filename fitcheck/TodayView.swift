import SwiftUI

struct TodayView: View {
    /// Jumps to the tab holding a section's detail.
    let showTab: (AppTab) -> Void

    @Environment(AppModel.self) private var model
    private var data: ReportData { model.data }

    var body: some View {
        ReportScreen {
            ScreenHeader(title: "Today", subtitle: data.todayLabel) {
                NavigationLink(value: Route.settings) {
                    Image(systemName: "slider.horizontal.3")
                }
                .accessibilityLabel("Settings")
            }
        } content: {
            HealthNotice()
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
            if let body_ = data.body {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(Format.one(body_.weight)).font(.hero34)
                    Text(" kg").font(.system(size: 15))
                    if let change = data.changeFromLastWeek {
                        Text("\(change > 0 ? "▲" : "▼") \(Format.one(abs(change))) kg")
                            .fontWeight(.semibold)
                            .foregroundStyle(change > 0 ? Theme.bad : Theme.good)
                            .padding(.leading, 10)
                        Text(" from last week").foregroundStyle(Theme.secondary)
                    }
                }
                .frame(height: 40)
                if let goal = data.goalWeight {
                    CompositionBar(body_, start: data.startWeight ?? body_.weight, goal: goal)
                        .padding(.top, 8)
                }
                if data.weeklyAverages.count > 1 {
                    WeeklySparkline(values: data.weeklyAverages, axisLabels: data.weeklyAverageLabels)
                        .padding(.top, 8)
                }
                if let from = data.lastWeekWeight, let to = data.predictedWeight {
                    PredictionCard(from: from, to: to, weighIns: data.week.map(\.weight))
                        .padding(.top, 12)
                }
                if let goal = data.goalWeight, let date = data.goalDateAtLimits {
                    HStack {
                        Text("\(Format.one(goal)) kg at limits every day").foregroundStyle(Theme.secondary)
                        Spacer()
                        Text(date)
                    }
                    .frame(height: 32)
                }
            } else {
                EmptyNote("No weigh-ins in Apple Health yet.")
            }
        }
    }

    // MARK: Calories

    private var calories: some View {
        ReportSection(spacing: 0, topPadding: 4) {
            SectionLink(title: "Calories") { showTab(.trends) }
            if let today = data.today {
                HStack(alignment: .bottom) {
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text(today.eaten.map(Format.int) ?? "—").font(.hero26)
                        Text(" / \(Format.int(today.limit)) kcal").foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 0) {
                        if let delta = today.delta {
                            Text(Format.delta(delta, spaced: true))
                                .fontWeight(.semibold)
                                .foregroundStyle(Format.deltaColor(delta))
                        }
                        if let weekDelta = data.weekDelta {
                            HStack(spacing: 3) {
                                Text("week").foregroundStyle(Theme.secondary)
                                Text(Format.delta(weekDelta, spaced: true))
                                    .fontWeight(.semibold)
                                    .foregroundStyle(Format.deltaColor(weekDelta))
                            }
                            .font(.caption11)
                        }
                    }
                }
                .frame(height: 32)
                CalorieWeekChart(days: data.week, height: 70, ceiling: 2310, barWidth: 30, gutter: 0, showsLimitValues: false)
                    .padding(.top, 8)
                WeekAlignedRow(gutter: 0, cells: data.week.map { TableCell.delta($0.delta) })
                    .frame(height: 16)
                if data.todayMacros.isEmpty {
                    EmptyNote(today.eaten == nil ? "No food logged in Apple Health today." : "No protein, carbs or fat logged today.")
                        .padding(.top, 8)
                } else {
                    MacroBreakdown(macros: data.todayMacros)
                        .padding(.top, 12)
                }
            }
        }
    }

    // MARK: Body

    private var bodySection: some View {
        ReportSection(spacing: 0, topPadding: 4) {
            SectionLink(title: "Body") { showTab(.body) }
            if let body_ = data.body, let bodyFat = body_.bodyFatPercent, let muscle = body_.muscle {
                StatRow(stats: [
                    Stat(value: "\(Format.one(bodyFat)) %", label: "body fat"),
                    Stat(value: "\(Format.one(muscle)) kg", label: body_.bone == nil ? "lean mass" : "muscle"),
                    Stat(value: body_.bmi.map(Format.one) ?? "—", label: "BMI"),
                ])
                BodyFatGauge(value: bodyFat, goal: data.goalBodyFat)
                    .padding(.top, 12)
            } else if let bmi = data.body?.bmi {
                StatRow(stats: [Stat(value: Format.one(bmi), label: "BMI")])
                EmptyNote("No body fat readings in Apple Health. A smart scale that writes to Health adds them.")
                    .padding(.top, 8)
            } else {
                EmptyNote("No body measurements in Apple Health yet.")
            }
        }
    }

    // MARK: Training

    private var training: some View {
        ReportSection(spacing: 0, topPadding: 4) {
            SectionLink(title: "Training") { showTab(.workout) }
            if !data.lifts.isEmpty {
                StatRow(stats: data.lifts.map {
                    Stat(value: "\($0.estimatedMax) lb", label: "\($0.id.lowercased()) 1RM")
                })
            }
            HStack {
                Text("This week").foregroundStyle(Theme.secondary)
                Spacer()
                Text("\(data.sessionsThisWeek) strength \(data.sessionsThisWeek == 1 ? "session" : "sessions") · \(data.exerciseMinutesThisWeek) exercise min")
            }
            .frame(height: 32)
            .rule(.top, color: data.lifts.isEmpty ? .clear : Theme.rule)
            .padding(.top, data.lifts.isEmpty ? 0 : 8)
        }
    }
}

/// Body fat on a 0–35 % scale: bands by category, faded past the current value, with the goal marked.
struct BodyFatGauge: View {
    let value: Double
    var goal: Double?

    private let edges: [Double] = [0, 6, 14, 18, 25, 35]
    private let names = ["", "athlete", "fit", "average", "high"]
    private var top: Double { edges[edges.count - 1] }
    /// The value kept on the scale.
    private var shown: Double { min(max(value, 0), top) }

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                Text("Body fat")
                    .foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let goal {
                    Text("goal \(Int(goal))")
                        .font(.caption11)
                        .foregroundStyle(Theme.secondary)
                        .fixedSize()
                        .position(x: geo.size.width * min(goal, top) / top, y: 8)
                }
                Text("\(Format.one(value)) %")
                    .fontWeight(.semibold)
                    .fixedSize()
                    .position(x: geo.size.width * shown / top, y: 8)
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
                    let valueX = geo.size.width * shown / top
                    Theme.paper.opacity(0.7)
                        .frame(width: max(0, geo.size.width - valueX), height: 16)
                        .offset(x: valueX)
                    if let goal {
                        Theme.ink.frame(width: 1, height: 22).position(x: geo.size.width * min(goal, top) / top, y: 8)
                    }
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
        .accessibilityLabel("Body fat \(Format.one(value)) percent" + (goal.map { ", goal \(Int($0)) percent" } ?? ""))
    }
}

#Preview {
    NavigationStack { TodayView { _ in } }.environment(AppModel.preview)
}
