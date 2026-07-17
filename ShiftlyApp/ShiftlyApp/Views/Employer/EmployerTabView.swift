import SwiftUI

struct EmployerTabView: View {
    @EnvironmentObject var authViewModel: AuthViewModel

    var body: some View {
        TabView {
            WeeklyGridView()
                .tabItem {
                    Label("Schedule", systemImage: "tablecells")
                }

            ShiftBuilderView()
                .tabItem {
                    Label("New Shift", systemImage: "plus.circle")
                }

            SwapApprovalView()
                .tabItem {
                    Label("Approvals", systemImage: "checkmark.circle.badge.questionmark")
                }

            EmployerProfileView()
                .tabItem {
                    Label("Profile", systemImage: "person.circle")
                }
        }
    }
}

struct EmployerProfileView: View {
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

                    if profile.organizationId == nil {
                        Section {
                            NavigationLink("Create Organization") {
                                OrganizationSetupView()
                            }
                        }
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

struct OrganizationSetupView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @State private var name = ""
    @State private var domain = ""
    @State private var timezone = TimeZone.current.identifier

    var body: some View {
        Form {
            Section("Organization Details") {
                TextField("Organization Name", text: $name)
                TextField("Email Domain (e.g. acme.com)", text: $domain)
                    .autocapitalization(.none)
                    .autocorrectionDisabled()

                Picker("Timezone", selection: $timezone) {
                    ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { tz in
                        Text(tz).tag(tz)
                    }
                }
            }

            Button("Create Organization") {
                Task {
                    await authViewModel.createOrganization(
                        name: name,
                        domain: domain.isEmpty ? nil : domain,
                        timezone: timezone
                    )
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(name.isEmpty)
        }
        .navigationTitle("New Organization")
    }
}
