import Foundation

class PomodoroSettings: ObservableObject {
    @Published var workDurationSeconds: Int = 1500    // seconds (25 minutes)
    @Published var breakDurationSeconds: Int = 300     // seconds (5 minutes)
    @Published var repetitions: Int = 4
    
    @Published var enableNotifications: Bool = true
    @Published var enableVibration: Bool = true
    @Published var enableSounds: Bool = true
    
    private let userDefaults = UserDefaults.standard
    
    init() {
        loadSettings()
    }
    
    func saveSettings() {
        userDefaults.set(workDurationSeconds, forKey: "workDurationSeconds")
        userDefaults.set(breakDurationSeconds, forKey: "breakDurationSeconds")
        userDefaults.set(repetitions, forKey: "repetitions")
        userDefaults.set(enableNotifications, forKey: "enableNotifications")
        userDefaults.set(enableVibration, forKey: "enableVibration")
        userDefaults.set(enableSounds, forKey: "enableSounds")
        
        // Trigger UI updates
        objectWillChange.send()
    }
    
    
    private func loadSettings() {
        workDurationSeconds = userDefaults.integer(forKey: "workDurationSeconds") != 0 ? userDefaults.integer(forKey: "workDurationSeconds") : 1500
        breakDurationSeconds = userDefaults.integer(forKey: "breakDurationSeconds") != 0 ? userDefaults.integer(forKey: "breakDurationSeconds") : 300
        repetitions = userDefaults.integer(forKey: "repetitions") != 0 ? userDefaults.integer(forKey: "repetitions") : 4
        enableNotifications = userDefaults.object(forKey: "enableNotifications") != nil ? userDefaults.bool(forKey: "enableNotifications") : true
        enableVibration = userDefaults.object(forKey: "enableVibration") != nil ? userDefaults.bool(forKey: "enableVibration") : true
        enableSounds = userDefaults.object(forKey: "enableSounds") != nil ? userDefaults.bool(forKey: "enableSounds") : true        
    }
}