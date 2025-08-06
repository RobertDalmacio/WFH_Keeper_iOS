import Foundation
import Combine
import UserNotifications
import CoreData
import WidgetKit
import ActivityKit

/// Manages Pomodoro timer sessions with work/break cycles, notifications, Live Activities, and widget synchronization
/// Handles timer state persistence, Live Activity updates, and integrates with notification system
class TimerService: ObservableObject {
    @Published var currentSession: PomodoroSession?
    @Published var remainingTime: TimeInterval = 0
    @Published var isActive: Bool = false
    @Published var isPaused: Bool = false
    @Published var currentPhase: String = "Work"
    @Published var currentCycle: Int = 1
    @Published var totalCycles: Int = 4
    
    private var timer: Timer?
    private let coreDataStack: CoreDataStack
    private let notificationService = NotificationService()
    private let sharedDataManager = SharedDataManager.shared
    private let liveActivityManager = LiveActivityManager.shared
    
    init(coreDataStack: CoreDataStack) {
        self.coreDataStack = coreDataStack
        
        
        loadActiveSession()
        setupNotificationObservers()
    }
    
    private func setupNotificationObservers() {
        NotificationCenter.default.addObserver(
            forName: .pauseTimer,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.pauseResumeSession()
        }
        
        NotificationCenter.default.addObserver(
            forName: .skipPhase,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.skipPhase()
        }
        
        NotificationCenter.default.addObserver(
            forName: .stopTimer,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.stopSession()
        }
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    /// Starts a new Pomodoro session with specified durations and repetitions
    /// - Parameters:
    ///   - workDurationSeconds: Duration of work phases in seconds
    ///   - breakDurationSeconds: Duration of break phases in seconds
    ///   - repetitions: Number of work/break cycles to complete
    func startSession(workDurationSeconds: Int, breakDurationSeconds: Int, repetitions: Int) {
        
        let context = coreDataStack.persistentContainer.viewContext
        
        let session = PomodoroSession(context: context)
        session.id = UUID()
        session.startTime = Date()
        session.workDuration = Int32(workDurationSeconds)
        session.breakDuration = Int32(breakDurationSeconds)
        session.repetitions = Int32(repetitions)
        session.currentCycle = 1
        session.isActive = true
        session.isWorkTime = true  // Always start with work phase
        session.status = "running"
        session.phaseStartTime = Date()
        session.totalPausedTime = 0
        
        
        do {
            try context.save()
            DispatchQueue.main.async {
                self.currentSession = session
                self.isActive = true
                self.isPaused = false
                self.currentCycle = 1
                self.totalCycles = repetitions
                self.currentPhase = "Work"
                
                // Calculate initial remaining time
                self.remainingTime = TimeInterval(workDurationSeconds)
                
            }
            
            // Ensure we start the timer after UI is updated
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                // Recalculate remaining time to ensure accuracy
                self.updateRemainingTime()
                
                self.startTimer()
                
                // Send immediate notification when timer starts
                self.notificationService.sendTimerStartedNotification(
                    remainingTime: self.remainingTime,
                    isWorkPhase: session.isWorkTime,
                    cycle: Int(session.currentCycle),
                    totalCycles: Int(session.repetitions)
                )
                
                // Create persistent notification
                self.notificationService.updatePersistentTimerNotification(
                    remainingTime: self.remainingTime,
                    isWorkPhase: session.isWorkTime,
                    cycle: Int(session.currentCycle),
                    totalCycles: Int(session.repetitions),
                    isPaused: false
                )
                
                // Start Live Activity
                self.liveActivityManager.startTimerActivity(
                    remainingTime: self.remainingTime,
                    isWorkPhase: session.isWorkTime,
                    cycle: Int(session.currentCycle),
                    totalCycles: Int(session.repetitions)
                )
            }
            
            scheduleNotifications()
        } catch {
            print("Failed to save session: \(error)")
        }
    }
    
    /// Toggles pause/resume state of the current timer session
    func pauseResumeSession() {
        guard let session = currentSession else { return }
        
        if session.status == "paused" {
            resumeSession()
        } else {
            pauseSession()
        }
    }
    
    private func pauseSession() {
        guard let session = currentSession else { return }
        session.status = "paused"
        session.pausedAt = Date()
        stopTimer()
        saveContext()
        
        DispatchQueue.main.async {
            self.isPaused = true
        }
        
        
        // Update persistent notification to show paused state
        notificationService.updatePersistentTimerNotification(
            remainingTime: remainingTime,
            isWorkPhase: session.isWorkTime,
            cycle: Int(session.currentCycle),
            totalCycles: Int(session.repetitions),
            isPaused: true
        )
        
        // Update Live Activity to show paused state
        liveActivityManager.pauseTimerActivity(
            remainingTime: remainingTime,
            isWorkPhase: session.isWorkTime,
            cycle: Int(session.currentCycle),
            totalCycles: Int(session.repetitions)
        )
        
        // Cancel other notifications but keep persistent one
        notificationService.cancelNotification(withIdentifier: "active_timer")
    }
    
