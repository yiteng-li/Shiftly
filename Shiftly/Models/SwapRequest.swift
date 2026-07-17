import Foundation

enum SwapRequestStatus: String, Codable {
    case pending
    case accepted
    case employerApproved = "employer_approved"
    case denied
    case cancelled
}

struct SwapRequest: Codable, Identifiable {
    let id: String
    let shiftId: String
    let requestingEmployeeId: String
    let targetEmployeeId: String?
    let status: SwapRequestStatus
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case shiftId = "shift_id"
        case requestingEmployeeId = "requesting_employee_id"
        case targetEmployeeId = "target_employee_id"
        case status
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}
