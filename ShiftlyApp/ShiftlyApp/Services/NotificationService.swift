import Foundation
import Supabase
import UserNotifications
import UIKit

actor NotificationService {
    static let shared = NotificationService()

    private var client: SupabaseClient {
        get async { await SupabaseClient.shared }
    }

    private init() {}

    func registerForPushNotifications() async {
        let center = UNUserNotificationCenter.current()
        let granted = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        if granted == true {
            await UIApplication.shared.registerForRemoteNotifications()
        }
    }

    func registerDeviceToken(_ token: String, userId: String) async throws {
        let existing: [Device] = try await client
            .from("devices")
            .select()
            .eq("user_id", value: userId)
            .eq("push_token", value: token)
            .execute()
            .value

        if existing.isEmpty {
            let body: [String: AnyJSON] = [
                "user_id": .string(userId),
                "push_token": .string(token),
                "platform": .string("ios"),
            ]
            try await client
                .from("devices")
                .insert(body)
                .execute()
        }
    }

    func unregisterDeviceToken(_ token: String, userId: String) async throws {
        try await client
            .from("devices")
            .delete()
            .eq("user_id", value: userId)
            .eq("push_token", value: token)
            .execute()
    }

    func fetchNotifications(userId: String) async throws -> [NotificationItem] {
        try await client
            .from("notifications")
            .select()
            .eq("user_id", value: userId)
            .order("created_at", ascending: false)
            .limit(50)
            .execute()
            .value
    }

    func markAsRead(_ notificationId: String) async throws {
        try await client
            .from("notifications")
            .update(["is_read": AnyJSON.bool(true)] as [String: AnyJSON])
            .eq("id", value: notificationId)
            .execute()
    }

    func markAllAsRead(userId: String) async throws {
        try await client
            .from("notifications")
            .update(["is_read": AnyJSON.bool(true)] as [String: AnyJSON])
            .eq("user_id", value: userId)
            .eq("is_read", value: false)
            .execute()
    }
}
