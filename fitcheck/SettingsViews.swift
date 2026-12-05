import AuthenticationServices
import SwiftUI

/// Header over a plain column of form blocks.
private struct FormScreen<Trailing: View, Content: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content

    var body: some View {
        ReportScreen(spacing: 0) {
            ScreenHeader(title: title) { trailing }
        } content: {
            content
            Color.clear.frame(height: 32)
        }
    }
}

extension FormScreen where Trailing == EmptyView {
    init(title: String, @ViewBuilder content: () -> Content) {
        self.init(title: title, trailing: { EmptyView() }, content: content)
    }
}

private struct RouteRow: View {
    let route: Route
    let row: DetailRow

    var body: some View {
        NavigationLink(value: route) { row }.buttonStyle(.plain)
    }
}

// MARK: - Settings

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    private var goalSummary: String {
        let goals = model.goals
        let start = (goals.startWeight ?? model.data.startWeight).map(Format.one) ?? "—"
        return "\(start) → \(goals.goalWeight.map(Format.one) ?? "—") kg"
    }

    var body: some View {
        FormScreen(title: "Settings") {
            FormBlock {
                OutlinedGroup {
                    RouteRow(route: .profile, row: DetailRow(title: "Profile & goals", value: goalSummary, showsChevron: true))
                    RouteRow(route: .profile, row: DetailRow(
                        title: "Calorie limits",
                        value: "\(Format.int(model.goals.weekdayLimit)) / \(Format.int(model.goals.weekendLimit))",
                        showsChevron: true))
                    DetailRow(title: "Week starts", value: "Sunday")
                    DetailRow(title: "Units", value: "kg · lb lifts")
                }
            }
            FormBlock {
                OutlinedGroup {
                    RouteRow(route: .integrations, row: DetailRow(title: "Apple Health", showsChevron: true))
                    RouteRow(route: .hevy, row: DetailRow(
                        title: "Hevy", value: model.hevyState == .connected ? "Connected" : "", showsChevron: true))
                }
            }
        }
    }
}

// MARK: - Profile & goals

struct ProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model

    @State private var startWeight = ""
    @State private var goalWeight = ""
    @State private var goalBodyFat = ""
    @State private var height = ""
    @State private var weekdayLimit = ""
    @State private var weekendLimit = ""
    @State private var proteinTarget = ""
    @State private var loaded = false

    var body: some View {
        FormScreen(title: "Profile & goals") {
            Button { save(); dismiss() } label: { Text("Save").fontWeight(.semibold) }
        } content: {
            FormBlock(label: "Goals") {
                OutlinedGroup {
                    field("Start weight", source: model.goals.startWeight == nil ? "blank uses your first weigh-in" : nil,
                          text: $startWeight, unit: "kg")
                    field("Goal weight", text: $goalWeight, unit: "kg")
                    field("Goal body fat", source: "optional", text: $goalBodyFat, unit: "%")
                }
            }
            FormBlock(label: "Calories per day") {
                OutlinedGroup {
                    field("Sunday to Thursday", text: $weekdayLimit, unit: "kcal")
                    field("Friday and Saturday", text: $weekendLimit, unit: "kcal")
                    field("Protein target", source: "optional", text: $proteinTarget, unit: "g")
                }
            }
            FormBlock(label: "Profile") {
                OutlinedGroup {
                    field("Height", source: model.goals.heightCm == nil && model.healthHeightCm != nil ? "from Apple Health" : nil,
                          text: $height, unit: "cm")
                    row("Date of birth", source: "from Apple Health") { readOnly(dateOfBirth) }
                    row("Sex", source: "from Apple Health") { readOnly(model.sex ?? "Not set") }
                }
            }
        }
        .onAppear(perform: load)
    }

    private var dateOfBirth: String {
        guard let components = model.dateOfBirth, let date = Calendar.current.date(from: components) else { return "Not set" }
        return date.formatted(.dateTime.year().month(.abbreviated).day().locale(Locale(identifier: "en_US")))
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        let goals = model.goals
        func text(_ value: Double?) -> String { value.map { $0 == $0.rounded() ? String(Int($0)) : Format.one($0) } ?? "" }
        startWeight = text(goals.startWeight)
        goalWeight = text(goals.goalWeight)
        goalBodyFat = text(goals.goalBodyFat)
        height = text(goals.heightCm ?? model.healthHeightCm)
        weekdayLimit = String(goals.weekdayLimit)
        weekendLimit = String(goals.weekendLimit)
        proteinTarget = goals.proteinTarget.map(String.init) ?? ""
    }

    /// Reads the fields back; anything that is not a sensible number keeps its old value or clears.
    private func save() {
        func number(_ text: String, in range: ClosedRange<Double>) -> Double? {
            guard let value = Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")),
                  range.contains(value) else { return nil }
            return value
        }
        var goals = model.goals
        goals.startWeight = number(startWeight, in: 20...400)
        goals.goalWeight = number(goalWeight, in: 20...400)
        goals.goalBodyFat = number(goalBodyFat, in: 2...60)
        // Keep following Apple Health unless the height was changed here.
        let enteredHeight = number(height, in: 90...250)
        goals.heightCm = enteredHeight == model.healthHeightCm.map { ($0 * 10).rounded() / 10 } && goals.heightCm == nil ? nil : enteredHeight
        goals.weekdayLimit = number(weekdayLimit, in: 800...8000).map { Int($0) } ?? goals.weekdayLimit
        goals.weekendLimit = number(weekendLimit, in: 800...8000).map { Int($0) } ?? goals.weekendLimit
        goals.proteinTarget = number(proteinTarget, in: 10...500).map { Int($0) }
        model.goals = goals
    }

    private func row(_ title: String, source: String? = nil, @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                if let source { Text(source).font(.caption11).foregroundStyle(Theme.secondary) }
            }
            Spacer()
            control()
        }
        .padding(.horizontal, 12)
        .frame(height: 52)
    }

    private func field(_ title: String, source: String? = nil, text: Binding<String>, unit: String) -> some View {
        row(title, source: source) {
            TextField("", text: text, prompt: Text("–"))
                .accessibilityLabel(title)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.trailing)
                .fontWeight(.semibold)
                #if os(iOS)
                .keyboardType(.decimalPad)
                #endif
                .padding(.horizontal, 8)
                .frame(width: 88, height: 36)
                .background(Theme.ground, in: RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous))
            Text(unit).foregroundStyle(Theme.secondary).frame(width: 30, alignment: .leading)
        }
    }

    private func readOnly(_ value: String) -> some View {
        HStack(spacing: 8) {
            Text(value)
                .fontWeight(.semibold)
                .padding(.horizontal, 8)
                .frame(width: 120, height: 36, alignment: .trailing)
                .background(Theme.ground, in: RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous))
            Color.clear.frame(width: 30, height: 1)
        }
    }
}

