import Foundation

struct Device: Codable, Identifiable {
    let id: String
    let userId: String
    let pushToken: String
    let platform: String
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case pushToken = "push_token"
        case platform
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}
