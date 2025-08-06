import SwiftUI
import UserNotifications
import WidgetKit
import UIKit


@main
struct WFH_Keeper_iOSApp: App {
    @StateObject private var notificationDelegate = NotificationDelegate()
    @StateObject private var pomodoroSettings = PomodoroSettings()
    @StateObject private var timerService: TimerService
    @StateObject private var eventService: EventService
    
    let coreDataStack: CoreDataStack
    
    init() {
        let coreDataStack = CoreDataStack()
        self.coreDataStack = coreDataStack
        self._timerService = StateObject(wrappedValue: TimerService(coreDataStack: coreDataStack))
        self._eventService = StateObject(wrappedValue: EventService(coreDataStack: coreDataStack))
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, coreDataStack.persistentContainer.viewContext)
                .environmentObject(coreDataStack)
                .environmentObject(pomodoroSettings)
                .environmentObject(timerService)
                .environmentObject(eventService)
                .onAppear {
                    UNUserNotificationCenter.current().delegate = notificationDelegate
                    
                    // Force immediate widget update after a short delay to ensure EventService is ready
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        NotificationCenter.default.post(name: .refreshWidgetData, object: nil)
                    }
                }
                .onOpenURL { url in
                    handleURL(url)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                    // Force widget sync when app becomes active
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        NotificationCenter.default.post(name: .refreshWidgetData, object: nil)
                    }
                }
        }
    }
    
    private func handleURL(_ url: URL) {        
        if url.scheme?.lowercased() == "wfhkeeper" {
            NotificationCenter.default.post(name: .refreshWidgetData, object: nil)
            
            // Also force widget refresh after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                WidgetKit.WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }
}

class NotificationDelegate: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let actionIdentifier = response.actionIdentifier
        
        switch actionIdentifier {
        case "PAUSE_ACTION":
            NotificationCenter.default.post(name: .pauseTimer, object: nil)
        case "SKIP_ACTION":
            NotificationCenter.default.post(name: .skipPhase, object: nil)
        case "STOP_ACTION":
            NotificationCenter.default.post(name: .stopTimer, object: nil)
        default:
            break
        }
        
        completionHandler()
    }
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // Show notifications in all contexts: foreground, background, and lock screen
        // Use all available presentation options for maximum visibility
        if #available(iOS 14.0, *) {
            completionHandler([.banner, .sound, .badge, .list])
        } else {
            completionHandler([.alert, .sound, .badge])
        }
    }
}
