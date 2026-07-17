import Foundation

enum NotificationType: String, Codable {
    case shiftAssigned = "shift_assigned"
    case shiftUnassigned = "shift_unassigned"
    case shiftCancelled = "shift_cancelled"
    case shiftCompleted = "shift_completed"
    case swapRequested = "swap_requested"
    case swapAccepted = "swap_accepted"
    case swapApproved = "swap_approved"
    case swapDenied = "swap_denied"
    case swapCancelled = "swap_cancelled"
    case swapNeedsApproval = "swap_needs_approval"
}

struct NotificationItem: Codable, Identifiable {
    let id: String
    let userId: String
    let title: String
    let body: String
    let type: NotificationType
    let isRead: Bool
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case title
        case body
        case type
        case isRead = "is_read"
        case createdAt = "created_at"
    }
}
