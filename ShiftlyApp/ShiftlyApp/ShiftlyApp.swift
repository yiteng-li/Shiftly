import SwiftUI

@main
struct ShiftlyApp: App {
    @StateObject private var authViewModel = AuthViewModel()

    var body: some Scene {
        WindowGroup {
            if authViewModel.isAuthenticated {
                if let profile = authViewModel.profile {
                    switch profile.role {
                    case .employer:
                        EmployerTabView()
                            .environmentObject(authViewModel)
                    case .employee:
                        EmployeeTabView()
                            .environmentObject(authViewModel)
                    }
                }
            } else {
                AuthView()
                    .environmentObject(authViewModel)
            }
        }
    }
}
