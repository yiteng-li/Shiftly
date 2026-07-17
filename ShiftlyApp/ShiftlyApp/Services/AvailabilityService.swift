import Foundation
import Supabase

actor AvailabilityService {
    static let shared = AvailabilityService()

    private var client: SupabaseClient {
        get async { await SupabaseClient.shared }
    }

    private init() {}

    func fetchMyAvailability(employeeId: String) async throws -> [Availability] {
        try await client
            .from("availability")
            .select()
            .eq("employee_id", value: employeeId)
            .order("is_recurring", ascending: false)
            .execute()
            .value
    }

    func fetchRecurringAvailability(employeeId: String) async throws -> [Availability] {
        try await client
            .from("availability")
            .select()
            .eq("employee_id", value: employeeId)
            .eq("is_recurring", value: true)
            .execute()
            .value
    }

    func fetchOneOffAvailability(employeeId: String) async throws -> [Availability] {
        try await client
            .from("availability")
            .select()
            .eq("employee_id", value: employeeId)
            .eq("is_recurring", value: false)
            .execute()
            .value
    }

    func fetchAvailabilityForDate(employeeId: String, date: String) async throws -> [Availability] {
        try await client
            .from("availability")
            .select()
            .eq("employee_id", value: employeeId)
            .or("specific_date.eq.\(date),is_recurring.eq.true")
            .execute()
            .value
    }

    func createAvailability(
        employeeId: String,
        dayOfWeek: Int?,
        specificDate: String?,
        isRecurring: Bool,
        startTime: String,
        endTime: String,
        type: AvailabilityType,
        note: String?
    ) async throws -> Availability {
        var body: [String: AnyJSON] = [
            "employee_id": .string(employeeId),
            "is_recurring": .bool(isRecurring),
            "start_time": .string(startTime),
            "end_time": .string(endTime),
            "type": .string(type.rawValue),
        ]
        if let dayOfWeek {
            body["day_of_week"] = .double(Double(dayOfWeek))
        }
        if let specificDate {
            body["specific_date"] = .string(specificDate)
        }
        if let note {
            body["note"] = .string(note)
        }

        let response: [Availability] = try await client
            .from("availability")
            .insert(body)
            .select()
            .execute()
            .value

        guard let availability = response.first else {
            throw AppError.unexpected("Failed to create availability")
        }
        return availability
    }

    func updateAvailability(_ id: String, body: some Encodable) async throws -> Availability {
        let response: [Availability] = try await client
            .from("availability")
            .update(body)
            .eq("id", value: id)
            .select()
            .execute()
            .value

        guard let availability = response.first else {
            throw AppError.notFound("Availability not found after update")
        }
        return availability
    }

    func deleteAvailability(_ id: String) async throws {
        try await client
            .from("availability")
            .delete()
            .eq("id", value: id)
            .execute()
    }

    func fetchEmployeeAvailabilityForDateRange(
        organizationId: String,
        from startDate: String,
        to endDate: String
    ) async throws -> [Availability] {
        try await client
            .from("availability")
            .select("""
                id, employee_id, day_of_week, specific_date, is_recurring,
                start_time, end_time, type, note
            """)
            .in("employee_id", values: try await fetchEmployeeIds(organizationId: organizationId))
            .execute()
            .value
    }

    private func fetchEmployeeIds(organizationId: String) async throws -> [String] {
        let profiles: [Profile] = try await client
            .from("profiles")
            .select("id")
            .eq("organization_id", value: organizationId)
            .eq("role", value: UserRole.employee.rawValue)
            .execute()
            .value
        return profiles.map(\.id)
    }
}
