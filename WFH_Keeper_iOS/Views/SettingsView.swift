import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: PomodoroSettings
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    HowToUseCard()
                    TimerSettingsCard()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .navigationBarHidden(true)
        }
    }
}

struct HowToUseCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "info.circle")
                    .foregroundColor(.blue)
                    .font(.title2)
                
                Text("How to Use")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.blue)
                
                Spacer()
            }
            
            VStack(alignment: .leading, spacing: 12) {
                InstructionRow(number: "1", text: "Set your preferred work and break durations below")
                InstructionRow(number: "2", text: "Choose the number of repetitions")
                InstructionRow(number: "3", text: "Go to the Dashboard to start your Pomodoro session")
                InstructionRow(number: "4", text: "Timer will run in the background with notifications")
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemGray6))
        )
    }
}

struct InstructionRow: View {
    let number: String
    let text: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number + ".")
                .fontWeight(.medium)
                .foregroundColor(.primary)
            
            Text(text)
                .foregroundColor(.primary)
                .multilineTextAlignment(.leading)
            
            Spacer()
        }
    }
}

struct TimerSettingsCard: View {
    @EnvironmentObject var settings: PomodoroSettings
    @State private var showingWorkDurationPicker = false
    @State private var showingBreakDurationPicker = false
    @State private var tempWorkDurationSeconds = 1500  // 25 minutes in seconds
    @State private var tempBreakDurationSeconds = 300   // 5 minutes in seconds
    @State private var showingSaveAlert = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Image(systemName: "gear")
                    .foregroundColor(.blue)
                    .font(.title2)
                
                Text("Timer Settings")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.blue)
                
                Spacer()
            }
            
            VStack(spacing: 20) {
                // Work Duration
                VStack(alignment: .leading, spacing: 8) {
                    Text("Work Duration")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Button(action: { showingWorkDurationPicker = true }) {
                        HStack {
                            Text(settings.workDurationSeconds.formatDuration())
                                .font(.title3)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            Image(systemName: "clock")
                                .foregroundColor(.blue)
                        }
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color(.systemGray4), lineWidth: 1)
                        )
                    }
                }
                
                // Break Duration
                VStack(alignment: .leading, spacing: 8) {
                    Text("Break Duration")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Button(action: { showingBreakDurationPicker = true }) {
                        HStack {
                            Text(settings.breakDurationSeconds.formatDuration())
                                .font(.title3)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            Image(systemName: "clock")
                                .foregroundColor(.blue)
                        }
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color(.systemGray4), lineWidth: 1)
                        )
                    }
                }
                
                // Repetitions
                VStack(alignment: .leading, spacing: 8) {
                    Text("Repetitions")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    HStack {
                        TextField("Repetitions", value: $settings.repetitions, format: .number)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .keyboardType(.numberPad)
                    }
                }
                
                // Save Button
                Button("Save Settings") {
                    settings.saveSettings()
                    showingSaveAlert = true
                }
                .font(.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .cornerRadius(12)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemGray6))
        )
        .sheet(isPresented: $showingWorkDurationPicker) {
            DurationPickerView(
                title: "Work Duration",
                selectedSeconds: $tempWorkDurationSeconds,
                onSave: {
                    settings.workDurationSeconds = tempWorkDurationSeconds
                    settings.saveSettings()
                    showingWorkDurationPicker = false
                },
                onCancel: {
                    tempWorkDurationSeconds = settings.workDurationSeconds
                    showingWorkDurationPicker = false
                }
            )
        }
        .sheet(isPresented: $showingBreakDurationPicker) {
            DurationPickerView(
                title: "Break Duration",
                selectedSeconds: $tempBreakDurationSeconds,
                onSave: {
                    settings.breakDurationSeconds = tempBreakDurationSeconds
                    settings.saveSettings()
                    showingBreakDurationPicker = false
                },
                onCancel: {
                    tempBreakDurationSeconds = settings.breakDurationSeconds
                    showingBreakDurationPicker = false
                }
            )
        }
        .onAppear {
            tempWorkDurationSeconds = settings.workDurationSeconds
            tempBreakDurationSeconds = settings.breakDurationSeconds
        }
        .alert("Settings Saved", isPresented: $showingSaveAlert) {
            Button("OK") { }
        } message: {
            Text("Timer settings have been saved successfully!")
        }
    }
    
}

struct DurationPickerView: View {
    let title: String
    @Binding var selectedSeconds: Int  // Now binding to total seconds
    let onSave: () -> Void
    let onCancel: () -> Void
    
    @State private var minutes = 25
    @State private var seconds = 0
    
    var body: some View {
        NavigationView {
            VStack(spacing: 30) {
                Text(title)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.blue)
                
                HStack(spacing: 40) {
                    VStack {
                        Text("Minutes")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        
                        Picker("Minutes", selection: $minutes) {
                            ForEach(1...120, id: \.self) { minute in
                                Text("\(minute)").tag(minute)
                            }
                        }
                        .pickerStyle(WheelPickerStyle())
                        .frame(width: 100, height: 150)
                    }
                    
                    VStack {
                        Text("Seconds")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        
                        Picker("Seconds", selection: $seconds) {
                            ForEach(0...59, id: \.self) { second in
                                Text(String(format: "%02d", second)).tag(second)
                            }
                        }
                        .pickerStyle(WheelPickerStyle())
                        .frame(width: 100, height: 150)
                    }
                }
                
                HStack(spacing: 20) {
                    Button("Cancel") {
                        onCancel()
                    }
                    .font(.headline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(.systemGray5))
                    .cornerRadius(12)
                    
                    Button("OK") {
                        selectedSeconds = (minutes * 60) + seconds
                        onSave()
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .cornerRadius(12)
                }
                .padding(.horizontal)
                
                Spacer()
            }
            .padding()
            .navigationBarHidden(true)
        }
        .onAppear {
            minutes = selectedSeconds / 60
            seconds = selectedSeconds % 60
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(PomodoroSettings())
}