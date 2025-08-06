import SwiftUI

struct EventsView: View {
    @EnvironmentObject var coreDataStack: CoreDataStack
    @EnvironmentObject var eventService: EventService
    
    @State private var eventName = ""
    @State private var eventLocation = ""
    @State private var selectedDate = Date()
    @State private var startTime = Date()
    @State private var endTime = Date().addingTimeInterval(3600)
    @State private var editingEvent: Event?
    @State private var showingEventSavedAlert = false
    @State private var showingDeleteConfirmation = false
    @State private var eventToDelete: Event?
    @State private var showingErrorAlert = false
    @State private var errorMessage = ""
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    EventFormCard()
                    EventFilterButtons()
                    EventsListView()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .navigationBarHidden(true)
        }
        .onAppear {
            eventService.loadEvents()
        }
        .alert("Delete Event", isPresented: $showingDeleteConfirmation) {
            Button("Delete", role: .destructive) {
                if let event = eventToDelete {
                    eventService.deleteEvent(event)
                    eventToDelete = nil
                    
                    // Force widget sync after deletion
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        eventService.forceWidgetUpdate()
                    }
                }
            }
            Button("Cancel", role: .cancel) {
                eventToDelete = nil
            }
        } message: {
            Text("Are you sure you want to delete this event? This action cannot be undone.")
        }
        .alert("Event Saved", isPresented: $showingEventSavedAlert) {
            Button("OK") { }
        } message: {
            Text(editingEvent != nil ? "Event has been successfully updated!" : "Event has been successfully created!")
        }
        .alert("Error", isPresented: $showingErrorAlert) {
            Button("OK") { }
        } message: {
            Text(errorMessage)
        }
    }
    
    @ViewBuilder
    private func EventFormCard() -> some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(spacing: 16) {
                TextField("Event Name", text: $eventName)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                
                TextField("Location", text: $eventLocation)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                
                DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
                    .datePickerStyle(CompactDatePickerStyle())
                
                DatePicker("Start Time", selection: $startTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(CompactDatePickerStyle())
                
                DatePicker("End Time", selection: $endTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(CompactDatePickerStyle())
            }
            
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    if editingEvent != nil {
                        Button("Cancel") {
                            clearForm()
                        }
                        .font(.headline)
                        .foregroundColor(.blue)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.systemGray5))
                        .cornerRadius(12)
                    }
                    
                    Button(editingEvent != nil ? "Update Event" : "Save Event") {
                        saveEvent()
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .cornerRadius(12)
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemGray6))
        )
    }
    
    @ViewBuilder
    private func EventFilterButtons() -> some View {
        HStack(spacing: 0) {
            ForEach(Array(EventFilter.allCases.enumerated()), id: \.offset) { index, filter in
                Button(filter.displayName) {
                    eventService.selectedFilter = filter
                }
                .font(.headline)
                .foregroundColor(eventService.selectedFilter == filter ? .white : .blue)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    eventService.selectedFilter == filter ? Color.blue : Color.clear
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.blue, lineWidth: 1)
                )
                .clipShape(
                    RoundedRectangle(cornerRadius: 20)
                )
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemGray6))
        )
    }
    
    @ViewBuilder
    private func EventsListView() -> some View {
        let groupedEvents = eventService.getEventsGroupedByDate()
        
        VStack(alignment: .leading, spacing: 20) {
            if groupedEvents.isEmpty {
                Text("No events for \(eventService.selectedFilter.displayName.lowercased())")
                    .foregroundColor(.secondary)
                    .padding()
            } else {
                ForEach(groupedEvents, id: \.0) { (dateString, events) in
                    VStack(alignment: .leading, spacing: 12) {
                        Text(formatDateHeader(dateString))
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(.blue)
                            .padding(.horizontal, 4)
                        
                        ForEach(events, id: \.id) { event in
                            SimpleEventCardView(
                                event: event,
                                onEdit: {
                                    editEvent(event)
                                },
                                onDelete: {
                                    eventToDelete = event
                                    showingDeleteConfirmation = true
                                }
                            )
                        }
                    }
                }
            }
        }
    }
    
    private func formatDateHeader(_ dateString: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE MMMM d, yyyy"
        
        guard let date = formatter.date(from: dateString) else {
            return dateString
        }
        
        let displayFormatter = DateFormatter()
        displayFormatter.dateFormat = "EEEE MMMM d, yyyy"
        return displayFormatter.string(from: date)
    }
    
    private func editEvent(_ event: Event) {
        editingEvent = event
        eventName = event.title ?? ""
        eventLocation = event.location ?? ""
        
        if let startTime = event.startTime {
            self.selectedDate = startTime
            self.startTime = startTime
        }
        if let endTime = event.endTime {
            self.endTime = endTime
        }
    }
    
    private func saveEvent() {
        // Validate required fields
        guard !eventName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Event title is required."
            showingErrorAlert = true
            return
        }
        
        let calendar = Calendar.current
        var dateComponents = calendar.dateComponents([.year, .month, .day], from: selectedDate)
        let startComponents = calendar.dateComponents([.hour, .minute], from: startTime)
        let endComponents = calendar.dateComponents([.hour, .minute], from: endTime)
        
        dateComponents.hour = startComponents.hour
        dateComponents.minute = startComponents.minute
        let startDateTime = calendar.date(from: dateComponents) ?? Date()
        
        dateComponents.hour = endComponents.hour
        dateComponents.minute = endComponents.minute
        let endDateTime = calendar.date(from: dateComponents) ?? Date()
        
        // Validate end time is after start time
        guard endDateTime > startDateTime else {
            errorMessage = "End time must be after start time."
            showingErrorAlert = true
            return
        }
        
        // Validate that the event is not in the past (for new events)
        if editingEvent == nil && startDateTime < Date() {
            errorMessage = "Cannot create events in the past."
            showingErrorAlert = true
            return
        }
        
        let success: Bool
        if let editingEvent = editingEvent {
            // Update existing event
            success = eventService.updateEvent(
                editingEvent,
                title: eventName.trimmingCharacters(in: .whitespacesAndNewlines),
                startTime: startDateTime,
                endTime: endDateTime,
                location: eventLocation.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        } else {
            // Create new event
            success = eventService.createEvent(
                title: eventName.trimmingCharacters(in: .whitespacesAndNewlines),
                startTime: startDateTime,
                endTime: endDateTime,
                location: eventLocation.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }
        
        if success {
            showingEventSavedAlert = true
            clearForm()
            
            // Force widget sync after successful event save
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                eventService.forceWidgetUpdate()
            }
        } else {
            errorMessage = "Failed to save event. Please try again."
            showingErrorAlert = true
        }
    }
    
    private func clearForm() {
        editingEvent = nil
        eventName = ""
        eventLocation = ""
        selectedDate = Date()
        startTime = Date()
        endTime = Date().addingTimeInterval(3600)
    }
}

struct SimpleEventCardView: View {
    let event: Event
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    private var isPastEvent: Bool {
        guard let endTime = event.endTime else { return false }
        return endTime < Date()
    }
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(event.title ?? "")
                    .font(.headline)
                    .foregroundColor(isPastEvent ? .secondary : .primary)
                
                Text(event.formatEventTime())
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                if let location = event.location, !location.isEmpty {
                    HStack {
                        Image(systemName: "location")
                            .font(.caption)
                        Text(location)
                            .font(.caption)
                    }
                    .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            HStack(spacing: 16) {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .foregroundColor(isPastEvent ? .secondary : .blue)
                        .font(.title3)
                }
                
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .foregroundColor(.red)
                        .font(.title3)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isPastEvent ? Color(.systemGray6) : Color(.systemBackground))
                .shadow(color: .black.opacity(isPastEvent ? 0.05 : 0.1), radius: 2, x: 0, y: 1)
        )
        .opacity(isPastEvent ? 0.7 : 1.0)
    }
    
}

#Preview {
    let coreDataStack = CoreDataStack.preview
    EventsView()
        .environmentObject(coreDataStack)
        .environmentObject(EventService(coreDataStack: coreDataStack))
}