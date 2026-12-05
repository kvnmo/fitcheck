import SwiftUI

/// Week-by-week progression editor for the big three lifts.
struct PlanView: View {
    @Environment(AppModel.self) private var model
    private var lifts: [Lift] { model.data.lifts }

    @State private var liftID: String
    /// Edited plans by lift; lifts without an entry show the suggested plan.
    @State private var plans: [String: [PlanWeek]] = [:]
    @State private var selectedWeek = 0

    init(liftID: String) {
        _liftID = State(initialValue: liftID)
    }

    private var lift: Lift { lifts.first { $0.id == liftID } ?? lifts[0] }
    private var plan: [PlanWeek] { plans[liftID] ?? lift.suggestedPlan }
    private var selected: Int { min(max(0, selectedWeek), plan.count - 1) }

    private func change(_ edit: (inout [PlanWeek]) -> Void) {
        var next = plan
        edit(&next)
        plans[liftID] = next
    }

    var body: some View {
        ReportScreen {
            ScreenHeader(title: "Plan") {
                Button("Suggested") {
                    plans[liftID] = nil
                    selectedWeek = 0
                }
            }
        } content: {
            SegmentedToggle(options: lifts.map { ($0.id, $0.id) }, selection: $liftID, boldSelection: true)
                .padding(.horizontal, 16)
                .onChange(of: liftID) { selectedWeek = 0 }
            projection
            weekEditor
            weekList
        }
    }

    // MARK: Projection

    private var projection: some View {
        let maxes = plan.map(\.estimatedMax)
        let target = lift.nextLevel.value
        let end = maxes.last ?? lift.estimatedMax
        let gain = end - lift.estimatedMax
        let low = Double(min(lift.estimatedMax, maxes.min() ?? lift.estimatedMax) - 10)
        let high = Double(max(target, maxes.max() ?? target) + 5)
        let chartHeight: CGFloat = 80
        func barHeight(_ value: Int) -> CGFloat {
            ((Double(value) - low) / (high - low) * chartHeight).rounded()
        }

        return ReportSection(spacing: 12) {
            StatRow(stats: [
                Stat(value: "\(lift.estimatedMax) lb", label: "1RM now"),
                Stat(value: "\(end) lb", label: "wk \(plan.count) · \(gain >= 0 ? "+" : "−")\(abs(gain))"),
                Stat(value: lift.weekReachingNextLevel(in: plan).map { "wk \($0)" } ?? "—",
                     label: "\(lift.nextLevel.name) \(target) lb"),
            ])
            VStack(spacing: 0) {
                HStack(alignment: .bottom, spacing: 4) {
                    ForEach(plan.indices, id: \.self) { index in
                        (index == selected ? Theme.ink : Theme.muted)
                            .frame(height: max(0, barHeight(maxes[index])))
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: chartHeight, alignment: .bottom)
                .padding(.trailing, 34)
                .overlay(alignment: .top) {
                    let lineY = chartHeight - barHeight(target)
                    Theme.ink
                        .frame(height: 1)
                        .padding(.vertical, 1)
                        .background(Theme.paper)
                        .padding(.trailing, 34)
                        .offset(y: lineY - 1)
                    Text("\(target)")
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .offset(y: lineY - 7)
                }
                HStack(spacing: 4) {
                    ForEach(plan.indices, id: \.self) { index in
                        Text("\(index + 1)").frame(maxWidth: .infinity)
                    }
                }
                .foregroundStyle(Theme.secondary)
                .padding(.trailing, 34)
                .frame(height: 20)
                .rule(.top)
            }
            .font(.caption11)
            .accessibilityElement()
            .accessibilityLabel("Estimated one-rep max by week: " + maxes.map(String.init).joined(separator: ", ") + ". Target \(target).")
        }
    }

    // MARK: Selected week

    private var weekEditor: some View {
        let week = plan[selected]
        return VStack(spacing: 0) {
            HStack {
                Text("Week \(selected + 1)").fontWeight(.semibold)
                Spacer()
                Button("Remove week") {
                    guard plan.count > 1 else { return }
                    let index = selected
                    change { $0.remove(at: index) }
                    selectedWeek = min(index, plan.count - 1)
                }
                .buttonStyle(OutlineButtonStyle(horizontalPadding: 12, onCard: true))
                .disabled(plan.count <= 1)
            }
            .frame(height: Theme.tapTarget)
            stepper("sets", value: week.sets, range: 1...8, step: 1, \.sets)
            stepper("reps", value: week.reps, range: 1...15, step: 1, \.reps)
            stepper("weight lb", value: week.weight, range: 5...1000, step: 5, \.weight)
        }
        .card(top: 4, bottom: 12)
    }

    private func stepper(_ label: String, value: Int, range: ClosedRange<Int>, step: Int,
                         _ field: WritableKeyPath<PlanWeek, Int>) -> some View {
        func bump(_ delta: Int) {
            let index = selected
            change { $0[index][keyPath: field] = min(range.upperBound, max(range.lowerBound, value + delta)) }
        }
        return HStack(spacing: 8) {
            Text(label).foregroundStyle(Theme.secondary)
            Spacer()
            Button { bump(-step) } label: { Text("−") }
                .buttonStyle(OutlineButtonStyle(onCard: true))
                .frame(width: Theme.tapTarget)
                .accessibilityLabel("Less \(label)")
            Text("\(value)")
                .fontWeight(.semibold)
                .frame(width: Theme.tapTarget)
            Button { bump(step) } label: { Text("+") }
                .buttonStyle(OutlineButtonStyle(onCard: true))
                .frame(width: Theme.tapTarget)
                .accessibilityLabel("More \(label)")
        }
        .frame(height: 50)
    }

    // MARK: All weeks

    private var weekList: some View {
        VStack(spacing: 0) {
            weekRow("wk", "sets × reps @ lb", "1RM", "volume")
                .font(.caption11)
                .foregroundStyle(Theme.secondary)
                .frame(height: 28)
            ForEach(plan.indices, id: \.self) { index in
                let week = plan[index]
                let isSelected = index == selected
                Button { selectedWeek = index } label: {
                    weekRow("\(index + 1)", "\(week.sets) × \(week.reps) @ \(week.weight)",
                            "\(week.estimatedMax)", Format.int(week.volume), boldSpec: true)
                        .foregroundStyle(isSelected ? Theme.paper : Theme.ink)
                        .frame(height: Theme.tapTarget)
                        .background(isSelected ? Theme.ink : Theme.paper,
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            Button("+ Add week") {
                change { weeks in
                    guard let last = weeks.last else { return }
                    weeks.append(PlanWeek(sets: last.sets, reps: last.reps, weight: last.weight + 5))
                }
                selectedWeek = plan.count - 1
            }
            .buttonStyle(OutlineButtonStyle(onCard: true))
            .padding(.top, 12)
        }
        .card(top: 8)
    }

    private func weekRow(_ week: String, _ spec: String, _ max: String, _ volume: String, boldSpec: Bool = false) -> some View {
        HStack(spacing: 0) {
            Text(week).frame(width: 36, alignment: .leading)
            Text(spec).fontWeight(boldSpec ? .semibold : .regular)
            Spacer(minLength: 0)
            Text(max).frame(width: 56, alignment: .trailing)
            Text(volume).frame(width: 64, alignment: .trailing)
        }
        .padding(.horizontal, 8)
    }
}

#Preview {
    NavigationStack { PlanView(liftID: "Bench") }.environment(AppModel.preview)
}