// MARK: - Apple Health

struct IntegrationsView: View {
    @Environment(AppModel.self) private var model

    private var status: String {
        switch model.healthState {
        case .unavailable: "Not available"
        case .notAsked: "Not connected"
        case .loading: "Reading…"
        case .ready: model.data.isEmpty ? "No data yet" : "Connected"
        }
    }

    var body: some View {
        FormScreen(title: "Apple Health") {
            FormBlock {
                OutlinedGroup { DetailRow(title: "Status", value: status, bold: true) }
            }
            if model.healthState == .notAsked {
                FormBlock(topPadding: 12) {
                    Button("Allow access") { Task { await model.connectHealth() } }.buttonStyle(FilledButtonStyle())
                }
            }
            FormBlock(label: "What is read") {
                OutlinedGroup {
                    DetailRow(title: "Body", value: "weight · body fat · lean mass · height")
                    DetailRow(title: "Food", value: "calories · protein · carbs · fat")
                    DetailRow(title: "Activity", value: "steps · exercise · energy burned")
                    DetailRow(title: "Workouts", value: "strength sessions")
                    DetailRow(title: "Profile", value: "date of birth · sex")
                }
            }
            FormBlock {
                Text("Nothing is written to Apple Health, and what is read from it stays on this device. To change what is shared, open the Health app, tap your picture, then Apps › Fitcheck.")
                    .font(.caption11)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }
}

// MARK: - Hevy

struct HevyView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession

    private var status: String {
        switch model.hevyState {
        case .unavailable: "Not available"
        case .disconnected: "Not connected"
        case .connecting: "Connecting…"
        case .connected: model.hevySyncing ? "Syncing…" : "Connected"
        }
    }

    var body: some View {
        FormScreen(title: "Hevy") {
            FormBlock {
                OutlinedGroup {
                    DetailRow(title: "Status", value: status, bold: true)
                    if model.hevyState == .connected {
                        if let username = model.hevyUsername, !username.isEmpty {
                            DetailRow(title: "Account", value: username)
                        }
                        DetailRow(title: "Workouts", value: "\(model.hevyWorkoutCount) in the last \(HevyStore.historyDays) days")
                    }
                }
            }
            if let problem = model.hevyProblem {
                FormBlock(topPadding: 12) { note(problem) }
            }
            switch model.hevyState {
            case .disconnected, .connecting:
                FormBlock(topPadding: 12) {
                    Button("Connect Hevy") { Task { await model.connectHevy(using: webAuthenticationSession) } }
                        .buttonStyle(FilledButtonStyle())
                        .disabled(model.hevyState == .connecting)
                }
            case .connected:
                FormBlock(topPadding: 12) {
                    Button("Disconnect") { Task { await model.disconnectHevy() } }.buttonStyle(FilledButtonStyle())
                }
            case .unavailable:
                EmptyView()
            }
            FormBlock(label: "What is read") {
                OutlinedGroup {
                    DetailRow(title: "Workouts", value: "date · exercises · sets")
                    DetailRow(title: "Sets", value: "weight · reps · set type")
                }
            }
            FormBlock {
                note(model.hevyState == .unavailable
                    ? "This build is not set up to connect to Hevy yet."
                    : "You sign in on Hevy's own page. The sign-in is kept on Fitcheck's server so it can fetch your workouts; the workouts are stored only on this device. Disconnecting deletes both. Nothing is written to Hevy.")
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.caption11)
            .foregroundStyle(Theme.secondary)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }
}

#Preview {
    NavigationStack { SettingsView() }.environment(AppModel.preview)
}
