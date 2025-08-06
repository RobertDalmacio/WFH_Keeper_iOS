import Foundation
import ActivityKit
import WidgetKit

/// Attributes for the Pomodoro timer Live Activity
struct PomodoroTimerAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var remainingTime: TimeInterval
        var isActive: Bool
        var isPaused: Bool
        var phaseStartTime: Date
    }
    
    var timerType: String // "Work" or "Break"
    var currentCycle: Int
    var totalCycles: Int
}


/// Manages Live Activities for Pomodoro timer sessions
/// Provides real-time timer updates on the Lock Screen and Dynamic Island
class LiveActivityManager {
    static let shared = LiveActivityManager()
    
    private var currentActivity: Activity<PomodoroTimerAttributes>?
    
    private init() {}
    
    /// Starts a new Live Activity for the timer session
    func startTimerActivity(remainingTime: TimeInterval, isWorkPhase: Bool, cycle: Int, totalCycles: Int) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            print("Live Activities are not enabled")
            return
        }
        
        let attributes = PomodoroTimerAttributes(
            timerType: isWorkPhase ? "Work" : "Break",
            currentCycle: cycle,
            totalCycles: totalCycles
        )
        
        let state = PomodoroTimerAttributes.ContentState(
            remainingTime: remainingTime,
            isActive: true,
            isPaused: false,
            phaseStartTime: Date()
        )
        
        let content = ActivityContent(state: state, staleDate: nil)
        
        do {
            currentActivity = try Activity.request(attributes: attributes, content: content)
        } catch {
            print("Failed to start Live Activity: \(error)")
        }
    }
    
    /// Updates the current Live Activity with new timer state
    func updateTimerActivity(remainingTime: TimeInterval, isWorkPhase: Bool, cycle: Int, totalCycles: Int) {
        guard let activity = currentActivity else { return }
        
        let updatedState = PomodoroTimerAttributes.ContentState(
            remainingTime: remainingTime,
            isActive: true,
            isPaused: false,
            phaseStartTime: Date()
        )
        
        let content = ActivityContent(state: updatedState, staleDate: nil)
        
        Task {
            await activity.update(content)
        }
    }
    
    /// Pauses the Live Activity
    func pauseTimerActivity(remainingTime: TimeInterval, isWorkPhase: Bool, cycle: Int, totalCycles: Int) {
        guard let activity = currentActivity else { return }
        
        let pausedState = PomodoroTimerAttributes.ContentState(
            remainingTime: remainingTime,
            isActive: true,
            isPaused: true,
            phaseStartTime: Date()
        )
        
        let content = ActivityContent(state: pausedState, staleDate: nil)
        
        Task {
            await activity.update(content)
        }
    }
    
    /// Resumes the Live Activity from paused state
    func resumeTimerActivity(remainingTime: TimeInterval, isWorkPhase: Bool, cycle: Int, totalCycles: Int) {
        guard let activity = currentActivity else { return }
        
        let resumedState = PomodoroTimerAttributes.ContentState(
            remainingTime: remainingTime,
            isActive: true,
            isPaused: false,
            phaseStartTime: Date()
        )
        
        let content = ActivityContent(state: resumedState, staleDate: nil)
        
        Task {
            await activity.update(content)
        }
    }
    
    /// Ends the current Live Activity
    func endTimerActivity() {
        guard let activity = currentActivity else { return }
        
        let finalState = PomodoroTimerAttributes.ContentState(
            remainingTime: 0,
            isActive: false,
            isPaused: false,
            phaseStartTime: Date()
        )
        
        let finalContent = ActivityContent(state: finalState, staleDate: nil)
        
        Task {
            await activity.end(finalContent, dismissalPolicy: .immediate)
        }
        
        currentActivity = nil
    }
    
    /// Checks if Live Activities are available on the device
    func areActivitiesSupported() -> Bool {
        return ActivityAuthorizationInfo().areActivitiesEnabled
    }
}

