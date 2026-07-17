import SwiftUI

struct MyShiftsView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @StateObject private var viewModel = ShiftViewModel()
    @State private var currentWeek: Date = Date()
    @State private var showSwapSheet = false
    @State private var selectedShift: Shift?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                weekPicker

                if viewModel.isLoading {
                    LoadingView()
                } else if let error = viewModel.error {
                    ErrorView(message: error) {
                        awaitLoadShifts()
                    }
                } else {
                    weekGrid
                }
            }
            .navigationTitle("My Shifts")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Today") {
                        currentWeek = Date()
                        awaitLoadShifts()
                    }
                }
            }
            .sheet(item: $selectedShift) { shift in
                SwapRequestView(shift: shift)
            }
            .task {
                awaitLoadShifts()
            }
        }
    }

    private var weekPicker: some View {
        HStack {
            Button { moveWeek(by: -1) } label: {
                Image(systemName: "chevron.left")
            }

            Spacer()

            Text(weekRangeString)
                .font(.subheadline.bold())

            Spacer()

            Button { moveWeek(by: 1) } label: {
                Image(systemName: "chevron.right")
            }
        }
        .padding()
        .background(Color(.systemGray6))
    }

    private var weekGrid: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                let weekDays = DateHelpers.datesInWeek(for: currentWeek)
                ForEach(weekDays, id: \.self) { date in
                    let dayShifts = viewModel.weeklyShifts[date] ?? []
                    daySection(date: date, shifts: dayShifts)
                }
            }
            .padding()
        }
    }

    private func daySection(date: Date, shifts: [Shift]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(dayFormatter.string(from: date))
                .font(.headline)

            if shifts.isEmpty {
                Text("No shifts")
                    .foregroundColor(.secondary)
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 8)
            } else {
                ForEach(shifts) { shift in
                    ShiftRow(shift: shift, employeeName: nil)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if shift.status == .scheduled {
                                selectedShift = shift
                            }
                        }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func moveWeek(by offset: Int) {
        currentWeek = Calendar.current.date(byAdding: .weekOfYear, value: offset, to: currentWeek)!
        awaitLoadShifts()
    }

    private func awaitLoadShifts() {
        guard let employeeId = authViewModel.profile?.id else { return }
        Task { await viewModel.loadMyShifts(employeeId: employeeId) }
    }

    private var weekRangeString: String {
        let start = DateHelpers.startOfWeek(for: currentWeek)
        let end = DateHelpers.endOfWeek(for: currentWeek)
        return "\(shortDateFormatter.string(from: start)) – \(shortDateFormatter.string(from: end))"
    }

    private let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMM d"
        return f
    }()

    private let shortDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f
    }()
}

struct SwapRequestView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @StateObject private var swapViewModel = SwapViewModel()
    @Environment(\.dismiss) private var dismiss

    let shift: Shift

    var body: some View {
        NavigationStack {
            Form {
                Section("Shift") {
                    Text(shift.title)
                    Text("\(shift.date) • \(DateHelpers.formatShiftTime(shift.startTime)) – \(DateHelpers.formatShiftTime(shift.endTime))")
                }

                Section("Swap Options") {
                    Button("Offer to anyone") {
                        Task {
                            await swapViewModel.requestSwap(shiftId: shift.id, targetEmployeeId: nil)
                            dismiss()
                        }
                    }

                    Button("Choose a coworker") {
                        // TODO: Present coworker picker
                    }
                }

                if let error = swapViewModel.error {
                    Section {
                        Text(error)
                            .foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("Request Swap")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
