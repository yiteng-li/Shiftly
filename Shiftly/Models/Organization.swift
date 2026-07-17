import Foundation

struct Organization: Codable, Identifiable {
    let id: String
    let name: String
    let allowedEmailDomain: String?
    let autoApproveSwaps: Bool
    let timezone: String
    let createdAt: String
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case allowedEmailDomain = "allowed_email_domain"
        case autoApproveSwaps = "auto_approve_swaps"
        case timezone
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}
