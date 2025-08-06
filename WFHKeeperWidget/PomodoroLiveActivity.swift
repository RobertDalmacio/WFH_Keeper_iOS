import ActivityKit
import WidgetKit
import SwiftUI

extension Notification.Name {
    static let pauseTimer = Notification.Name("pauseTimer")
    static let skipPhase = Notification.Name("skipPhase")
    static let stopTimer = Notification.Name("stopTimer")
}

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

struct PomodoroLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PomodoroTimerAttributes.self) { context in
            // Lock screen/banner UI goes here
            PomodoroActivityView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded UI goes here
                DynamicIslandExpandedRegion(.leading) {
                    HStack {
                        Image(systemName: context.state.isPaused ? "pause.circle.fill" : "timer")
                            .foregroundColor(.blue)
                        Text(context.attributes.timerType)
                            .font(.caption)
                            .fontWeight(.semibold)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("Cycle \(context.attributes.currentCycle)/\(context.attributes.totalCycles)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(formatTime(context.state.remainingTime))
                        .font(.title2)
                        .fontWeight(.bold)
                        .monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Button(intent: PauseTimerIntent()) {
                            Image(systemName: context.state.isPaused ? "play.fill" : "pause.fill")
                                .foregroundColor(.blue)
                        }
                        .buttonStyle(.plain)
                        
                        Spacer()
                        
                        Button(intent: SkipPhaseIntent()) {
                            Image(systemName: "forward.fill")
                                .foregroundColor(.orange)
                        }
                        .buttonStyle(.plain)
                        
                        Spacer()
                        
                        Button(intent: StopTimerIntent()) {
                            Image(systemName: "stop.fill")
                                .foregroundColor(.red)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal)
                }
            } compactLeading: {
                Image(systemName: context.state.isPaused ? "pause.circle.fill" : "timer")
                    .foregroundColor(.blue)
            } compactTrailing: {
                Text(formatTime(context.state.remainingTime))
                    .font(.caption2)
                    .fontWeight(.bold)
                    .monospacedDigit()
            } minimal: {
                Image(systemName: context.state.isPaused ? "pause.circle.fill" : "timer")
                    .foregroundColor(.blue)
            }
        }
    }
}

struct PomodoroActivityView: View {
    let context: ActivityViewContext<PomodoroTimerAttributes>
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: context.state.isPaused ? "pause.circle.fill" : "timer")
                        .foregroundColor(.blue)
                    Text(context.attributes.timerType)
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    Text("Cycle \(context.attributes.currentCycle)/\(context.attributes.totalCycles)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Text(formatTime(context.state.remainingTime))
                    .font(.title)
                    .fontWeight(.bold)
                    .monospacedDigit()
                    .foregroundColor(context.attributes.timerType == "Work" ? .blue : .green)
                
                if context.state.isPaused {
                    Text("Paused")
                        .font(.caption)
                        .foregroundColor(.orange)
                }
            }
            
            Spacer()
            
            VStack(spacing: 8) {
                Button(intent: PauseTimerIntent()) {
                    Image(systemName: context.state.isPaused ? "play.circle.fill" : "pause.circle.fill")
                        .font(.title2)
                        .foregroundColor(.blue)
                }
                .buttonStyle(.plain)
                
                Button(intent: SkipPhaseIntent()) {
                    Image(systemName: "forward.circle.fill")
                        .font(.title2)
                        .foregroundColor(.orange)
                }
                .buttonStyle(.plain)
                
                Button(intent: StopTimerIntent()) {
                    Image(systemName: "stop.circle.fill")
                        .font(.title2)
                        .foregroundColor(.red)
                }
                .buttonStyle(.plain)
            }
        }
        .padding()
        .background(Color(.systemBackground))
    }
}

// Helper function to format time
private func formatTime(_ timeInterval: TimeInterval) -> String {
    let minutes = Int(timeInterval) / 60
    let seconds = Int(timeInterval) % 60
    return String(format: "%02d:%02d", minutes, seconds)
}

// App Intents for Live Activity interactions
import AppIntents

struct PauseTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Pause Timer"
    
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .pauseTimer, object: nil)
        return .result()
    }
}

struct SkipPhaseIntent: AppIntent {
    static var title: LocalizedStringResource = "Skip Phase"
    
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .skipPhase, object: nil)
        return .result()
    }
}

struct StopTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Stop Timer"
    
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .stopTimer, object: nil)
        return .result()
    }
}

