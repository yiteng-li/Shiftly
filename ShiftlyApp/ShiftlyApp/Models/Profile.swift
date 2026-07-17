import Foundation

enum UserRole: String, Codable {
    case employer
    case employee
}

struct Profile: Codable, Identifiable {
    let id: String
    let organizationId: String?
    let role: UserRole
    let fullName: String
    let email: String
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case organizationId = "organization_id"
        case role
        case fullName = "full_name"
        case email
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}
