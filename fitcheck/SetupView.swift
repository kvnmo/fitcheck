import SwiftUI

/// First-run checklist. Apple Health gates everything else.
struct SetupView: View {
    let onContinue: () -> Void

    @Environment(AppModel.self) private var model

    /// Apple Health has been asked, or cannot be asked on this device.
    private var healthAllowed: Bool { model.healthWasAsked || model.healthState == .unavailable }
    private var hasGoal: Bool { model.goals.goalWeight != nil }
    private var canContinue: Bool { healthAllowed && hasGoal }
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
                        Text(model.healthState == .unavailable ? "not available on this device" : "required · read only")
                            .font(.caption11).foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    Button { Task { await model.connectHealth() } } label: {
                        Text(healthAllowed ? "Asked" : "Allow")
                            .fontWeight(.semibold)
                            .foregroundStyle(healthAllowed ? Theme.secondary : Theme.paper)
                            .frame(width: 88, height: Theme.tapTarget)
                            .contentShape(Capsule())
                            .glassCapsule(tint: healthAllowed ? nil : Theme.ink)
                    }
                    .buttonStyle(.plain)
                    .disabled(healthAllowed)
                }
                .padding(.horizontal, 12)
                .frame(height: 60)

                step("Goals", note: hasGoal ? "goal weight set" : "goal weight · required", done: hasGoal, route: .profile)
            }
            .padding(.horizontal, Theme.gutter)

            Spacer(minLength: 16)

            Button(action: onContinue) {
                Text("Continue")
                    .fontWeight(.semibold)
                    .foregroundStyle(canContinue ? Theme.paper : Theme.muted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .contentShape(Capsule())
                    .glassCapsule(tint: canContinue ? Theme.ink : nil, interactive: canContinue)
            }
            .buttonStyle(.plain)
            .disabled(!canContinue)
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

    private func step(_ title: String, note: String, done: Bool, route: Route) -> some View {
        NavigationLink(value: route) {
            HStack(spacing: 12) {
                checkbox(filled: done, color: restColor)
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
    NavigationStack { SetupView {} }.environment(AppModel.preview)
}
