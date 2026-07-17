import SwiftUI

struct SwapApprovalView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @StateObject private var viewModel = SwapViewModel()

    var body: some View {
        NavigationStack {
            List {
                if viewModel.isLoading {
                    Section {
                        HStack { Spacer(); LoadingView(); Spacer() }
                    }
                }

                if viewModel.swapRequests.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            Image(systemName: "checkmark.circle")
                                .font(.largeTitle)
                                .foregroundColor(.green)
                            Text("No pending swap requests")
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding()
                    }
                }

                ForEach(viewModel.swapRequests) { request in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Shift: \(request.shiftId.prefix(8))...")
                                    .font(.headline)

                                statusBadge(request.status)

                                Text("Requested: \(formatDate(request.createdAt))")
                                    .font(.caption)
                                    .foregroundColor(.secondary)

                                if let targetId = request.targetEmployeeId {
                                    Text("Target: \(targetId.prefix(8))...")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                } else {
                                    Text("Open to anyone")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }

                            Spacer()
                        }

                        if request.status == .accepted || request.status == .pending {
                            HStack(spacing: 12) {
                                Button("Approve") {
                                    Task { await viewModel.approveSwap(request.id) }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.green)

                                Button("Deny", role: .destructive) {
                                    Task { await viewModel.denySwap(request.id) }
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Swap Approvals")
            .task {
                guard let orgId = authViewModel.profile?.organizationId else { return }
                await viewModel.loadPendingSwaps(organizationId: orgId)
            }
        }
    }

    private func statusBadge(_ status: SwapRequestStatus) -> some View {
        Text(status.rawValue.replacingOccurrences(of: "_", with: " ").capitalized)
            .font(.caption.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(statusColor(status).opacity(0.15))
            .foregroundColor(statusColor(status))
            .clipShape(Capsule())
    }

    private func statusColor(_ status: SwapRequestStatus) -> Color {
        switch status {
        case .pending: return .orange
        case .accepted: return .blue
        case .employerApproved: return .green
        case .denied: return .red
        case .cancelled: return .gray
        }
    }

    private func formatDate(_ isoDate: String) -> String {
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: isoDate) else { return isoDate }
        let display = DateFormatter()
        display.dateStyle = .short
        display.timeStyle = .short
        return display.string(from: date)
    }
}