    private func resumeSession() {
        guard let session = currentSession,
              let pausedAt = session.pausedAt else { return }
        
        let pauseDuration = Date().timeIntervalSince(pausedAt)
        session.totalPausedTime += pauseDuration
        session.status = "running"
        session.pausedAt = nil
        
        DispatchQueue.main.async {
            self.isPaused = false
        }
        
        
        // Update persistent notification to show active state
        notificationService.updatePersistentTimerNotification(
            remainingTime: remainingTime,
            isWorkPhase: session.isWorkTime,
            cycle: Int(session.currentCycle),
            totalCycles: Int(session.repetitions),
            isPaused: false
        )
        
        // Resume Live Activity
        liveActivityManager.resumeTimerActivity(
            remainingTime: remainingTime,
            isWorkPhase: session.isWorkTime,
            cycle: Int(session.currentCycle),
            totalCycles: Int(session.repetitions)
        )
        
        startTimer()
        saveContext()
        scheduleNotifications()
    }
    
    /// Skips the current phase and moves to the next work or break period
    func skipPhase() {
        guard currentSession != nil else { return }
        switchPhase()
    }
    
    /// Stops the current timer session and cleans up notifications
    func stopSession() {
        guard let session = currentSession else { return }
        session.status = "stopped"
        session.endTime = Date()
        session.isActive = false
        
        stopTimer()
        saveContext()
        
        // Cancel all notifications including persistent timer
        notificationService.cancelAllNotificationsIncludingPersistent()
        
        // End Live Activity
        liveActivityManager.endTimerActivity()
        
        DispatchQueue.main.async {
            self.currentSession = nil
            self.isActive = false
            self.isPaused = false
            self.remainingTime = 0
            self.currentCycle = 1
            self.currentPhase = "Work"
        }
    }
    
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateTimer()
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
    
    private func updateTimer() {
        guard let session = currentSession else { return }
        
        updateRemainingTime()
        
        // Update persistent notification every 60 seconds
        if Int(remainingTime) % 60 == 0 {
            notificationService.updatePersistentTimerNotification(
                remainingTime: remainingTime,
                isWorkPhase: session.isWorkTime,
                cycle: Int(session.currentCycle),
                totalCycles: Int(session.repetitions),
                isPaused: isPaused
            )
        }
        
        // Update Live Activity every second for real-time countdown
        liveActivityManager.updateTimerActivity(
            remainingTime: remainingTime,
            isWorkPhase: session.isWorkTime,
            cycle: Int(session.currentCycle),
            totalCycles: Int(session.repetitions)
        )
        
        if shouldSwitchPhase() {
            switchPhase()
        }
    }
    
    private func updateRemainingTime() {
        guard let session = currentSession else { return }
        
        let currentTime = Date()
        let phaseDuration = TimeInterval(session.isWorkTime ? session.workDuration : session.breakDuration)
        let elapsed = currentTime.timeIntervalSince(session.phaseStartTime!) - session.totalPausedTime
        let newRemainingTime = max(0, phaseDuration - elapsed)
        
        DispatchQueue.main.async {
            self.remainingTime = newRemainingTime
        }
    }
    
    private func shouldSwitchPhase() -> Bool {
        return remainingTime <= 0
    }
    
