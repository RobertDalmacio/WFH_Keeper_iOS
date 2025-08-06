import WidgetKit
import SwiftUI
import AppIntents

extension EventData {
    func formatEventTimeRange() -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return "\(formatter.string(from: startTime)) - \(formatter.string(from: endTime))"
    }
}


struct WFHKeeperWidget: Widget {
    let kind: String = "WFHKeeperWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            WFHKeeperWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("WFH Keeper")
        .description("Keep track of your upcoming events.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(
            date: Date(),
            upcomingEvents: [
                EventData(title: "Sample Event", startTime: Date().addingTimeInterval(3600), endTime: Date().addingTimeInterval(5400), location: "Conference Room")
            ]
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> ()) {
        let entry = SimpleEntry(
            date: Date(),
            upcomingEvents: []
        )
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        let entry = getCurrentEntry()
        
        // Refresh every 15 minutes
        let refreshInterval: TimeInterval = 15 * 60
        let nextUpdate = Date().addingTimeInterval(refreshInterval)
        
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }
    
    private func getCurrentEntry() -> SimpleEntry {
        let upcomingEvents = getUpcomingEventsFromJSON()
        
        return SimpleEntry(
            date: Date(),
            upcomingEvents: upcomingEvents
        )
    }
    
    private func getUpcomingEventsFromJSON() -> [EventData] {
        // Try App Group container first, then fallback to Documents directory
        let containerURL: URL?
        
        if let appGroupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.wfhkeeper.app") {
            containerURL = appGroupURL
        } else if let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            containerURL = documentsURL.appendingPathComponent("WFHKeeperShared")
        } else {
            return []
        }
        
        let widgetDataURL = containerURL!.appendingPathComponent("widget_data.json")
        
        guard FileManager.default.fileExists(atPath: widgetDataURL.path) else {
            return []
        }
        
        do {
            let jsonData = try Data(contentsOf: widgetDataURL)
            guard let widgetData = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
                  let eventsArray = widgetData["events"] as? [[String: Any]] else {
                return []
            }
            
            var events: [EventData] = []
            let now = Date()
            let calendar = Calendar.current
            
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
                
                // Filter: only include events that are today and in the future
                if calendar.isDateInToday(startTime) && startTime >= now {
                    events.append(EventData(title: title, startTime: startTime, endTime: endTime, location: finalLocation))
                }
            }
            
            // Sort by start time (earliest first)
            events.sort { $0.startTime < $1.startTime }
            
            return events
            
        } catch {
            return []
        }
    }
}

struct SimpleEntry: TimelineEntry {
    let date: Date
    let upcomingEvents: [EventData]
}

struct EventData {
    let title: String
    let startTime: Date
    let endTime: Date
    let location: String?
}

struct WFHKeeperWidgetEntryView: View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall:
            SmallWidgetView(entry: entry)
        case .systemMedium:
            MediumWidgetView(entry: entry)
        default:
            SmallWidgetView(entry: entry)
        }
    }
}

struct SmallWidgetView: View {
    let entry: SimpleEntry
    
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Next Event")
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                
                Spacer()
                
                Button(intent: RefreshWidgetIntent()) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.8))
                }
                .buttonStyle(.plain)
            }
            
            Spacer()
            
            if let event = entry.upcomingEvents.first {
                VStack(spacing: 4) {
                    Text(event.title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    
                    Text(event.formatEventTimeRange())
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.8))
                    
                    if let location = event.location, !location.isEmpty {
                        Text(location)
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.7))
                            .lineLimit(1)
                    }
                }
            } else {
                Text("No upcoming events")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
            }
            
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.blue)
        .containerBackground(Color.blue, for: .widget)
    }
    
}

struct MediumWidgetView: View {
    let entry: SimpleEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Text("Today's Events")
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                
                Spacer()
                
                Button(intent: RefreshWidgetIntent()) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.8))
                }
                .buttonStyle(.plain)
                
                Text(formatTodayDate())
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.7))
            }
            
            Spacer()
            
            // Events list (static - widgets don't support scrolling)
            if entry.upcomingEvents.isEmpty {
                VStack(spacing: 4) {
                    Text("No upcoming events")
                        .font(.subheadline)
                        .opacity(0.8)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(entry.upcomingEvents.prefix(4).enumerated()), id: \.offset) { index, event in
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(event.title)
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .lineLimit(1)
                                    .foregroundColor(.white)
                                
                                HStack(spacing: 4) {
                                    Text(event.formatEventTimeRange())
                                        .font(.caption2)
                                        .opacity(0.8)
                                        .foregroundColor(.white)
                                    
                                    if let location = event.location, !location.isEmpty {
                                        Text("• \(location)")
                                            .font(.caption2)
                                            .opacity(0.7)
                                            .lineLimit(1)
                                            .foregroundColor(.white)
                                    }
                                }
                            }
                            
                            Spacer()
                        }
                        
                        if index < min(3, entry.upcomingEvents.count - 1) {
                            Divider()
                                .background(Color.white.opacity(0.2))
                        }
                    }
                }
            }
            
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.blue)
        .containerBackground(Color.blue, for: .widget)
    }
    
    private func formatTodayDate() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: Date())
    }
    
}

#Preview(as: .systemSmall) {
    WFHKeeperWidget()
} timeline: {
    SimpleEntry(
        date: .now,
        upcomingEvents: [EventData(title: "Team Meeting", startTime: Date().addingTimeInterval(3600), endTime: Date().addingTimeInterval(5400), location: "Conference Room")]
    )
    SimpleEntry(
        date: .now,
        upcomingEvents: []
    )
}

#Preview(as: .systemMedium) {
    WFHKeeperWidget()
} timeline: {
    SimpleEntry(
        date: .now,
        upcomingEvents: [
            EventData(title: "Team Meeting", startTime: Date().addingTimeInterval(3600), endTime: Date().addingTimeInterval(5400), location: "Conference Room"),
            EventData(title: "Test", startTime: Date().addingTimeInterval(7200), endTime: Date().addingTimeInterval(9000), location: nil)
        ]
    )
}

// MARK: - App Intent for Widget Refresh
struct RefreshWidgetIntent: AppIntent {
    static var title: LocalizedStringResource = "Refresh Widget"
    static var description = IntentDescription("Refreshes the widget data without opening the app")
    
    func perform() async throws -> some IntentResult {
        // This will trigger a widget timeline reload
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}