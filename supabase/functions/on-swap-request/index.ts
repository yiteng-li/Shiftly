/**
 * on-swap-request Edge Function
 *
 * Triggered by a Supabase Database Webhook on `swap_requests` INSERT.
 * Notifies:
 *   - The target employee (if specified) that a swap is offered to them
 *   - All eligible employees (if open to anyone)
 *   - The employer that a swap needs review
 *
 * The webhook should be configured as:
 *   - Source: `swap_requests` table
 *   - Events: INSERT
 *   - Type: POST request to this function's URL
 */

import { serve } from "https://deno.land/std@0.192.0/http/server.ts";
import { supabase } from "../_shared/supabase.ts";
import { getDeviceTokensForUsers, logNotifications } from "../_shared/notifications.ts";
import { sendPushNotifications } from "../_shared/apns.ts";

interface SwapRequestRecord {
  id: string;
  shift_id: string;
  requesting_employee_id: string;
  target_employee_id: string | null;
  status: string;
}

interface ShiftInfo {
  title: string;
  date: string;
  start_time: string;
  end_time: string;
  organization_id: string;
  assigned_to: string;
}

serve(async (req) => {
  const payload = await req.json();
  const record: SwapRequestRecord = payload.record;

  // Fetch shift info
  const { data: shift } = await supabase
    .from("shifts")
    .select("title, date, start_time, end_time, organization_id, assigned_to")
    .eq("id", record.shift_id)
    .single<ShiftInfo>();

  if (!shift) {
    console.error("Shift not found:", record.shift_id);
    return new Response("Shift not found", { status: 404 });
  }

  // Fetch requester name
  const { data: requester } = await supabase
    .from("profiles")
    .select("full_name")
    .eq("id", record.requesting_employee_id)
    .single<{ full_name: string }>();

  const requesterName = requester?.full_name ?? "An employee";
  const shiftDescription = `${shift.title} on ${shift.date} (${shift.start_time}–${shift.end_time})`;

  // Notify the employer (always — swaps need review unless auto-approve is on)
  const { data: org } = await supabase
    .from("organizations")
    .select("auto_approve_swaps")
    .eq("id", shift.organization_id)
    .single<{ auto_approve_swaps: boolean }>();

  if (!org?.auto_approve_swaps) {
    // Notify all employers in the org
    const { data: employers } = await supabase
      .from("profiles")
      .select("id")
      .eq("organization_id", shift.organization_id)
      .eq("role", "employer");

    if (employers && employers.length > 0) {
      const employerIds = employers.map((e: { id: string }) => e.id);
      const tokens = await getDeviceTokensForUsers(employerIds);
      const title = "Swap Request Needs Review";
      const body = `${requesterName} wants to swap ${shiftDescription}.`;

      await sendPushNotifications(tokens, title, body, {
        swap_id: record.id,
        shift_id: record.shift_id,
      });
      await logNotifications(employerIds, title, body, "swap_needs_approval");
    }
  }

  // Notify the target employee (if specified)
  if (record.target_employee_id) {
    const tokens = await getDeviceTokensForUsers([record.target_employee_id]);
    const title = "Swap Offered to You";
    const body = `${requesterName} wants to swap ${shiftDescription} with you.`;

    await sendPushNotifications(tokens, title, body, {
      swap_id: record.id,
      shift_id: record.shift_id,
    });
    await logNotifications([record.target_employee_id], title, body, "swap_requested");
    return new Response("OK", { status: 200 });
  }

  // Open swap: notify all employees at the same location/shift role
  // For simplicity, notify all employees in the org (excluding the requester)
  const { data: employees } = await supabase
    .from("profiles")
    .select("id")
    .eq("organization_id", shift.organization_id)
    .eq("role", "employee")
    .neq("id", record.requesting_employee_id);

  if (employees && employees.length > 0) {
    const employeeIds = employees.map((e: { id: string }) => e.id);
    const tokens = await getDeviceTokensForUsers(employeeIds);
    const title = "Open Swap Available";
    const body = `${requesterName} is offering ${shiftDescription}. Anyone can take it.`;

    await sendPushNotifications(tokens, title, body, {
      swap_id: record.id,
      shift_id: record.shift_id,
    });
    await logNotifications(employeeIds, title, body, "swap_requested");
  }

  return new Response("OK", { status: 200 });
});
