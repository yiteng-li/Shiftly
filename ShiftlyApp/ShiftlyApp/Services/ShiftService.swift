import Foundation
import Supabase

actor ShiftService {
    static let shared = ShiftService()

    private var client: SupabaseClient {
        get async { await SupabaseClient.shared }
    }

    private init() {}

    func fetchShifts(for employeeId: String) async throws -> [Shift] {
        try await client
            .from("shifts")
            .select()
            .eq("assigned_to", value: employeeId)
            .order("date", ascending: true)
            .execute()
            .value
    }

    func fetchOpenShifts(organizationId: String) async throws -> [Shift] {
        try await client
            .from("shifts")
            .select()
            .eq("organization_id", value: organizationId)
            .eq("status", value: ShiftStatus.open.rawValue)
            .order("date", ascending: true)
            .execute()
            .value
    }

    func fetchAllShifts(organizationId: String, from startDate: String, to endDate: String) async throws -> [Shift] {
        try await client
            .from("shifts")
            .select()
            .eq("organization_id", value: organizationId)
            .gte("date", value: startDate)
            .lte("date", value: endDate)
            .order("date", ascending: true)
            .order("start_time", ascending: true)
            .execute()
            .value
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
    ) async throws -> Shift {
        var body: [String: AnyJSON] = [
            "organization_id": .string(organizationId),
            "title": .string(title),
            "date": .string(date),
            "start_time": .string(startTime),
            "end_time": .string(endTime),
            "status": .string(ShiftStatus.scheduled.rawValue),
            "created_by": .string(createdBy),
        ]
        if let locationId {
            body["location_id"] = .string(locationId)
        }
        if let assignedTo {
            body["assigned_to"] = .string(assignedTo)
        }

        let response: [Shift] = try await client
            .from("shifts")
            .insert(body)
            .select()
            .execute()
            .value

        guard let shift = response.first else {
            throw AppError.unexpected("Failed to create shift")
        }
        return shift
    }

    func updateShift(_ shiftId: String, body: some Encodable) async throws -> Shift {
        let response: [Shift] = try await client
            .from("shifts")
            .update(body)
            .eq("id", value: shiftId)
            .select()
            .execute()
            .value

        guard let shift = response.first else {
            throw AppError.notFound("Shift not found after update")
        }
        return shift
    }

    func deleteShift(_ shiftId: String) async throws {
        try await client
            .from("shifts")
            .delete()
            .eq("id", value: shiftId)
            .execute()
    }
}
