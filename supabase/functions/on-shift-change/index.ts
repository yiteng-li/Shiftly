/**
 * on-shift-change Edge Function
 *
 * Triggered by a Supabase Database Webhook on `shifts` INSERT/UPDATE.
 * Sends push notifications when:
 *   - A shift is assigned to an employee
 *   - A shift is unassigned (employee removed)
 *   - A shift is cancelled
 *   - A shift is marked completed
 *
 * The webhook should be configured as:
 *   - Source: `shifts` table
 *   - Events: INSERT, UPDATE
 *   - Type: POST request to this function's URL
 */

import { serve } from "https://deno.land/std@0.192.0/http/server.ts";
import { supabase } from "../_shared/supabase.ts";
import { getDeviceTokensForUsers, logNotification, logNotifications } from "../_shared/notifications.ts";
import { sendPushNotifications } from "../_shared/apns.ts";

interface ShiftRecord {
  id: string;
  assigned_to: string | null;
  status: string;
  title: string;
  date: string;
  start_time: string;
  end_time: string;
  organization_id: string;
}

interface WebhookPayload {
  type: "INSERT" | "UPDATE";
  table: string;
  record: ShiftRecord;
  old_record: ShiftRecord | null;
}

serve(async (req) => {
  const payload: WebhookPayload = await req.json();
  const { record, old_record, type } = payload;

  // Fetch org name for notification text
  const { data: org } = await supabase
    .from("organizations")
    .select("name")
    .eq("id", record.organization_id)
    .single();

  const orgName = org?.name ?? "Your organization";
  const shiftDate = record.date;
  const shiftTime = `${record.start_time}–${record.end_time}`;

  if (type === "INSERT" && record.assigned_to) {
    // New shift assigned to an employee
    const tokens = await getDeviceTokensForUsers([record.assigned_to]);
    const title = "New Shift Assigned";
    const body = `${orgName}: ${record.title} on ${shiftDate} (${shiftTime})`;

    await sendPushNotifications(tokens, title, body, { shift_id: record.id });
    await logNotification(record.assigned_to, title, body, "shift_assigned");

  } else if (type === "UPDATE") {
    const oldStatus = old_record?.status;
    const newStatus = record.status;

    const affectedUsers: string[] = [];

    // Status changes
    if (oldStatus !== newStatus) {
      if (newStatus === "cancelled") {
        // Notify the previously assigned employee
        if (record.assigned_to) {
          affectedUsers.push(record.assigned_to);
        }
        // Also notify the old assignee if they were removed
        if (old_record?.assigned_to && old_record.assigned_to !== record.assigned_to) {
          affectedUsers.push(old_record.assigned_to);
        }

        const tokens = await getDeviceTokensForUsers(affectedUsers);
        const title = "Shift Cancelled";
        const body = `${record.title} on ${shiftDate} (${shiftTime}) has been cancelled.`;

        await sendPushNotifications(tokens, title, body, { shift_id: record.id });
        await logNotifications(affectedUsers, title, body, "shift_cancelled");
        return new Response("OK", { status: 200 });
      }

      if (newStatus === "completed") {
        if (record.assigned_to) {
          const tokens = await getDeviceTokensForUsers([record.assigned_to]);
          const title = "Shift Completed";
          const body = `${record.title} on ${shiftDate} — great work!`;

          await sendPushNotifications(tokens, title, body, { shift_id: record.id });
          await logNotification(record.assigned_to, title, body, "shift_completed");
        }
        return new Response("OK", { status: 200 });
      }
    }

    // Employee reassignment
    if (record.assigned_to !== old_record?.assigned_to) {
      const notifyUsers: string[] = [];

      // Previous assignee was unassigned
      if (old_record?.assigned_to) {
        notifyUsers.push(old_record.assigned_to);
        const tokens = await getDeviceTokensForUsers([old_record.assigned_to]);
        const title = "Shift Removed";
        const body = `You've been removed from ${record.title} on ${shiftDate} (${shiftTime}).`;

        await sendPushNotifications(tokens, title, body, { shift_id: record.id });
        await logNotification(old_record.assigned_to, title, body, "shift_unassigned");
      }

      // New assignee
      if (record.assigned_to) {
        notifyUsers.push(record.assigned_to);
        const tokens = await getDeviceTokensForUsers([record.assigned_to]);
        const title = "New Shift Assigned";
        const body = `${orgName}: ${record.title} on ${shiftDate} (${shiftTime}).`;

        await sendPushNotifications(tokens, title, body, { shift_id: record.id });
        await logNotification(record.assigned_to, title, body, "shift_assigned");
      }
    }
  }

  return new Response("OK", { status: 200 });
});
