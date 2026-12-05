import SwiftUI

/// Screens reached by pushing onto a tab's stack.
enum Route: Hashable {
    case settings, profile, integrations, hevy, renpho, dexa, setup
    case plan(liftID: String)
}

struct ContentView: View {
    @AppStorage("didSetUp") private var didSetUp = false

    var body: some View {
        Group {
            if didSetUp {
                MainTabs()
            } else {
                NavigationStack {
                    SetupView { didSetUp = true }
                        .routeDestinations { didSetUp = true }
                }
            }
        }
        .background(Theme.ground)
        .preferredColorScheme(.light)
    }
}

/// The system tab bar and navigation bars supply the Liquid Glass chrome.
private struct MainTabs: View {
    @State private var tab: AppTab = .today
    @State private var todayPath: [Route] = []
    @State private var workoutPath: [Route] = []

    var body: some View {
        TabView(selection: $tab) {
            Tab(AppTab.today.rawValue, systemImage: AppTab.today.symbol, value: AppTab.today) {
                NavigationStack(path: $todayPath) {
                    TodayView { tab = $0 }
                        .routeDestinations { todayPath.removeAll() }
                }
            }
            Tab(AppTab.trends.rawValue, systemImage: AppTab.trends.symbol, value: AppTab.trends) {
                NavigationStack { TrendsView() }
            }
            Tab(AppTab.workout.rawValue, systemImage: AppTab.workout.symbol, value: AppTab.workout) {
                NavigationStack(path: $workoutPath) {
                    WorkoutView()
                        .routeDestinations { workoutPath.removeAll() }
                }
            }
            Tab(AppTab.body.rawValue, systemImage: AppTab.body.symbol, value: AppTab.body) {
                NavigationStack { BodyView() }
            }
        }
        .tint(Theme.ink)
        #if os(iOS)
        .tabBarMinimizeBehavior(.onScrollDown)
        #endif
    }
}

private extension View {
    func routeDestinations(onSetupDone: @escaping () -> Void) -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .settings: SettingsView().hidesTabBar()
            case .profile: ProfileView().hidesTabBar()
            case .integrations: IntegrationsView().hidesTabBar()
            case .hevy: HevyView().hidesTabBar()
            case .renpho: RenphoView().hidesTabBar()
            case .dexa: DexaView().hidesTabBar()
            case .setup: SetupView(onContinue: onSetupDone).hidesTabBar()
            case .plan(let liftID): PlanView(liftID: liftID)
            }
        }
    }
}

private extension View {
    /// Settings and its children take the whole screen.
    @ViewBuilder
    func hidesTabBar() -> some View {
        #if os(iOS)
        self.toolbarVisibility(.hidden, for: .tabBar)
        #else
        self
        #endif
    }
}

#Preview {
    ContentView()
}
