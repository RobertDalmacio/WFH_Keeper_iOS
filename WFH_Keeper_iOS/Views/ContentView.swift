import SwiftUI

struct ContentView: View {
    @EnvironmentObject var coreDataStack: CoreDataStack
    @EnvironmentObject var settings: PomodoroSettings
    @State private var selectedTab: Int = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView(selectedTab: $selectedTab)
                .tabItem {
                    Image(systemName: "house.fill")
                    Text("Dashboard")
                }
                .tag(0)
            
            SettingsView()
                .tabItem {
                    Image(systemName: "gear")
                    Text("Pomodoro Timer")
                }
                .tag(1)
            
            EventsView()
                .tabItem {
                    Image(systemName: "calendar")
                    Text("Schedule Events")
                }
                .tag(2)
        }
        .accentColor(.blue)
        }
}

#Preview {
    let coreDataStack = CoreDataStack.preview
    ContentView()
        .environmentObject(coreDataStack)
        .environmentObject(PomodoroSettings())
        .environmentObject(TimerService(coreDataStack: coreDataStack))
        .environmentObject(EventService(coreDataStack: coreDataStack))
}
