import Foundation

enum ShiftStatus: String, Codable {
    case scheduled
    case open
    case swapPending = "swap_pending"
    case cancelled
    case completed
}

struct Shift: Codable, Identifiable {
    let id: String
    let organizationId: String
    let locationId: String?
    let title: String
    let date: String
    let startTime: String
    let endTime: String
    let assignedTo: String?
    let status: ShiftStatus
    let createdBy: String
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case organizationId = "organization_id"
        case locationId = "location_id"
        case title
        case date
        case startTime = "start_time"
        case endTime = "end_time"
        case assignedTo = "assigned_to"
        case status
        case createdBy = "created_by"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}
