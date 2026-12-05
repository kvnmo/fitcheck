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
    var body: some View {
        FormScreen(title: "Settings") {
            FormBlock {
                OutlinedGroup {
                    RouteRow(route: .profile, row: DetailRow(
                        title: "Profile & goals",
                        value: "\(Format.one(SampleData.startWeight)) → \(Format.one(SampleData.goalWeight)) kg",
                        showsChevron: true))
                    DetailRow(title: "Calorie limits",
                              value: "\(Format.int(SampleData.weekdayLimit)) / \(Format.int(SampleData.weekendLimit))")
                    DetailRow(title: "Week starts", value: "Sunday")
                    DetailRow(title: "Units", value: "kg · lb lifts")
                }
            }
            FormBlock {
                OutlinedGroup {
                    RouteRow(route: .integrations, row: DetailRow(title: "Integrations", showsChevron: true))
                }
            }
            FormBlock {
                OutlinedGroup {
                    RouteRow(route: .setup, row: DetailRow(title: "Set up", showsChevron: true))
                }
            }
        }
    }
}

// MARK: - Profile & goals

struct ProfileView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var startWeight = Format.one(SampleData.startWeight)
    @State private var goalWeight = Format.one(SampleData.goalWeight)
    @State private var goalBodyFat = String(Int(SampleData.goalBodyFat))
    @State private var height = String(Int(SampleData.heightCm))

    var body: some View {
        FormScreen(title: "Profile & goals") {
            // Values are not persisted yet; saving just returns.
            Button { dismiss() } label: { Text("Save").fontWeight(.semibold) }
        } content: {
            FormBlock(label: "Goals") {
                OutlinedGroup {
                    field("Start weight", text: $startWeight, unit: "kg")
                    field("Goal weight", text: $goalWeight, unit: "kg")
                    field("Goal body fat", text: $goalBodyFat, unit: "%")
                }
            }
            FormBlock(label: "Profile") {
                OutlinedGroup {
                    field("Height", source: "from Renpho CSV", text: $height, unit: "cm")
                    row("Date of birth", source: "from Apple Health") { readOnly("Not set") }
                    row("Sex", source: "from Apple Health") { readOnly("Male") }
                }
            }
        }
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
            TextField(title, text: text)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.trailing)
                .fontWeight(.semibold)
                #if os(iOS)
                .keyboardType(.decimalPad)
                #endif
                .padding(.horizontal, 8)
                .frame(width: 88, height: 36)
                .background(Theme.ground, in: RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous))
            Text(unit).foregroundStyle(Theme.secondary).frame(width: 24, alignment: .leading)
        }
    }

    private func readOnly(_ value: String) -> some View {
        HStack(spacing: 8) {
            Text(value)
                .fontWeight(.semibold)
                .padding(.horizontal, 8)
                .frame(width: 120, height: 36, alignment: .trailing)
                .background(Theme.ground, in: RoundedRectangle(cornerRadius: Theme.fieldRadius, style: .continuous))
            Color.clear.frame(width: 24, height: 1)
        }
    }
}

// MARK: - Integrations

struct IntegrationsView: View {
    var body: some View {
        FormScreen(title: "Integrations") {
            FormBlock(label: "Automatic") {
                OutlinedGroup {
                    DetailRow(title: "Apple Health", subtitle: "asked at set up", value: "Connected", bold: true, height: 52)
                    RouteRow(route: .hevy, row: DetailRow(title: "Hevy", value: "Not connected", showsChevron: true, bold: true, height: 52))
                }
            }
            FormBlock(label: "Manual import") {
                OutlinedGroup {
                    RouteRow(route: .renpho, row: DetailRow(title: "Renpho CSV", value: "1 import · 232 readings",
                                                           showsChevron: true, bold: true, height: 52))
                    RouteRow(route: .dexa, row: DetailRow(title: "BodySpec DEXA", value: "1 scan · no values",
                                                         showsChevron: true, bold: true, height: 52))
                }
            }
        }
    }
}

// The integration screens below lay out the flows; their actions are not connected to a data layer yet.

struct HevyView: View {
    @State private var apiKey = ""

    var body: some View {
        FormScreen(title: "Hevy") {
            FormBlock {
                OutlinedGroup { DetailRow(title: "Status", value: "Not connected") }
            }
            FormBlock(label: "API key") {
                TextField("API key", text: $apiKey, prompt: Text("xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx").foregroundStyle(Theme.muted))
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                    .padding(.horizontal, 16)
                    .frame(height: Theme.tapTarget)
                    .background(Theme.paper, in: Capsule())
            }
            FormBlock(topPadding: 12) {
                Button("Connect") {}.buttonStyle(FilledButtonStyle())
            }
            FormBlock {
                OutlinedGroup { DetailRow(title: "Get a key", value: "hevy.com/settings?developer") }
            }
            FormBlock(label: "After connecting") {
                OutlinedGroup {
                    DetailRow(title: "Workouts", value: "—")
                    DetailRow(title: "Last sync", value: "—")
                    DetailRow(title: "Disconnect")
                }
            }
        }
    }
}

struct RenphoView: View {
    var body: some View {
        FormScreen(title: "Renpho CSV") {
            FormBlock {
                Button("Import CSV") {}.buttonStyle(FilledButtonStyle())
            }
            FormBlock(label: "Imports") {
                OutlinedGroup {
                    ImportCard(title: "RENPHO_Health-Kaymo.csv",
                               detail: "Feb 18 – Nov 21 · 232 readings · imported Dec 3",
                               actions: ["Replace", "Remove"])
                }
            }
            FormBlock {
                OutlinedGroup {
                    DetailRow(title: "Readings already in Apple Health", value: "Skip")
                    DetailRow(title: "Imported readings", value: "232")
                }
            }
            FormBlock {
                Button("Remove all imported readings") {}.buttonStyle(OutlineButtonStyle())
            }
        }
    }
}

struct DexaView: View {
    var body: some View {
        FormScreen(title: "BodySpec DEXA") {
            FormBlock {
                Button("Import report") {}.buttonStyle(FilledButtonStyle())
            }
            FormBlock(topPadding: 8) {
                Button("Enter manually") {}.buttonStyle(OutlineButtonStyle())
            }
            FormBlock(label: "Scans") {
                OutlinedGroup {
                    ImportCard(title: "Nov 2026 · BodySpec",
                               detail: "no values yet · body fat · lean · fat · bone",
                               actions: ["Edit", "Remove"])
                }
            }
            FormBlock {
                OutlinedGroup {
                    DetailRow(title: "Scan every", value: "3 months")
                    DetailRow(title: "Next scan", value: "Feb 2027")
                }
            }
            FormBlock {
                Button("Remove all scans") {}.buttonStyle(OutlineButtonStyle())
            }
        }
    }
}

/// An imported file or scan with its actions.
private struct ImportCard: View {
    let title: String
    let detail: String
    let actions: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).fontWeight(.semibold).truncationMode(.tail)
            Text(detail)
                .font(.caption11)
                .foregroundStyle(Theme.secondary)
                .padding(.top, 2)
            HStack(spacing: 8) {
                ForEach(actions, id: \.self) { action in
                    Button(action) {}.buttonStyle(OutlineButtonStyle(horizontalPadding: 14, onCard: true))
                }
            }
            .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
    }
}

#Preview {
    NavigationStack { SettingsView() }
}
