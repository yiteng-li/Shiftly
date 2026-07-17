import SwiftUI

struct AvailabilityView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @StateObject private var viewModel = AvailabilityViewModel()
    @State private var showAddSheet = false

    var body: some View {
        NavigationStack {
            List {
                if viewModel.isLoading {
                    Section {
                        HStack { Spacer(); LoadingView(); Spacer() }
                    }
                }

                if !viewModel.recurringAvailability.isEmpty {
                    Section("Weekly Availability") {
                        ForEach(viewModel.recurringAvailability) { entry in
                            availabilityRow(entry)
                        }
                        .onDelete { indexSet in
                            for index in indexSet {
                                let entry = viewModel.recurringAvailability[index]
                                Task { await viewModel.deleteAvailability(entry.id) }
                            }
                        }
                    }
                }

                if !viewModel.oneOffAvailability.isEmpty {
                    Section("One-Off Changes") {
                        ForEach(viewModel.oneOffAvailability) { entry in
                            availabilityRow(entry)
                        }
                        .onDelete { indexSet in
                            for index in indexSet {
                                let entry = viewModel.oneOffAvailability[index]
                                Task { await viewModel.deleteAvailability(entry.id) }
                            }
                        }
                    }
                }

                if viewModel.recurringAvailability.isEmpty && viewModel.oneOffAvailability.isEmpty {
                    Section {
                        Text("No availability set yet. Tap + to add your schedule.")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Availability")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AvailabilityEditorView { entry in
                    Task {
                        await viewModel.loadAvailability(employeeId: entry.employeeId)
                    }
                }
            }
            .task {
                guard let employeeId = authViewModel.profile?.id else { return }
                await viewModel.loadAvailability(employeeId: employeeId)
            }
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

            if let note = entry.note, !note.isEmpty {
                Text(note)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .italic()
            }
        }
        .padding(.vertical, 4)
    }

    private func weekdayName(_ index: Int) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter.weekdaySymbols[safe: index] ?? "Day \(index)"
    }
}

extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
