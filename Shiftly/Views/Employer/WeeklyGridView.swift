import SwiftUI

struct WeeklyGridView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @StateObject private var viewModel = EmployerDashboardViewModel()
    @State private var currentWeek: Date = Date()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                weekPicker

                if viewModel.isLoading {
                    LoadingView()
                } else if let error = viewModel.error {
                    ErrorView(message: error) { awaitLoadData() }
                } else {
                    weeklyGrid
                }
            }
            .navigationTitle("Schedule")
            .task {
                awaitLoadData()
            }
        }
    }

    private var weekPicker: some View {
        HStack {
            Button { moveWeek(-1) } label: {
                Image(systemName: "chevron.left")
            }

            Spacer()

            Text(weekRangeString)
                .font(.subheadline.bold())

            Spacer()

            Button { moveWeek(1) } label: {
                Image(systemName: "chevron.right")
            }
        }
        .padding()
        .background(Color(.systemGray6))
    }

    private var weeklyGrid: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Day headers
                HStack(spacing: 0) {
                    ForEach(DateHelpers.datesInWeek(for: currentWeek), id: \.self) { date in
                        Text(dayHeaderFormatter.string(from: date))
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(isToday(date) ? Color.blue.opacity(0.1) : Color.clear)
                    }
                }

                Divider()

                // Shifts grouped by day
                let weekDays = DateHelpers.datesInWeek(for: currentWeek)
                ForEach(weekDays, id: \.self) { date in
                    let dayShifts = viewModel.shifts.filter { shift in
                        shift.date == dateString(from: date)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        if dayShifts.isEmpty {
                            Text("No shifts")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.vertical, 12)
                        } else {
                            ForEach(dayShifts) { shift in
                                shiftCell(shift)
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(isToday(date) ? Color.blue.opacity(0.03) : Color.clear)

                    Divider()
                }
            }
        }
    }

    private func shiftCell(_ shift: Shift) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(shift.title)
                    .font(.subheadline.bold())

                Text("\(DateHelpers.formatShiftTime(shift.startTime)) – \(DateHelpers.formatShiftTime(shift.endTime))")
                    .font(.caption)
                    .foregroundColor(.secondary)

                if let employeeId = shift.assignedTo {
                    // In a full app, look up employee name from cached profiles
                    Text("Assigned")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                } else {
                    Text("Unfilled")
                        .font(.caption2.bold())
                        .foregroundColor(.red)
                }
            }

            Spacer()

            statusIcon(shift.status)
        }
        .padding(8)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func statusIcon(_ status: ShiftStatus) -> some View {
        switch status {
        case .scheduled:
            return Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
        case .open:
            return Image(systemName: "circle.dashed")
                .foregroundColor(.orange)
        case .swapPending:
            return Image(systemName: "arrow.triangle.swap")
                .foregroundColor(.blue)
        case .cancelled:
            return Image(systemName: "xmark.circle.fill")
                .foregroundColor(.red)
        case .completed:
            return Image(systemName: "checkmark.circle")
                .foregroundColor(.gray)
        }
    }

    private func moveWeek(_ offset: Int) {
        currentWeek = Calendar.current.date(byAdding: .weekOfYear, value: offset, to: currentWeek)!
        awaitLoadData()
    }

    private func awaitLoadData() {
        guard let orgId = authViewModel.profile?.organizationId else { return }
        let start = DateHelpers.startOfWeek(for: currentWeek)
        let end = DateHelpers.endOfWeek(for: currentWeek)
        Task { await viewModel.loadDashboard(organizationId: orgId, weekStart: start, weekEnd: end) }
    }

    private func isToday(_ date: Date) -> Bool {
        Calendar.current.isDateInToday(date)
    }

    private func dateString(from date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withFullDate]
        return f.string(from: date)
    }

    private var weekRangeString: String {
        let start = DateHelpers.startOfWeek(for: currentWeek)
        let end = DateHelpers.endOfWeek(for: currentWeek)
        return "\(shortDateFormatter.string(from: start)) – \(shortDateFormatter.string(from: end))"
    }

    private let dayHeaderFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f
    }()

    private let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f
    }()
}
