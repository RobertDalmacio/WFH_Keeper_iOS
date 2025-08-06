import SwiftUI
import WidgetKit

extension Int {
    func formatDuration() -> String {
        let minutes = self / 60
        let seconds = self % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

extension Event {
    func formatEventTime() -> String {
        guard let startTime = self.startTime, let endTime = self.endTime else { return "" }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return "\(formatter.string(from: startTime)) - \(formatter.string(from: endTime))"
    }
}

struct DashboardView: View {
    @EnvironmentObject var coreDataStack: CoreDataStack
    @EnvironmentObject var settings: PomodoroSettings
    @EnvironmentObject var timerService: TimerService
    @EnvironmentObject var eventService: EventService
    @Binding var selectedTab: Int
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    TimerCardView()
                        .environmentObject(timerService)
                    
                    UpcomingEventsView(selectedTab: $selectedTab)
                        .environmentObject(eventService)
                    
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .navigationBarHidden(true)
        }
    }
}

struct TimerCardView: View {
    @EnvironmentObject var timerService: TimerService
    @EnvironmentObject var settings: PomodoroSettings
    
    var body: some View {
        VStack(spacing: 20) {
            if timerService.isActive, let session = timerService.currentSession {
                ActiveTimerView(session: session)
                    .environmentObject(timerService)
            } else {
                InactiveTimerView()
                    .environmentObject(timerService)
                    .environmentObject(settings)
            }
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.blue)
        )
        .foregroundColor(.white)
    }
}

struct ActiveTimerView: View {
    let session: PomodoroSession
    @EnvironmentObject var timerService: TimerService
    
    var body: some View {
        VStack(spacing: 16) {
            // Progress dots
            ProgressDotsView()
            
            // Work/Break phase indicators
            HStack(spacing: 40) {
                PhaseIndicatorView(
                    title: "Work",
                    time: Int(session.workDuration).formatDuration(),
                    isActive: session.isWorkTime,
                    isCurrentPhase: session.isWorkTime
                )
                
                PhaseIndicatorView(
                    title: "Break", 
                    time: Int(session.breakDuration).formatDuration(),
                    isActive: !session.isWorkTime,
                    isCurrentPhase: !session.isWorkTime
                )
            }
            
            // Remaining time display
            Text(timerService.formatTime(timerService.remainingTime))
                .font(.system(size: 36, weight: .bold, design: .monospaced))
            
            // Control buttons
            HStack(spacing: 20) {
                Button(action: { timerService.pauseResumeSession() }) {
                    Image(systemName: timerService.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.blue)
                        .frame(width: 50, height: 50)
                        .background(Color.white)
                        .clipShape(Circle())
                }
                
                Button(action: { timerService.skipPhase() }) {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.white)
                        .frame(width: 50, height: 50)
                        .background(Color.green)
                        .clipShape(Circle())
                }
                
                Button(action: { timerService.stopSession() }) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.white)
                        .frame(width: 50, height: 50)
                        .background(Color.red)
                        .clipShape(Circle())
                }
            }
        }
    }
    
}

struct InactiveTimerView: View {
    @EnvironmentObject var timerService: TimerService
    @EnvironmentObject var settings: PomodoroSettings
    
    var body: some View {
        VStack(spacing: 24) {
            HStack(spacing: 40) {
                VStack {
                    Text("Work")
                        .font(.headline)
                        .fontWeight(.bold)
                    Text(settings.workDurationSeconds.formatDuration())
                        .font(.system(size: 28, weight: .bold, design: .monospaced))
                }
                
                VStack {
                    Text("Break")
                        .font(.headline)
                        .opacity(0.7)
                    Text(settings.breakDurationSeconds.formatDuration())
                        .font(.system(size: 28, weight: .bold, design: .monospaced))
                        .opacity(0.7)
                }
            }
            
            Button("Start Focus Session") {
                timerService.startSession(
                    workDurationSeconds: settings.workDurationSeconds,
                    breakDurationSeconds: settings.breakDurationSeconds,
                    repetitions: settings.repetitions
                )
            }
            .font(.headline)
            .foregroundColor(.blue)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(Color.white)
            .cornerRadius(24)
        }
    }
    
}

