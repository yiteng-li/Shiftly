import Combine
import Foundation

@MainActor
class EmployerDashboardViewModel: ObservableObject {
    @Published var shifts: [Shift] = []
    @Published var employees: [Profile] = []
    @Published var locations: [Location] = []
    @Published var pendingSwaps: [SwapRequest] = []
    @Published var isLoading = false
    @Published var error: String?

    private let shiftService = ShiftService.shared
    private let swapService = SwapService.shared
    private let locationService = LocationService.shared

    func loadDashboard(organizationId: String, weekStart: Date, weekEnd: Date) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        let dateFormatter = ISO8601DateFormatter()
        dateFormatter.formatOptions = [.withFullDate]

        do {
            async let fetchedShifts = shiftService.fetchAllShifts(
                organizationId: organizationId,
                from: dateFormatter.string(from: weekStart),
                to: dateFormatter.string(from: weekEnd)
            )
            async let fetchedSwaps = swapService.fetchPendingSwaps(for: organizationId)
            async let fetchedLocations = locationService.fetchLocations(organizationId: organizationId)

            (shifts, pendingSwaps, locations) = try await (fetchedShifts, fetchedSwaps, fetchedLocations)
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
        } catch {
            self.error = error.localizedDescription
        }
    }

    func approveSwap(_ swapId: String) async {
        do {
            try await swapService.approveSwap(swapId: swapId)
            pendingSwaps.removeAll { $0.id == swapId }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func denySwap(_ swapId: String) async {
        do {
            try await swapService.denySwap(swapId)
            pendingSwaps.removeAll { $0.id == swapId }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func deleteShift(_ shiftId: String) async {
        do {
            try await shiftService.deleteShift(shiftId)
            shifts.removeAll { $0.id == shiftId }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
