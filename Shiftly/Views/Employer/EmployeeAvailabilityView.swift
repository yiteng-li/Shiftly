import SwiftUI

/// Employer-facing view to check an employee's availability before assigning shifts.
struct EmployeeAvailabilityView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @StateObject private var viewModel = AvailabilityViewModel()

    let employeeId: String
    let employeeName: String

    var body: some View {
        List {
            if viewModel.isLoading {
                Section {
                    HStack { Spacer(); LoadingView(); Spacer() }
                }
            }

            if !viewModel.recurringAvailability.isEmpty {
                Section("Weekly Schedule") {
                    ForEach(viewModel.recurringAvailability) { entry in
                        availabilityRow(entry)
                    }
                }
            }

            if !viewModel.oneOffAvailability.isEmpty {
                Section("Upcoming Changes") {
                    ForEach(viewModel.oneOffAvailability) { entry in
                        availabilityRow(entry)
                    }
                }
            }

            if viewModel.recurringAvailability.isEmpty && viewModel.oneOffAvailability.isEmpty {
                Section {
                    Text("No availability data for this employee.")
                        .foregroundColor(.secondary)
                }
            }
        }
        .navigationTitle(employeeName)
        .task {
            await viewModel.loadAvailability(employeeId: employeeId)
        }
    }

    private func availabilityRow(_ entry: Availability) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                if entry.isRecurring, let dow = entry.dayOfWeek {
                    Text(weekdayName(dow))
                        .font(.headline)
                } else if let date = entry.specificDate {
                    Text(date)
                        .font(.headline)
                }

                Spacer()

                Text(entry.type == .available ? "Available" : "Unavailable")
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(entry.type == .available ? Color.green.opacity(0.15) : Color.red.opacity(0.15))
                    .foregroundColor(entry.type == .available ? .green : .red)
                    .clipShape(Capsule())
            }

            Text("\(DateHelpers.formatShiftTime(entry.startTime)) – \(DateHelpers.formatShiftTime(entry.endTime))")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func weekdayName(_ index: Int) -> String {
        let formatter = DateFormatter()
        return formatter.weekdaySymbols[safe: index] ?? "Day \(index)"
    }
}
