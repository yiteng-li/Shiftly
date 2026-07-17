import Foundation
import Supabase

actor SwapService {
    static let shared = SwapService()

    private var client: SupabaseClient {
        get async { await SupabaseClient.shared }
    }

    private init() {}

    func requestSwap(shiftId: String, targetEmployeeId: String?) async throws -> SwapRequest {
        var body: [String: JSON] = [
            "shift_id": .string(shiftId),
        ]
        if let targetEmployeeId {
            body["target_employee_id"] = .string(targetEmployeeId)
        }

        // Call the Postgres function for atomic swap creation + shift status update
        let response: [SwapRequest] = try await client
            .rpc("request_swap", params: body)
            .execute()
            .value

        guard let swapRequest = response.first else {
            throw AppError.unexpected("Failed to create swap request")
        }
        return swapRequest
    }

    func acceptSwap(swapId: String) async throws {
        try await client
            .rpc("accept_swap", params: ["p_swap_id": .string(swapId)])
            .execute()
    }

    func approveSwap(swapId: String) async throws {
        try await client
            .rpc("approve_swap", params: ["swap_id": .string(swapId)])
            .execute()
    }

    func denySwap(_ swapId: String) async throws {
        try await client
            .from("swap_requests")
            .update(["status": .string(SwapRequestStatus.denied.rawValue)])
            .eq("id", value: swapId)
            .execute()
    }

    func cancelSwap(_ swapId: String) async throws {
        try await client
            .from("swap_requests")
            .update(["status": .string(SwapRequestStatus.cancelled.rawValue)])
            .eq("id", value: swapId)
            .execute()
    }

    func fetchPendingSwaps(for organizationId: String) async throws -> [SwapRequest] {
        try await client
            .from("swap_requests")
            .select("""
                id, shift_id, requesting_employee_id, target_employee_id,
                status, created_at, updated_at
            """)
            .in("status", values: [SwapRequestStatus.pending.rawValue, SwapRequestStatus.accepted.rawValue])
            .execute()
            .value
    }

    func fetchMySwapRequests(employeeId: String) async throws -> [SwapRequest] {
        try await client
            .from("swap_requests")
            .select()
            .or("requesting_employee_id.eq.\(employeeId),target_employee_id.eq.\(employeeId)")
            .order("created_at", ascending: false)
            .execute()
            .value
    }
}
