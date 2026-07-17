import Foundation
import Supabase

actor AuthService {
    static let shared = AuthService()

    private var client: SupabaseClient {
        get async { await SupabaseClient.shared }
    }

    private init() {}

    func signIn(email: String, password: String) async throws -> Profile {
        let authResponse = try await client.auth.signIn(email: email, password: password)
        return try await fetchProfile(userId: authResponse.user.id.uuidString)
    }

    func signUp(email: String, password: String, fullName: String) async throws -> Profile {
        let authResponse = try await client.auth.signUp(
            email: email,
            password: password,
            data: ["full_name": .string(fullName)]
        )
        return try await fetchProfile(userId: authResponse.user.id.uuidString)
    }

    func signOut() async throws {
        try await client.auth.signOut()
    }

    func getCurrentSession() async throws -> Profile? {
        let session = try await client.auth.session
        return try await fetchProfile(userId: session.user.id.uuidString)
    }

    private func fetchProfile(userId: String) async throws -> Profile {
        let response: [Profile] = try await client
            .from("profiles")
            .select()
            .eq("id", value: userId)
            .execute()
            .value

        guard let profile = response.first else {
            throw AppError.notFound("Profile not found for user \(userId)")
        }
        return profile
    }

    func createOrganization(name: String, domain: String?, timezone: String) async throws -> Organization {
        let response: [Organization] = try await client
            .from("organizations")
            .insert([
                "name": AnyJSON.string(name),
                "allowed_email_domain": domain.map { AnyJSON.string($0) } ?? AnyJSON.null,
                "timezone": AnyJSON.string(timezone),
            ] as [String: AnyJSON])
            .select()
            .execute()
            .value

        guard let org = response.first else {
            throw AppError.unexpected("Failed to create organization")
        }
        return org
    }
}