struct ProgressDotsView: View {
    @EnvironmentObject var timerService: TimerService
    
    var body: some View {
        VStack(spacing: 12) {
            // Main progress dots (cycles)
            HStack(spacing: 8) {
                ForEach(1...timerService.totalCycles, id: \.self) { cycle in
                    Circle()
                        .fill(cycle <= timerService.currentCycle ? Color.white : Color.white.opacity(0.3))
                        .frame(width: 12, height: 12)
                }
            }
            
            // Phase dots showing cycle progress
            HStack(spacing: 20) {
                // Work phase dots
                HStack(spacing: 4) {
                    ForEach(1...timerService.totalCycles, id: \.self) { cycle in
                        Circle()
                            .fill(shouldFillWorkDot(cycle: cycle) ? Color.white : Color.white.opacity(0.3))
                            .frame(width: 8, height: 8)
                    }
                }
                
                // Break phase dots
                HStack(spacing: 4) {
                    ForEach(1...timerService.totalCycles, id: \.self) { cycle in
                        Circle()
                            .fill(shouldFillBreakDot(cycle: cycle) ? Color.white : Color.white.opacity(0.3))
                            .frame(width: 8, height: 8)
                    }
                }
            }
        }
    }
    
    private func shouldFillWorkDot(cycle: Int) -> Bool {
        if cycle < timerService.currentCycle {
            return true
        } else if cycle == timerService.currentCycle {
            guard let session = timerService.currentSession else { return false }
            return session.isWorkTime
        }
        return false
    }
    
    private func shouldFillBreakDot(cycle: Int) -> Bool {
        if cycle < timerService.currentCycle {
            return true
        } else if cycle == timerService.currentCycle {
            guard let session = timerService.currentSession else { return false }
            return !session.isWorkTime
        }
        return false
    }
}

struct PhaseIndicatorView: View {
    let title: String
    let time: String
    let isActive: Bool
    let isCurrentPhase: Bool
    
    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.headline)
                .fontWeight(isCurrentPhase ? .bold : .regular)
                .opacity(isCurrentPhase ? 1.0 : 0.7)
            
            Text(time)
                .font(.system(size: 20, weight: .bold, design: .monospaced))
                .opacity(isCurrentPhase ? 1.0 : 0.7)
        }
    }
}

struct UpcomingEventsView: View {
    @EnvironmentObject var eventService: EventService
    @Binding var selectedTab: Int
    
    // Filter to show only today's events that are not past due
    private var upcomingTodayEvents: [Event] {
        let now = Date()
        return eventService.todayEvents.filter { event in
            guard let startTime = event.startTime else { return false }
            return startTime > now
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Upcoming Events")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Spacer()
                
                Button(action: {
                    selectedTab = 2 // Navigate to Schedule Events tab
                }) {
                    Image(systemName: "chevron.right")
                        .foregroundColor(.blue)
                }
            }
            
            if upcomingTodayEvents.isEmpty {
                Text("No upcoming events today")
                    .foregroundColor(.secondary)
                    .padding()
            } else {
                ForEach(Array(upcomingTodayEvents.prefix(3)), id: \.id) { event in
                    EventRowView(event: event, selectedTab: $selectedTab)
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemGray6))
        )
    }
}

struct EventRowView: View {
    let event: Event
    @Binding var selectedTab: Int
    
    var body: some View {
        Button(action: {
            selectedTab = 2 // Navigate to Schedule Events tab
        }) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(event.title ?? "")
                        .font(.headline)
                        .foregroundColor(.white)
                    
                    Text(event.formatEventTime())
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.8))
                    
                    if let location = event.location, !location.isEmpty {
                        HStack {
                            Image(systemName: "location")
                                .font(.caption)
                            Text(location)
                                .font(.caption)
                        }
                        .foregroundColor(.white.opacity(0.7))
                    }
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .foregroundColor(.white.opacity(0.7))
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.blue)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
}

#Preview {
    let coreDataStack = CoreDataStack.preview
    DashboardView(selectedTab: .constant(0))
        .environmentObject(coreDataStack)
        .environmentObject(PomodoroSettings())
        .environmentObject(TimerService(coreDataStack: coreDataStack))
        .environmentObject(EventService(coreDataStack: coreDataStack))
}