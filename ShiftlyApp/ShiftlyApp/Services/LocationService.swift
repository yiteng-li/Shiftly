import Foundation
import Supabase

actor LocationService {
    static let shared = LocationService()

    private var client: SupabaseClient {
        get async { await SupabaseClient.shared }
    }

    private init() {}

    func fetchLocations(organizationId: String) async throws -> [Location] {
        try await client
            .from("locations")
            .select()
            .eq("organization_id", value: organizationId)
            .order("name", ascending: true)
            .execute()
            .value
    }

    func createLocation(organizationId: String, name: String, address: String?) async throws -> Location {
        var body: [String: AnyJSON] = [
            "organization_id": .string(organizationId),
            "name": .string(name),
        ]
        if let address {
            body["address"] = .string(address)
        }

        let response: [Location] = try await client
            .from("locations")
            .insert(body)
            .select()
            .execute()
            .value

        guard let location = response.first else {
            throw AppError.unexpected("Failed to create location")
        }
        return location
    }
}
