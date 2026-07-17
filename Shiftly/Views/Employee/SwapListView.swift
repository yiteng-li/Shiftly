import SwiftUI

struct SwapListView: View {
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
                        Text("No swap requests")
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }

                ForEach(viewModel.swapRequests) { request in
                    swapRow(request)
                }
            }
            .navigationTitle("Swaps")
            .task {
                guard let employeeId = authViewModel.profile?.id else { return }
                await viewModel.loadMySwaps(employeeId: employeeId)
            }
        }
    }

    private func swapRow(_ request: SwapRequest) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent("Status") {
                Text(request.status.rawValue.replacingOccurrences(of: "_", with: " ").capitalized)
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(statusColor(request.status).opacity(0.15))
                    .foregroundColor(statusColor(request.status))
                    .clipShape(Capsule())
            }

            Text("Shift: \(request.shiftId.prefix(8))...")
                .font(.caption)
                .foregroundColor(.secondary)

            if request.status == .pending,
               let targetId = request.targetEmployeeId,
               targetId == authViewModel.profile?.id {
                Button("Accept Swap") {
                    Task { await viewModel.acceptSwap(request.id) }
                }
                .buttonStyle(.borderedProminent)
                .padding(.top, 4)
            }

            if request.requestingEmployeeId == authViewModel.profile?.id,
               request.status == .pending || request.status == .accepted {
                Button("Cancel", role: .destructive) {
                    Task { await viewModel.cancelSwap(request.id) }
                }
                .padding(.top, 4)
            }
        }
        .padding(.vertical, 4)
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
}
