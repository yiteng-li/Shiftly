import Combine
import Foundation
import Supabase

@MainActor
class AuthViewModel: ObservableObject {
    @Published var isAuthenticated = false
    @Published var profile: Profile?
    @Published var isLoading = false
    @Published var error: String?

    private let authService = AuthService.shared

    func checkSession() async {
        isLoading = true
        defer { isLoading = false }

        do {
            if let existingProfile = try await authService.getCurrentSession() {
                profile = existingProfile
                isAuthenticated = true
            }
        } catch {
            // No active session — stay on auth screen
        }
    }

    func signIn(email: String, password: String) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            profile = try await authService.signIn(email: email, password: password)
            isAuthenticated = true
        } catch {
            self.error = error.localizedDescription
        }
    }

    func signUp(email: String, password: String, fullName: String) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            profile = try await authService.signUp(email: email, password: password, fullName: fullName)
            isAuthenticated = true
        } catch {
            self.error = error.localizedDescription
        }
    }

    func signOut() async {
        do {
            try await authService.signOut()
            profile = nil
            isAuthenticated = false
        } catch {
            self.error = error.localizedDescription
        }
    }

    func createOrganization(name: String, domain: String?, timezone: String) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            try await authService.createOrganization(name: name, domain: domain, timezone: timezone)
            // Refresh profile to get updated org assignment
            if let currentProfile = profile {
                profile = try await authService.signIn(
                    email: currentProfile.email,
                    password: "" // Won't be needed if we have session
                )
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
