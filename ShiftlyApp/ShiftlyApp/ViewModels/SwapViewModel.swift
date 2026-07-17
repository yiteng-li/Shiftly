import Combine
import Foundation

@MainActor
class SwapViewModel: ObservableObject {
    @Published var swapRequests: [SwapRequest] = []
    @Published var isLoading = false
    @Published var error: String?

    private let swapService = SwapService.shared

    func requestSwap(shiftId: String, targetEmployeeId: String?) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            let request = try await swapService.requestSwap(
                shiftId: shiftId,
                targetEmployeeId: targetEmployeeId
            )
            swapRequests.insert(request, at: 0)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func acceptSwap(_ swapId: String) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            try await swapService.acceptSwap(swapId: swapId)
            if let index = swapRequests.firstIndex(where: { $0.id == swapId }) {
                var updated = swapRequests[index]
                updated = SwapRequest(
                    id: updated.id,
                    shiftId: updated.shiftId,
                    requestingEmployeeId: updated.requestingEmployeeId,
                    targetEmployeeId: updated.targetEmployeeId,
                    status: .accepted,
                    createdAt: updated.createdAt,
                    updatedAt: ISO8601DateFormatter().string(from: Date())
                )
                swapRequests[index] = updated
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func approveSwap(_ swapId: String) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            try await swapService.approveSwap(swapId: swapId)
            swapRequests.removeAll { $0.id == swapId }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func denySwap(_ swapId: String) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            try await swapService.denySwap(swapId)
            swapRequests.removeAll { $0.id == swapId }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func cancelSwap(_ swapId: String) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            try await swapService.cancelSwap(swapId)
            swapRequests.removeAll { $0.id == swapId }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func loadMySwaps(employeeId: String) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            swapRequests = try await swapService.fetchMySwapRequests(employeeId: employeeId)
        } catch {
            self.error = error.localizedDescription
        }
    }

    func loadPendingSwaps(organizationId: String) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            swapRequests = try await swapService.fetchPendingSwaps(for: organizationId)
        } catch {
            self.error = error.localizedDescription
        }
    }
}