    /// Switches between work and break phases, handling cycle progression
    private func switchPhase() {
        guard let session = currentSession else { return }
        
        if session.isWorkTime {
            // Switch to break
            session.isWorkTime = false
            session.phaseStartTime = Date()
            session.totalPausedTime = 0
            
            
            DispatchQueue.main.async {
                self.currentPhase = "Break"
                // Update remaining time immediately after phase switch
                self.updateRemainingTime()
                
                // Update persistent notification immediately with correct remaining time
                self.notificationService.updatePersistentTimerNotification(
                    remainingTime: self.remainingTime,
                    isWorkPhase: false, // Now in break phase
                    cycle: Int(session.currentCycle),
                    totalCycles: Int(session.repetitions),
                    isPaused: false
                )
                
                // Update Live Activity for break phase
                self.liveActivityManager.updateTimerActivity(
                    remainingTime: self.remainingTime,
                    isWorkPhase: false,
                    cycle: Int(session.currentCycle),
                    totalCycles: Int(session.repetitions)
                )
            }
            
            
            // Send work completion notification
            notificationService.sendPhaseCompletionNotification(isWorkPhase: true)
            
        } else {
            // Switch to next work cycle or complete session
            if session.currentCycle < session.repetitions {
                session.currentCycle += 1
                session.isWorkTime = true
                session.phaseStartTime = Date()
                session.totalPausedTime = 0
                
                
                DispatchQueue.main.async {
                    self.currentCycle = Int(session.currentCycle)
                    self.currentPhase = "Work"
                    // Update remaining time immediately after phase switch
                    self.updateRemainingTime()
                        
                    // Update persistent notification immediately with correct remaining time
                    self.notificationService.updatePersistentTimerNotification(
                        remainingTime: self.remainingTime,
                        isWorkPhase: true, // Now in work phase
                        cycle: Int(session.currentCycle),
                        totalCycles: Int(session.repetitions),
                        isPaused: false
                    )
                    
                    // Update Live Activity for work phase
                    self.liveActivityManager.updateTimerActivity(
                        remainingTime: self.remainingTime,
                        isWorkPhase: true,
                        cycle: Int(session.currentCycle),
                        totalCycles: Int(session.repetitions)
                    )
                }
                
                
                // Send break completion notification
                notificationService.sendPhaseCompletionNotification(isWorkPhase: false)
                
            } else {
                // Session completed
                completeSession()
                return
            }
        }
        
        saveContext()
        
        // Ensure remaining time is updated before scheduling notifications
        updateRemainingTime()
        
        // Add a small delay to ensure UI and time calculations are complete
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.scheduleNotifications()
        }
    }
    
    private func completeSession() {
        guard let session = currentSession else { return }
        session.status = "completed"
        session.endTime = Date()
        session.isActive = false
        
        stopTimer()
        saveContext()
        
        // Cancel active timer notifications and send completion notification
        notificationService.cancelAllNotificationsIncludingPersistent()
        notificationService.sendSessionCompletionNotification()
        
        // End Live Activity with completion
        liveActivityManager.endTimerActivity()
        
        DispatchQueue.main.async {
            self.currentSession = nil
            self.isActive = false
            self.isPaused = false
            self.remainingTime = 0
            self.currentCycle = 1
            self.currentPhase = "Work"
        }
    }
    
    /// Loads and restores any active timer session from Core Data on app launch
    private func loadActiveSession() {
        let context = coreDataStack.persistentContainer.viewContext
        let request: NSFetchRequest<PomodoroSession> = PomodoroSession.fetchRequest()
        request.predicate = NSPredicate(format: "isActive == true")
        request.sortDescriptors = [NSSortDescriptor(keyPath: \PomodoroSession.startTime, ascending: false)]
        request.fetchLimit = 1
        
        do {
            let sessions = try context.fetch(request)
            if let session = sessions.first {
                DispatchQueue.main.async {
                    self.currentSession = session
                    self.isActive = true
                    self.isPaused = session.status == "paused"
                    self.currentCycle = Int(session.currentCycle)
                    self.totalCycles = Int(session.repetitions)
                    self.currentPhase = session.isWorkTime ? "Work" : "Break"
                }
                updateRemainingTime()
                
                if session.status == "running" {
                    startTimer()
                }
            }
        } catch {
            print("Failed to load active session: \(error)")
        }
    }
    
    private func scheduleNotifications() {
        guard let session = currentSession else { return }
        let remaining = remainingTime
        
        // Cancel any existing notifications
        notificationService.cancelAllNotifications()
        
        // Only schedule if there's time remaining and we're not paused
        if remaining > 0 && session.status != "paused" {
            // Schedule immediate notification to show active timer
            notificationService.scheduleActiveTimerNotification(
                remainingTime: remaining,
                isWorkPhase: session.isWorkTime,
                cycle: Int(session.currentCycle),
                totalCycles: Int(session.repetitions)
            )
            
            // Schedule phase end notification
            notificationService.schedulePhaseEndNotification(
                timeInterval: remaining,
                isWorkPhase: session.isWorkTime,
                cycle: Int(session.currentCycle),
                totalCycles: Int(session.repetitions)
            )
        }
    }
    
    private func saveContext() {
        coreDataStack.save()
    }
    
    // Helper methods for UI
    func formatTime(_ timeInterval: TimeInterval) -> String {
        let minutes = Int(timeInterval) / 60
        let seconds = Int(timeInterval) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    func isSessionPaused() -> Bool {
        return currentSession?.status == "paused"
    }
}
