import SwiftUI

/// First-run checklist. Apple Health gates everything else.
struct SetupView: View {
    let onContinue: () -> Void

    @AppStorage("healthAllowed") private var healthAllowed = false

    private var restColor: Color { healthAllowed ? Theme.ink : Theme.muted }

    var body: some View {
        VStack(spacing: 0) {
            Text("Set up")
                .font(.system(size: 34, weight: .bold))
                .padding(.bottom, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .frame(height: 96)
                .padding(.horizontal, Theme.gutter)

            OutlinedGroup {
                HStack(spacing: 12) {
                    checkbox(filled: healthAllowed, color: Theme.ink)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Apple Health").fontWeight(.semibold)
                        Text("required").font(.caption11).foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    // Stands in for the HealthKit authorization request.
                    Button { healthAllowed.toggle() } label: {
                        Text(healthAllowed ? "Allowed" : "Allow")
                            .fontWeight(.semibold)
                            .foregroundStyle(healthAllowed ? Theme.secondary : Theme.paper)
                            .frame(width: 88, height: Theme.tapTarget)
                            .contentShape(Capsule())
                            .glassCapsule(tint: healthAllowed ? nil : Theme.ink)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .frame(height: 60)

                step("Profile", note: "height · date of birth · sex", route: .profile)
                step("Goals", note: "start · goal weight", route: .profile)
                step("Hevy", note: "optional", route: .hevy)
                step("Renpho CSV", note: "optional", route: .renpho)
                step("BodySpec DEXA", note: "optional", route: .dexa)
            }
            .padding(.horizontal, Theme.gutter)

            Spacer(minLength: 16)

            Button(action: onContinue) {
                Text("Continue")
                    .fontWeight(.semibold)
                    .foregroundStyle(healthAllowed ? Theme.paper : Theme.muted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .contentShape(Capsule())
                    .glassCapsule(tint: healthAllowed ? Theme.ink : nil, interactive: healthAllowed)
            }
            .buttonStyle(.plain)
            .disabled(!healthAllowed)
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.ground)
        .reportStyle()
    }

    private func checkbox(filled: Bool, color: Color) -> some View {
        Circle()
            .fill(filled ? color : Color.clear)
            .overlay { Circle().strokeBorder(color, lineWidth: 1.5) }
            .frame(width: 18, height: 18)
            .accessibilityHidden(true)
    }

    private func step(_ title: String, note: String, route: Route) -> some View {
        NavigationLink(value: route) {
            HStack(spacing: 12) {
                checkbox(filled: false, color: restColor)
                Text(title)
                Spacer()
                HStack(spacing: 8) {
                    Text(note).font(.caption11)
                    Chevron()
                }
            }
            .foregroundStyle(restColor)
            .padding(.horizontal, 12)
            .frame(height: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!healthAllowed)
    }
}

#Preview {
    NavigationStack { SetupView {} }
}
