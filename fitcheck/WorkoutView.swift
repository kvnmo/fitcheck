import SwiftUI

struct WorkoutView: View {
    @Environment(AppModel.self) private var model
    private var data: ReportData { model.data }
    private var lifts: [Lift] { data.lifts }

    private var bigThreeTotal: Int { lifts.map(\.estimatedMax).reduce(0, +) }

    private func bodyweightMultiple(_ lb: Int) -> String {
        guard let bodyweight = data.bodyweightLb, bodyweight > 0 else { return "—" }
        return String(format: "%.2f×", Double(lb) / bodyweight)
    }

    var body: some View {
        ReportScreen {
            ScreenHeader(title: "Workout", subtitle: data.todayLabel)
        } content: {
            summary
            if lifts.isEmpty {
                ReportSection(spacing: 6) {
                    Text("Lifts").fontWeight(.semibold)
                    EmptyNote(model.hevyState == .connected
                        ? "No bench press, squat or deadlift in Hevy in the last three months. One-rep maxes, strength levels and plans appear once one is logged."
                        : "Apple Health records that you trained, but not what you lifted. Connect Hevy in Settings to see one-rep maxes, strength levels and plans.")
                }
            } else {
                ForEach(lifts) { liftSection($0) }
                suggestedPlan
            }
            if !data.accessoryLifts.isEmpty { otherLifts }
        }
    }

    private var summary: some View {
        HStack(alignment: .bottom) {
            StatRow(stats: (lifts.isEmpty ? [] : [
                Stat(value: "\(bigThreeTotal) lb", label: "big 3 total"),
                Stat(value: bodyweightMultiple(bigThreeTotal), label: "bodyweight"),
            ]) + [
                Stat(value: "\(data.sessionsThisMonth.count)", label: "sessions \(data.sessionsThisMonth.month)"),
                Stat(value: "\(data.sessionsThisWeek)", label: "this week"),
            ], columns: 2)
            .frame(width: 176)
            Spacer(minLength: 8)
            SessionBars(weeks: data.weeklySessions)
                .frame(width: 156, height: 92, alignment: .bottom)
        }
        .card()
    }

    private func liftSection(_ lift: Lift) -> some View {
        let next = lift.nextLevel
        return ReportSection(spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(lift.id).fontWeight(.semibold)
                Spacer()
                Text("\(lift.estimatedMax) lb").font(.title17)
                Text("1RM · \(bodyweightMultiple(lift.estimatedMax)) BW").foregroundStyle(Theme.secondary)
            }
            .frame(height: 20)
            ScaleBar(
                domain: lift.scale, thresholds: lift.thresholds, colors: Theme.strengthRamp, names: Lift.levels,
                markers: [.init(kind: .primary, value: Double(lift.estimatedMax))]
            )
            LiftTrendChart(lift: lift, axis: data.liftChartLabels)
            HStack(spacing: 0) {
                Text("top set ").foregroundStyle(Theme.secondary)
                Text(lift.topSet)
                Spacer()
                Text("\(lift.ratePerWeek >= 0 ? "▲" : "▼") \(Format.one(abs(lift.ratePerWeek))) lb/wk")
                    .fontWeight(.semibold)
                    .foregroundStyle(lift.ratePerWeek >= 0 ? Theme.good : Theme.bad)
                Spacer()
                Text("\(max(0, next.value - lift.estimatedMax)) lb")
                Text(" to \(next.name)").foregroundStyle(Theme.secondary)
            }
            .frame(height: 16)
        }
    }

    private var suggestedPlan: some View {
        ReportSection {
            SectionTitle("Suggested plan")
            VStack(spacing: 0) {
                ForEach(lifts) { lift in
                    let plan = lift.suggestedPlan
                    NavigationLink(value: Route.plan(liftID: lift.id)) {
                        HStack(spacing: 0) {
                            Text(lift.id).fontWeight(.semibold).frame(width: 72, alignment: .leading)
                            VStack(alignment: .leading, spacing: 0) {
                                Text("\(lift.planSets) × \(lift.planReps) · \(plan.first?.weight ?? 0) → \(plan.last?.weight ?? 0) lb · \(plan.count) wk")
                                Text("\(lift.nextLevel.name) \(lift.nextLevel.value) lb"
                                     + (lift.weekReachingNextLevel(in: plan).map { " by wk \($0)" } ?? " not reached"))
                                    .font(.caption11)
                                    .foregroundStyle(Theme.secondary)
                            }
                            Spacer(minLength: 0)
                            Chevron().foregroundStyle(Theme.secondary)
                        }
                        .frame(height: 52)
                        .rule(.top, color: Theme.rule)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var otherLifts: some View {
        ReportSection {
            SectionTitle("Other lifts")
            VStack(spacing: 0) {
                accessoryRow("", "best set", "1RM", "next")
                    .font(.caption11)
                    .foregroundStyle(Theme.secondary)
                    .frame(height: 28)
                ForEach(data.accessoryLifts) { lift in
                    accessoryRow(lift.id, lift.bestSet, "\(lift.estimatedMax)", lift.next, boldLast: true)
                        .frame(height: 32)
                        .rule(.top, color: Theme.rule)
                        .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func accessoryRow(_ name: String, _ best: String, _ max: String, _ next: String, boldLast: Bool = false) -> some View {
        HStack(spacing: 0) {
            Text(name)
            Spacer(minLength: 0)
            Text(best).frame(width: 78, alignment: .trailing)
            Text(max).frame(width: 52, alignment: .trailing)
            Text(next).fontWeight(boldLast ? .semibold : .regular).frame(width: 78, alignment: .trailing)
        }
    }
}

#Preview {
    NavigationStack { WorkoutView() }.environment(AppModel.preview)
}
