import Foundation
import Supabase

actor SupabaseClientManager {
    static let shared = SupabaseClientManager()

    private let client: SupabaseClient

    private init() {
        client = SupabaseClient(
            supabaseURL: URL(string: Constants.supabaseUrl)!,
            supabaseKey: Constants.supabaseAnonKey
        )
    }

    func getClient() -> SupabaseClient {
        client
    }
}

extension SupabaseClient {
    static var shared: SupabaseClient {
        get async {
            await SupabaseClientManager.shared.getClient()
        }
    }
}
