import Foundation
import UserNotifications

/// Manages all user notifications for timer events, event reminders, and persistent notifications
/// Handles authorization, scheduling, updating, and cancellation of notifications
class NotificationService: ObservableObject {
    private let notificationCenter = UNUserNotificationCenter.current()
    
    init() {
        requestPermission()
    }
    
    func requestPermission() {
        notificationCenter.requestAuthorization(options: [.alert, .badge, .sound, .criticalAlert]) { granted, error in
            DispatchQueue.main.async {
                if granted {
                    // Check specific notification settings
                    UNUserNotificationCenter.current().getNotificationSettings { settings in
                    }
                } else {
                }
            }
        }
    }
    
    func sendTimerStartedNotification(remainingTime: TimeInterval, isWorkPhase: Bool, cycle: Int, totalCycles: Int) {
        
        let content = UNMutableNotificationContent()
        
        let minutes = Int(remainingTime) / 60
        let seconds = Int(remainingTime) % 60
        let timeString = String(format: "%02d:%02d", minutes, seconds)
        
        if isWorkPhase {
            content.title = "Timer Started"
            content.body = "Work session active - \(timeString) remaining (Cycle \(cycle)/\(totalCycles))"
        } else {
            content.title = "Break Started"
            content.body = "Break time active - \(timeString) remaining (Cycle \(cycle)/\(totalCycles))"
        }
        
        content.sound = UNNotificationSound.default
        content.interruptionLevel = .active
        content.relevanceScore = 1.0
        
        let pauseAction = UNNotificationAction(identifier: "PAUSE_ACTION", title: "Pause", options: [])
        let skipAction = UNNotificationAction(identifier: "SKIP_ACTION", title: "Skip", options: [])
        let stopAction = UNNotificationAction(identifier: "STOP_ACTION", title: "Stop", options: [.destructive])
        
        let category = UNNotificationCategory(
            identifier: "TIMER_CATEGORY",
            actions: [pauseAction, skipAction, stopAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        
        notificationCenter.setNotificationCategories([category])
        content.categoryIdentifier = "TIMER_CATEGORY"
        
        // Send immediately
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(identifier: "timer_started", content: content, trigger: trigger)
        
        notificationCenter.add(request) { error in
            if let error = error {
            } else {
            }
        }
    }
    
    func updatePersistentTimerNotification(remainingTime: TimeInterval, isWorkPhase: Bool, cycle: Int, totalCycles: Int, isPaused: Bool) {
        
        // Check notification settings first
        notificationCenter.getNotificationSettings { settings in
            
            // Remove any existing persistent notifications
            self.notificationCenter.removeDeliveredNotifications(withIdentifiers: ["persistent_timer"])
            self.notificationCenter.removePendingNotificationRequests(withIdentifiers: ["persistent_timer"])
            
            let content = UNMutableNotificationContent()
            
            let minutes = Int(remainingTime) / 60
            let seconds = Int(remainingTime) % 60
            let timeString = String(format: "%02d:%02d", minutes, seconds)
            
            if isPaused {
                content.title = "Timer Paused"
                content.body = "\(timeString) remaining - Cycle \(cycle)/\(totalCycles)"
                content.subtitle = isWorkPhase ? "Work Session Paused" : "Break Paused"
            } else if isWorkPhase {
                content.title = "Work Session Active"
                content.body = "\(timeString) remaining - Cycle \(cycle)/\(totalCycles)"
                content.subtitle = "Focus Time"
            } else {
                content.title = "Break Time Active"
                content.body = "\(timeString) remaining - Cycle \(cycle)/\(totalCycles)"
                content.subtitle = "Rest Time"
            }
            
            // Settings for lock screen visibility
            content.sound = nil // Silent updates
            content.badge = NSNumber(value: 1) // Show badge
            content.interruptionLevel = .timeSensitive // Higher priority for lock screen
            content.relevanceScore = 1.0 // Maximum relevance
            
            // Add threading identifier to group notifications
            content.threadIdentifier = "pomodoro_timer"
            
            // Add action buttons that work in background
            let pauseAction = UNNotificationAction(
                identifier: "PAUSE_ACTION", 
                title: isPaused ? "Resume" : "Pause", 
                options: [] // No foreground required for background actions
            )
            let skipAction = UNNotificationAction(
                identifier: "SKIP_ACTION", 
                title: "Skip", 
                options: []
            )
            let stopAction = UNNotificationAction(
                identifier: "STOP_ACTION", 
                title: "Stop", 
                options: [.destructive]
            )
            
            let category = UNNotificationCategory(
                identifier: "TIMER_CATEGORY",
                actions: [pauseAction, skipAction, stopAction],
                intentIdentifiers: [],
                options: [.customDismissAction, .allowInCarPlay]
            )
            
            self.notificationCenter.setNotificationCategories([category])
            content.categoryIdentifier = "TIMER_CATEGORY"
            
            // Deliver immediately
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
            let request = UNNotificationRequest(identifier: "persistent_timer", content: content, trigger: trigger)
            
            self.notificationCenter.add(request) { error in
                if let error = error {
                } else {
                }
            }
        }
    }
    
    func scheduleActiveTimerNotification(remainingTime: TimeInterval, isWorkPhase: Bool, cycle: Int, totalCycles: Int) {
        
        // Cancel any existing active timer notifications first
        notificationCenter.removePendingNotificationRequests(withIdentifiers: ["active_timer"])
        
        // Schedule immediate notification to show timer in notification bar and lock screen
        let content = UNMutableNotificationContent()
        
        let minutes = Int(remainingTime) / 60
        let seconds = Int(remainingTime) % 60
        let timeString = String(format: "%02d:%02d", minutes, seconds)
        
        if isWorkPhase {
            content.title = "Work Session Active"
            content.body = "\(timeString) remaining - Cycle \(cycle)/\(totalCycles)"
            content.subtitle = "Focus Time"
        } else {
            content.title = "Break Time Active"
            content.body = "\(timeString) remaining - Cycle \(cycle)/\(totalCycles)"
            content.subtitle = "Rest Time"
        }
        
        // Add sound to make it more noticeable
        content.sound = UNNotificationSound.default
        
        // Make notification persistent on lock screen
        content.interruptionLevel = .active
        content.relevanceScore = 1.0
        
        let pauseAction = UNNotificationAction(identifier: "PAUSE_ACTION", title: "Pause", options: [])
        let skipAction = UNNotificationAction(identifier: "SKIP_ACTION", title: "Skip", options: [])
        let stopAction = UNNotificationAction(identifier: "STOP_ACTION", title: "Stop", options: [.destructive])
        
        let category = UNNotificationCategory(
            identifier: "TIMER_CATEGORY",
            actions: [pauseAction, skipAction, stopAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        
        notificationCenter.setNotificationCategories([category])
        content.categoryIdentifier = "TIMER_CATEGORY"
        
        // Use a short trigger to show the notification immediately
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(identifier: "active_timer", content: content, trigger: trigger)
        
        notificationCenter.add(request) { error in
            if let error = error {
            } else {
            }
        }
    }
    
    func schedulePhaseEndNotification(timeInterval: TimeInterval, isWorkPhase: Bool, cycle: Int, totalCycles: Int) {
        let content = UNMutableNotificationContent()
        
        if isWorkPhase {
            content.title = "Work session completed!"
            content.body = "Time for a break. Great work!"
            content.sound = UNNotificationSound.default
        } else {
            content.title = "Break time is over!"
            if cycle < totalCycles {
                content.body = "Ready to start cycle \(cycle + 1)?"
            } else {
                content.body = "Pomodoro session completed! Well done!"
            }
            content.sound = UNNotificationSound.default
        }
        
        let pauseAction = UNNotificationAction(identifier: "PAUSE_ACTION", title: "Pause", options: [])
        let skipAction = UNNotificationAction(identifier: "SKIP_ACTION", title: "Skip", options: [])
        let stopAction = UNNotificationAction(identifier: "STOP_ACTION", title: "Stop", options: [.destructive])
        
        let category = UNNotificationCategory(
            identifier: "TIMER_CATEGORY",
            actions: [pauseAction, skipAction, stopAction],
            intentIdentifiers: [],
            options: []
        )
        
        notificationCenter.setNotificationCategories([category])
        content.categoryIdentifier = "TIMER_CATEGORY"
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, timeInterval), repeats: false)
        let identifier = "phase_end_\(Date().timeIntervalSince1970)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        
        notificationCenter.add(request) { error in
            if let error = error {
            }
        }
    }
    
    func sendPhaseCompletionNotification(isWorkPhase: Bool) {
        let content = UNMutableNotificationContent()
        
        if isWorkPhase {
            content.title = "Work Phase Complete"
            content.body = "Time for a break!"
        } else {
            content.title = "Break Complete"
            content.body = "Ready to get back to work?"
        }
        
        content.sound = UNNotificationSound.default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: "phase_completion", content: content, trigger: trigger)
        
        notificationCenter.add(request) { error in
            if let error = error {
                print("Error sending phase completion notification: \(error)")
            }
        }
    }
    
    func sendSessionCompletionNotification() {
        let content = UNMutableNotificationContent()
        content.title = "Pomodoro Session Complete!"
        content.body = "Congratulations! You've completed your focus session."
        content.sound = UNNotificationSound.default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: "session_completion", content: content, trigger: trigger)
        
        notificationCenter.add(request) { error in
            if let error = error {
                print("Error sending session completion notification: \(error)")
            }
        }
    }
    
    
    func cancelAllNotifications() {
        notificationCenter.removeAllPendingNotificationRequests()
        // Don't remove all delivered notifications - we want persistent timer to stay
        notificationCenter.removeDeliveredNotifications(withIdentifiers: [
            "timer_started", "active_timer", "phase_completion", "session_completion"
        ])
    }
    
    func cancelAllNotificationsIncludingPersistent() {
        notificationCenter.removeAllPendingNotificationRequests()
        notificationCenter.removeAllDeliveredNotifications()
    }
    
    func cancelNotification(withIdentifier identifier: String) {
        notificationCenter.removePendingNotificationRequests(withIdentifiers: [identifier])
    }
    
    // Handle notification actions
    func handleNotificationAction(identifier: String) {
        switch identifier {
        case "PAUSE_ACTION":
            NotificationCenter.default.post(name: .pauseTimer, object: nil)
        case "SKIP_ACTION":
            NotificationCenter.default.post(name: .skipPhase, object: nil)
        case "STOP_ACTION":
            NotificationCenter.default.post(name: .stopTimer, object: nil)
        default:
            break
        }
    }
}

// Notification names extension
extension Notification.Name {
    static let pauseTimer = Notification.Name("pauseTimer")
    static let skipPhase = Notification.Name("skipPhase")
    static let stopTimer = Notification.Name("stopTimer")
}