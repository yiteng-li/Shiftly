/**
 * Shared helpers for logging notifications and looking up device tokens.
 */

import { supabase } from "./supabase.ts";

export async function getDeviceTokensForUsers(userIds: string[]): Promise<string[]> {
  if (userIds.length === 0) return [];

  const { data, error } = await supabase
    .from("devices")
    .select("push_token")
    .in("user_id", userIds);

  if (error) {
    console.error("Error fetching device tokens:", error.message);
    return [];
  }

  return data.map((d: { push_token: string }) => d.push_token);
}

export async function logNotification(
  userId: string,
  title: string,
  body: string,
  type: string,
): Promise<void> {
  const { error } = await supabase
    .from("notifications")
    .insert({
      user_id: userId,
      title,
      body,
      type,
    });

  if (error) {
    console.error(`Error logging notification for user ${userId}:`, error.message);
  }
}

export async function logNotifications(
  userIds: string[],
  title: string,
  body: string,
  type: string,
): Promise<void> {
  if (userIds.length === 0) return;

  const { error } = await supabase
    .from("notifications")
    .insert(
      userIds.map((userId) => ({
        user_id: userId,
        title,
        body,
        type,
      })),
    );

  if (error) {
    console.error("Error logging notifications:", error.message);
  }
}
