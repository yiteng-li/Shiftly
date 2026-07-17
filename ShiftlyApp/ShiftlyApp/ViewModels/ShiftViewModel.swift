import Combine
import Foundation

@MainActor
class ShiftViewModel: ObservableObject {
    @Published var shifts: [Shift] = []
    @Published var weeklyShifts: [Date: [Shift]] = [:]
    @Published var isLoading = false
    @Published var error: String?

    private let shiftService = ShiftService.shared

    func loadMyShifts(employeeId: String) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            shifts = try await shiftService.fetchShifts(for: employeeId)
            buildWeeklyIndex()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func loadAllShifts(organizationId: String, weekStart: Date, weekEnd: Date) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.formatOptions = [.withFullDate]

        do {
            shifts = try await shiftService.fetchAllShifts(
                organizationId: organizationId,
                from: dateFormatter.string(from: weekStart),
                to: dateFormatter.string(from: weekEnd)
            )
            buildWeeklyIndex()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func createShift(
        organizationId: String,
        locationId: String?,
        title: String,
        date: String,
        startTime: String,
        endTime: String,
        assignedTo: String?,
        createdBy: String
    ) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            let shift = try await shiftService.createShift(
                organizationId: organizationId,
                locationId: locationId,
                title: title,
                date: date,
                startTime: startTime,
                endTime: endTime,
                assignedTo: assignedTo,
                createdBy: createdBy
            )
            shifts.append(shift)
            buildWeeklyIndex()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func deleteShift(_ shiftId: String) async {
        do {
            try await shiftService.deleteShift(shiftId)
            shifts.removeAll { $0.id == shiftId }
            buildWeeklyIndex()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func buildWeeklyIndex() {
        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.formatOptions = [.withFullDate]

        weeklyShifts = Dictionary(grouping: shifts) { shift in
            dateFormatter.date(from: shift.date) ?? Date()
        }
    }
}
