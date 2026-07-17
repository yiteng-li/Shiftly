import Foundation

enum AvailabilityType: String, Codable {
    case available
    case unavailable
}

struct Availability: Codable, Identifiable {
    let id: String
    let employeeId: String
    let dayOfWeek: Int?
    let specificDate: String?
    let isRecurring: Bool
    let startTime: String
    let endTime: String
    let type: AvailabilityType
    let note: String?
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case employeeId = "employee_id"
        case dayOfWeek = "day_of_week"
        case specificDate = "specific_date"
        case isRecurring = "is_recurring"
        case startTime = "start_time"
        case endTime = "end_time"
        case type
        case note
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}
