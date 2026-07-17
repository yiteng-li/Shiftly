import Foundation

struct Location: Codable, Identifiable {
    let id: String
    let organizationId: String
    let name: String
    let address: String?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case organizationId = "organization_id"
        case name
        case address
        case createdAt = "created_at"
    }
}
