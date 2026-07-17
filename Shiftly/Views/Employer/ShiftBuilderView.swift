import SwiftUI

struct ShiftBuilderView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @StateObject private var viewModel = EmployerDashboardViewModel()

    @State private var title = ""
    @State private var date = Date()
    @State private var startTime = Date()
    @State private var endTime = Date().addingTimeInterval(28800)
    @State private var selectedLocationId: String?
    @State private var selectedEmployeeId: String?
    @State private var showSuccess = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Shift Details") {
                    TextField("Role / Position", text: $title)

                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    DatePicker("Start Time", selection: $startTime, displayedComponents: .hourAndMinute)
                    DatePicker("End Time", selection: $endTime, displayedComponents: .hourAndMinute)
                }

                Section("Location") {
                    Picker("Location", selection: $selectedLocationId) {
                        Text("None").tag(String?.none)
                        ForEach(viewModel.locations) { location in
                            Text(location.name).tag(location.id as String?)
                        }
                    }
                }

                Section("Assignment") {
                    Picker("Assign To", selection: $selectedEmployeeId) {
                        Text("Leave Open").tag(String?.none)
                        ForEach(viewModel.employees) { employee in
                            Text(employee.fullName).tag(employee.id as String?)
                        }
                    }
                }

                // Availability conflict warning (simplified placeholder)
                if let employeeId = selectedEmployeeId,
                   let _ = employeeConflict(for: employeeId) {
                    Section {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text("This employee has unavailability on the selected date.")
                                .font(.caption)
                        }
                    }
                }

                Button("Create Shift") {
                    createShift()
                }
                .buttonStyle(.borderedProminent)
                .disabled(title.isEmpty)

                if let error = viewModel.error {
                    Section {
                        Text(error).foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("New Shift")
            .task {
                await loadData()
            }
            .alert("Shift Created", isPresented: $showSuccess) {
                Button("OK") { resetForm() }
            }
        }
    }

    private func loadData() async {
        guard let orgId = authViewModel.profile?.organizationId else { return }

        let weekStart = DateHelpers.startOfWeek(for: Date())
        let weekEnd = DateHelpers.endOfWeek(for: Date())

        await viewModel.loadDashboard(organizationId: orgId, weekStart: weekStart, weekEnd: weekEnd)
    }

    private func createShift() {
        guard let orgId = authViewModel.profile?.organizationId,
              let employerId = authViewModel.profile?.id
        else { return }

        let dateFormatter: DateFormatter = {
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd"
            return f
        }()

        let timeFormatter: DateFormatter = {
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            return f
        }()

        Task {
            await viewModel.createShift(
                organizationId: orgId,
                locationId: selectedLocationId,
                title: title,
                date: dateFormatter.string(from: date),
                startTime: timeFormatter.string(from: startTime),
                endTime: timeFormatter.string(from: endTime),
                assignedTo: selectedEmployeeId,
                createdBy: employerId
            )
            showSuccess = true
        }
    }

    private func resetForm() {
        title = ""
        date = Date()
        startTime = Date()
        endTime = Date().addingTimeInterval(28800)
        selectedLocationId = nil
        selectedEmployeeId = nil
    }

    private func employeeConflict(for employeeId: String) -> Bool {
        // Placeholder — full conflict checking requires availability queries
        false
    }
}
