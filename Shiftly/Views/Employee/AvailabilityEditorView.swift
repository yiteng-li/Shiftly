import SwiftUI

struct AvailabilityEditorView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @StateObject private var viewModel = AvailabilityViewModel()
    @Environment(\.dismiss) private var dismiss

    @State private var isRecurring = true
    @State private var selectedDayOfWeek = 1
    @State private var specificDate = Date()
    @State private var startTime = Date()
    @State private var endTime = Date().addingTimeInterval(28800) // +8 hours
    @State private var type: AvailabilityType = .available
    @State private var note = ""

    let onSave: (Availability) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Type") {
                    Picker("Type", selection: $type) {
                        Text("Available").tag(AvailabilityType.available)
                        Text("Unavailable").tag(AvailabilityType.unavailable)
                    }
                    .pickerStyle(.segmented)
                }

                Section("Schedule") {
                    Picker("Frequency", selection: $isRecurring) {
                        Text("Weekly").tag(true)
                        Text("One-Time").tag(false)
                    }
                    .pickerStyle(.segmented)

                    if isRecurring {
                        Picker("Day of Week", selection: $selectedDayOfWeek) {
                            Text("Monday").tag(1)
                            Text("Tuesday").tag(2)
                            Text("Wednesday").tag(3)
                            Text("Thursday").tag(4)
                            Text("Friday").tag(5)
                            Text("Saturday").tag(6)
                            Text("Sunday").tag(0)
                        }
                    } else {
                        DatePicker("Date", selection: $specificDate, displayedComponents: .date)
                    }
                }

                Section("Time") {
                    DatePicker("Start", selection: $startTime, displayedComponents: .hourAndMinute)
                    DatePicker("End", selection: $endTime, displayedComponents: .hourAndMinute)
                }

                Section("Note (optional)") {
                    TextField("e.g. Doctor's appointment", text: $note)
                }

                if let error = viewModel.error {
                    Section {
                        Text(error).foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("Add Availability")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                }
            }
        }
    }

    private func save() {
        guard let employeeId = authViewModel.profile?.id else { return }

        let timeFormatter: DateFormatter = {
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            return f
        }()

        let dateFormatter: DateFormatter = {
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd"
            return f
        }()

        Task {
            await viewModel.addAvailability(
                employeeId: employeeId,
                dayOfWeek: isRecurring ? selectedDayOfWeek : nil,
                specificDate: isRecurring ? nil : dateFormatter.string(from: specificDate),
                isRecurring: isRecurring,
                startTime: timeFormatter.string(from: startTime),
                endTime: timeFormatter.string(from: endTime),
                type: type,
                note: note.isEmpty ? nil : note
            )
            dismiss()
        }
    }
}
