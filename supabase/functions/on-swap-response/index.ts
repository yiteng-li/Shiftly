/**
 * on-swap-response Edge Function
 *
 * Triggered by a Supabase Database Webhook on `swap_requests` UPDATE
 * when status changes to `accepted`, `employer_approved`, `denied`, or `cancelled`.
 *
 * Notifies the relevant parties:
 *   - Swap accepted: requester + employer
 *   - Swap employer_approved: both employees
 *   - Swap denied: both employees
 *   - Swap cancelled: target employee + employer
 *
 * The webhook should be configured as:
 *   - Source: `swap_requests` table
 *   - Events: UPDATE
 *   - Type: POST request to this function's URL
 *   - Filter: `status` changed (or check in code)
 */

import { serve } from "https://deno.land/std@0.192.0/http/server.ts";
import { supabase } from "../_shared/supabase.ts";
import { getDeviceTokensForUsers, logNotifications } from "../_shared/notifications.ts";
import { sendPushNotifications } from "../_shared/apns.ts";

interface SwapResponseRecord {
  id: string;
  shift_id: string;
  requesting_employee_id: string;
  target_employee_id: string | null;
  status: string;
}

interface WebhookPayload {
  type: "UPDATE";
  table: string;
  record: SwapResponseRecord;
  old_record: SwapResponseRecord;
}

serve(async (req) => {
  const payload: WebhookPayload = await req.json();
  const { record, old_record } = payload;

  const newStatus = record.status;
  const oldStatus = old_record.status;

  if (newStatus === oldStatus) {
    return new Response("No status change", { status: 200 });
  }

  // Fetch shift info
  const { data: shift } = await supabase
    .from("shifts")
    .select("title, date, start_time, end_time, organization_id")
    .eq("id", record.shift_id)
    .single();

  if (!shift) {
    console.error("Shift not found:", record.shift_id);
    return new Response("Shift not found", { status: 404 });
  }

  // Fetch names for richer notifications
  const { data: requester } = await supabase
    .from("profiles")
    .select("full_name")
    .eq("id", record.requesting_employee_id)
    .single<{ full_name: string }>();

  const requesterName = requester?.full_name ?? "The requester";
  const shiftDescription = `${shift.title} on ${shift.date} (${shift.start_time}–${shift.end_time})`;

  // Fetch employers in the org
  const { data: employers } = await supabase
    .from("profiles")
    .select("id")
    .eq("organization_id", shift.organization_id)
    .eq("role", "employer");

  const employerIds = employers?.map((e: { id: string }) => e.id) ?? [];

  const notifyUsers = (userIds: string[], title: string, body: string, type: string) => {
    getDeviceTokensForUsers(userIds).then((tokens) => {
      sendPushNotifications(tokens, title, body, {
        swap_id: record.id,
        shift_id: record.shift_id,
      });
    });
    logNotifications(userIds, title, body, type);
  };

  switch (newStatus) {
    case "accepted": {
      // Employee B accepted the swap — notify requester + employer
      const title = "Swap Accepted";
      const body = `Your swap request for ${shiftDescription} has been accepted.`;

      const { data: accepter } = await supabase
        .from("profiles")
        .select("full_name")
        .eq("id", record.target_employee_id)
        .single<{ full_name: string }>();

      notifyUsers(
        [record.requesting_employee_id, ...employerIds],
        title,
        accepter
          ? `${accepter.full_name} accepted the swap for ${shiftDescription}.`
          : body,
        "swap_accepted",
      );

      if (record.target_employee_id) {
        notifyUsers(
          [record.target_employee_id],
          "Swap Accepted — Pending Approval",
          `You've accepted ${requesterName}'s swap for ${shiftDescription}. Waiting for employer approval.`,
          "swap_accepted",
        );
      }
      break;
    }

    case "employer_approved": {
      // Employer approved — notify both employees
      const title = "Swap Approved";
      const body = `The swap for ${shiftDescription} has been approved.`;
      const userIds = [record.requesting_employee_id];

      if (record.target_employee_id) {
        userIds.push(record.target_employee_id);
      }

      notifyUsers(userIds, title, body, "swap_approved");
      break;
    }

    case "denied": {
      // Swap denied — notify both employees
      const title = "Swap Denied";
      const body = `The swap request for ${shiftDescription} was denied.`;
      const userIds = [record.requesting_employee_id];

      if (record.target_employee_id) {
        userIds.push(record.target_employee_id);
      }

      notifyUsers(userIds, title, body, "swap_denied");
      break;
    }

    case "cancelled": {
      // Swap cancelled by requester — notify target + employer
      const title = "Swap Cancelled";
      const body = `${requesterName} cancelled the swap for ${shiftDescription}.`;
      const userIds = [...employerIds];

      if (record.target_employee_id) {
        userIds.push(record.target_employee_id);
      }

      notifyUsers(userIds, title, body, "swap_cancelled");
      break;
    }
  }

  return new Response("OK", { status: 200 });
});
