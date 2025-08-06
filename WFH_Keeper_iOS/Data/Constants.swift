import Foundation

/// Application-wide constants for consistent configuration values
struct AppConstants {
    /// App Group identifier for sharing data between app and widget extension
    static let appGroupIdentifier = "group.com.wfhkeeper.app"
    
    /// Widget refresh interval in seconds (15 minutes)
    static let widgetRefreshInterval: TimeInterval = 15 * 60
    
    /// Maximum number of events to store in widget data
    static let maxEventsInWidget = 10
    
    // MARK: - File Names
    struct FileNames {
        static let widgetData = "widget_data.json"
    }
}