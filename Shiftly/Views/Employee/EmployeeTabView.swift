import SwiftUI

struct EmployeeTabView: View {
    @EnvironmentObject var authViewModel: AuthViewModel

    var body: some View {
        TabView {
            MyShiftsView()
                .tabItem {
                    Label("My Shifts", systemImage: "calendar")
                }

            AvailabilityView()
                .tabItem {
                    Label("Availability", systemImage: "clock.badge.checkmark")
                }

            SwapListView()
                .tabItem {
                    Label("Swaps", systemImage: "arrow.left.arrow.right")
                }

            ProfileView()
                .tabItem {
                    Label("Profile", systemImage: "person.circle")
                }
        }
    }
}

struct ProfileView: View {
    @EnvironmentObject var authViewModel: AuthViewModel

    var body: some View {
        NavigationStack {
            List {
                if let profile = authViewModel.profile {
                    Section("Account") {
                        LabeledContent("Name", value: profile.fullName)
                        LabeledContent("Email", value: profile.email)
                        LabeledContent("Role", value: profile.role.rawValue.capitalized)
                    }
                }

                Section {
                    Button("Sign Out", role: .destructive) {
                        Task { await authViewModel.signOut() }
                    }
                }
            }
            .navigationTitle("Profile")
        }
    }
}
