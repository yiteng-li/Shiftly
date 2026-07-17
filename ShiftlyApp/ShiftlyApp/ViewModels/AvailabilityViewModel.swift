import Combine
import Foundation

@MainActor
class AvailabilityViewModel: ObservableObject {
    @Published var recurringAvailability: [Availability] = []
    @Published var oneOffAvailability: [Availability] = []
    @Published var isLoading = false
    @Published var error: String?

    private let service = AvailabilityService.shared

    func loadAvailability(employeeId: String) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            async let recurring = service.fetchRecurringAvailability(employeeId: employeeId)
            async let oneOff = service.fetchOneOffAvailability(employeeId: employeeId)
            (recurringAvailability, oneOffAvailability) = try await (recurring, oneOff)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func addAvailability(
        employeeId: String,
        dayOfWeek: Int?,
        specificDate: String?,
        isRecurring: Bool,
        startTime: String,
        endTime: String,
        type: AvailabilityType,
        note: String?
    ) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            let entry = try await service.createAvailability(
                employeeId: employeeId,
                dayOfWeek: dayOfWeek,
                specificDate: specificDate,
                isRecurring: isRecurring,
                startTime: startTime,
                endTime: endTime,
                type: type,
                note: note
            )
            if isRecurring {
                recurringAvailability.append(entry)
            } else {
                oneOffAvailability.append(entry)
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func deleteAvailability(_ id: String) async {
        do {
            try await service.deleteAvailability(id)
            recurringAvailability.removeAll { $0.id == id }
            oneOffAvailability.removeAll { $0.id == id }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
