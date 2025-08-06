import Foundation
import WidgetKit

/// Manages shared data between the main app and widget extension using App Group containers
/// Handles event data persistence, settings synchronization, and widget timeline updates
class SharedDataManager {
    static let shared = SharedDataManager()
    private let userDefaults = UserDefaults(suiteName: AppConstants.appGroupIdentifier)
    
    private var containerURL: URL? {
        // Try App Group container first
        if let appGroupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppConstants.appGroupIdentifier) {
            return appGroupURL
        }
        
        // Fallback to Documents directory for development
        if let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let fallbackURL = documentsURL.appendingPathComponent("WFHKeeperShared")
            
            // Create directory if it doesn't exist
            try? FileManager.default.createDirectory(at: fallbackURL, withIntermediateDirectories: true, attributes: nil)
            return fallbackURL
        }
        
        return nil
    }
    
    private var widgetDataURL: URL? {
        return containerURL?.appendingPathComponent(AppConstants.FileNames.widgetData)
    }
    
    private init() {
        // Initialize SharedDataManager
    }
    
    
    // MARK: - Upcoming Events (JSON File approach)
    
    /// Updates upcoming events data for widget consumption with JSON fallback
    /// - Parameter events: Array of event tuples containing title, start/end times, and location
    func updateUpcomingEvents(_ events: [(title: String, startTime: Date, endTime: Date, location: String?)]) {
        guard let widgetDataURL = widgetDataURL else {
            return
        }
        
        // Sort by start time and show up to 10 events for scrolling
        let sortedEvents = events.sorted { $0.startTime < $1.startTime }.prefix(AppConstants.maxEventsInWidget)
        
        // Create simple dictionary structure for JSON
        let eventsData = Array(sortedEvents).map { event in
            return [
                "title": event.title,
                "startTime": event.startTime.timeIntervalSince1970,
                "endTime": event.endTime.timeIntervalSince1970,
                "location": event.location ?? ""
            ]
        }
        
        let widgetData: [String: Any] = [
            "events": eventsData,
            "lastUpdated": Date().timeIntervalSince1970
        ]
        
        do {
            let jsonData = try JSONSerialization.data(withJSONObject: widgetData, options: .prettyPrinted)
            try jsonData.write(to: widgetDataURL)
        } catch {
            print("Failed to write widget data: \(error)")
        }
        
        // Reload widgets when events change
        WidgetCenter.shared.reloadAllTimelines()
    }
    
    func getUpcomingEvents() -> [(title: String, startTime: Date, endTime: Date, location: String?)] {
        guard let widgetDataURL = widgetDataURL else {
            return []
        }
        
        guard FileManager.default.fileExists(atPath: widgetDataURL.path) else {
            return []
        }
        
        do {
            let jsonData = try Data(contentsOf: widgetDataURL)
            guard let widgetData = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
                  let eventsArray = widgetData["events"] as? [[String: Any]] else {
                return []
            }
            
            var events: [(title: String, startTime: Date, endTime: Date, location: String?)] = []
            
            for eventDict in eventsArray {
                guard let title = eventDict["title"] as? String,
                      let startTimeInterval = eventDict["startTime"] as? TimeInterval,
                      let endTimeInterval = eventDict["endTime"] as? TimeInterval else {
                    continue
                }
                
                let startTime = Date(timeIntervalSince1970: startTimeInterval)
                let endTime = Date(timeIntervalSince1970: endTimeInterval)
                let location = eventDict["location"] as? String
                let finalLocation = (location?.isEmpty == true) ? nil : location
                
                events.append((title: title, startTime: startTime, endTime: endTime, location: finalLocation))
            }
            
            return events
            
        } catch {
            return []
        }
    }
    
}