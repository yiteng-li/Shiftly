enum Constants {
    static let supabaseUrl = ProcessInfo.processInfo.environment["SUPABASE_URL"]
        ?? Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String
        ?? ""
    static let supabaseAnonKey = ProcessInfo.processInfo.environment["SUPABASE_ANON_KEY"]
        ?? Bundle.main.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String
        ?? ""
}
