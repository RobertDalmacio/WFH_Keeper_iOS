import Foundation
import CoreData
import Combine
import WidgetKit

// MARK: - Notification Names for Widget Communication
extension Notification.Name {
    static let refreshWidgetData = Notification.Name("refreshWidgetData")
}

enum EventFilter: String, CaseIterable {
    case all = "All"
    case today = "Today"
    case week = "Week"
    
    var displayName: String {
        return self.rawValue
    }
}

/// Manages event data operations including creation, updates, deletion, and filtering
/// Handles Core Data persistence and widget synchronization for calendar events
class EventService: ObservableObject {
    @Published var events: [Event] = []
    @Published var todayEvents: [Event] = []
    @Published var nextEvent: Event?
    @Published var selectedFilter: EventFilter = .all
    
    private let coreDataStack: CoreDataStack
    private var cancellables = Set<AnyCancellable>()
    
    init(coreDataStack: CoreDataStack) {
        self.coreDataStack = coreDataStack
        
        // Load events immediately
        loadEvents()
        
        // Force widget update after short delay to ensure everything is ready
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.loadEvents() // Reload to ensure we have latest data
            self.updateDerivedData()
        }
        
        // Also set up a periodic refresh to catch any missed updates
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            self.loadEvents()
            self.updateDerivedData()
        }
        
        // Auto-refresh events every minute to update "next event"
        Timer.publish(every: 60, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.updateDerivedData()
            }
            .store(in: &cancellables)
        
        // Listen for widget refresh requests
        NotificationCenter.default.publisher(for: .refreshWidgetData)
            .sink { [weak self] _ in
                self?.loadEvents()
                self?.updateDerivedData()
            }
            .store(in: &cancellables)
    }
    
    func loadEvents() {
        let context = coreDataStack.persistentContainer.viewContext
        let request: NSFetchRequest<Event> = Event.fetchRequest()
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Event.startTime, ascending: true)]
        
        do {
            events = try context.fetch(request)
            updateDerivedData()
            
            // Force widget update immediately
            let now = Date()
            let upcomingEvents = events.compactMap { event -> (title: String, startTime: Date, endTime: Date, location: String?)? in
                guard let startTime = event.startTime,
                      let endTime = event.endTime,
                      let title = event.title,
                      Calendar.current.isDateInToday(startTime) && startTime > now else {
                    return nil
                }
                return (title: title, startTime: startTime, endTime: endTime, location: event.location)
            }
            
            SharedDataManager.shared.updateUpcomingEvents(upcomingEvents)
        } catch {
            print("Failed to load events: \(error)")
        }
    }
    
    /// Creates a new event with validation for time conflicts and data integrity
    /// - Parameters:
    ///   - title: Event title (required)
    ///   - startTime: Start date and time
    ///   - endTime: End date and time (must be after startTime)
    ///   - location: Event location (optional)
    /// - Returns: true if event was created successfully, false if validation failed
    func createEvent(title: String, startTime: Date, endTime: Date, location: String) -> Bool {
        // Validate time logic
        guard endTime > startTime else { 
            return false 
        }
        
        // Check for conflicts
        if hasConflict(startTime: startTime, endTime: endTime) {
            return false
        }
        
        let context = coreDataStack.persistentContainer.viewContext
        let event = Event(context: context)
        event.id = UUID()
        event.title = title
        event.startTime = startTime
        event.endTime = endTime
        event.location = location
        event.createdAt = Date()
        
        do {
            try context.save()
            loadEvents() // Refresh list
            
            // Force immediate widget update
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.updateDerivedData()
            }
            
            return true
        } catch {
            return false
        }
    }
    
    /// Updates an existing event with new details and validates for conflicts
    /// - Parameters:
    ///   - event: The event to update
    ///   - title: New event title
    ///   - startTime: New start time
    ///   - endTime: New end time (must be after startTime)
    ///   - location: New location
    /// - Returns: true if update was successful, false if validation failed
    func updateEvent(_ event: Event, title: String, startTime: Date, endTime: Date, location: String) -> Bool {
        guard endTime > startTime else { return false }
        
        // Check conflicts excluding current event
        if hasConflict(startTime: startTime, endTime: endTime, excluding: event) {
            return false
        }
        
        event.title = title
        event.startTime = startTime
        event.endTime = endTime
        event.location = location
        
        do {
            try coreDataStack.persistentContainer.viewContext.save()
            loadEvents()
            
            // Force immediate widget update
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.updateDerivedData()
            }
            
            return true
        } catch {
            return false
        }
    }
    
    /// Deletes an event from Core Data and updates widget data
    /// - Parameter event: The event to delete
    func deleteEvent(_ event: Event) {
        let context = coreDataStack.persistentContainer.viewContext
        context.delete(event)
        
        do {
            try context.save()
            loadEvents()
            
            // Force immediate widget update
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.updateDerivedData()
            }
            
        } catch {
            // Handle error silently
        }
    }
    
    func getFilteredEvents() -> [Event] {
        switch selectedFilter {
        case .all:
            return events
        case .today:
            return events.filter { Calendar.current.isDateInToday($0.startTime!) }
        case .week:
            return getThisWeekEvents()
        }
    }
    
    func getEventsGroupedByDate() -> [(String, [Event])] {
        let filtered = getFilteredEvents()
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE MMMM d, yyyy"
        
        let grouped = Dictionary(grouping: filtered) { event in
            calendar.startOfDay(for: event.startTime!)
        }
        
        return grouped.sorted { $0.key < $1.key }.map { (date, events) in
            let dateString = formatter.string(from: date)
            let sortedEvents = events.sorted { $0.startTime! < $1.startTime! }
            return (dateString, sortedEvents)
        }
    }
    
    private func getThisWeekEvents() -> [Event] {
        let calendar = Calendar.current
        let today = Date()
        
        guard let weekInterval = calendar.dateInterval(of: .weekOfYear, for: today) else {
            return []
        }
        
        return events.filter { event in
            weekInterval.contains(event.startTime!)
        }
    }
    
    private func updateDerivedData() {
        // Update today's events
        todayEvents = events.filter { Calendar.current.isDateInToday($0.startTime!) }
        
        // Update next event
        let now = Date()
        nextEvent = events.first { $0.startTime! > now }
        
        // Update widget with upcoming events (next few events, not just today's)
        let upcomingEvents = Array(events.compactMap { event -> (title: String, startTime: Date, endTime: Date, location: String?)? in
            guard let startTime = event.startTime,
                  let endTime = event.endTime,
                  let title = event.title,
                  startTime > now else {
                return nil
            }
            return (title: title, startTime: startTime, endTime: endTime, location: event.location)
        }.prefix(5)) // Limit to next 5 upcoming events
        
        SharedDataManager.shared.updateUpcomingEvents(upcomingEvents)
    }
    
    private func hasConflict(startTime: Date, endTime: Date, excluding: Event? = nil) -> Bool {
        return events.contains { event in
            if let excluding = excluding, event == excluding {
                return false
            }
            
            // Check for overlap
            return startTime < event.endTime! && endTime > event.startTime!
        }
    }
    
    // Force widget update - for manual sync
    func forceWidgetUpdate() {
        loadEvents() // Reload from database
        updateDerivedData() // Update widget with latest data
        
        // Also force widget timeline refresh
        WidgetCenter.shared.reloadAllTimelines()
    }
}