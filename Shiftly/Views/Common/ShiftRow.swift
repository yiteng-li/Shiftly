import SwiftUI

struct ShiftRow: View {
    let shift: Shift
    let employeeName: String?

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(shift.title)
                    .font(.headline)

                HStack {
                    Image(systemName: "clock")
                        .foregroundColor(.secondary)
                    Text("\(DateHelpers.formatShiftTime(shift.startTime)) – \(DateHelpers.formatShiftTime(shift.endTime))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if let employeeName {
                    HStack {
                        Image(systemName: "person.fill")
                            .foregroundColor(.secondary)
                        Text(employeeName)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }

            Spacer()

            statusBadge
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var statusBadge: some View {
        switch shift.status {
        case .scheduled:
            Text("Scheduled")
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.green.opacity(0.15))
                .foregroundColor(.green)
                .clipShape(Capsule())
        case .open:
            Text("Open")
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.orange.opacity(0.15))
                .foregroundColor(.orange)
                .clipShape(Capsule())
        case .swapPending:
            Text("Swap Pending")
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.blue.opacity(0.15))
                .foregroundColor(.blue)
                .clipShape(Capsule())
        case .cancelled:
            Text("Cancelled")
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.red.opacity(0.15))
                .foregroundColor(.red)
                .clipShape(Capsule())
        case .completed:
            Text("Completed")
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.gray.opacity(0.15))
                .foregroundColor(.gray)
                .clipShape(Capsule())
        }
    }
}
