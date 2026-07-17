import Foundation

enum AppError: LocalizedError {
    case auth(String)
    case network(String)
    case permission(String)
    case validation(String)
    case notFound(String)
    case unexpected(String)

    var errorDescription: String? {
        switch self {
        case .auth(let msg): return "Authentication error: \(msg)"
        case .network(let msg): return "Network error: \(msg)"
        case .permission(let msg): return "Permission denied: \(msg)"
        case .validation(let msg): return "Invalid input: \(msg)"
        case .notFound(let msg): return "Not found: \(msg)"
        case .unexpected(let msg): return "Unexpected error: \(msg)"
        }
    }
}
