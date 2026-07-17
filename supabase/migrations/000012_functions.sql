-- Function to atomically approve a swap request and reassign the shift
-- Called by the employer's approval action or by auto-approve logic
create or replace function approve_swap(swap_id uuid)
returns void
language plpgsql
security definer set search_path = public
as $$
declare
    v_shift_id uuid;
    v_target_id uuid;
    v_requesting_id uuid;
    v_org_id uuid;
    v_auto_approve boolean;
begin
    select shift_id, target_employee_id, requesting_employee_id
    into v_shift_id, v_target_id, v_requesting_id
    from swap_requests
    where id = swap_id and status = 'accepted';

    if not found then
        raise exception 'Swap request not found or not in accepted status';
    end if;

    select organization_id into v_org_id from shifts where id = v_shift_id;

    select auto_approve_swaps into v_auto_approve
    from organizations where id = v_org_id;

    -- Only allow if auto_approve is on (employer already approved via UI)
    -- or if the function caller has already set status to employer_approved
    if v_auto_approve then
        update swap_requests set status = 'employer_approved', updated_at = now() where id = swap_id;
    end if;

    -- Reassign the shift atomically
    update shifts
    set assigned_to = v_target_id, status = 'scheduled', updated_at = now()
    where id = v_shift_id and status = 'swap_pending';

    if not found then
        raise exception 'Shift not found or not in swap_pending status';
    end if;
end;
$$;

-- Function to request a swap (atomically updates shift status)
create or replace function request_swap(
    p_shift_id uuid,
    p_target_employee_id uuid default null
)
returns uuid
language plpgsql
security definer set search_path = public
as $$
declare
    v_request_id uuid;
begin
    -- Verify the shift is assigned to the requesting employee and is scheduled
    if not exists (
        select 1 from shifts
        where id = p_shift_id
        and assigned_to = auth.uid()
        and status = 'scheduled'
    ) then
        raise exception 'Shift not found, not assigned to you, or not in scheduled status';
    end if;

    -- Verify no active swap request exists for this shift
    if exists (
        select 1 from swap_requests
        where shift_id = p_shift_id
        and status in ('pending', 'accepted')
    ) then
        raise exception 'An active swap request already exists for this shift';
    end if;

    -- Create the swap request
    insert into swap_requests (shift_id, requesting_employee_id, target_employee_id, status)
    values (p_shift_id, auth.uid(), p_target_employee_id, 'pending')
    returning id into v_request_id;

    -- Update shift status
    update shifts set status = 'swap_pending', updated_at = now()
    where id = p_shift_id;

    return v_request_id;
end;
$$;

-- Function for employee to accept a swap
create or replace function accept_swap(p_swap_id uuid)
returns void
language plpgsql
security definer set search_path = public
as $$
declare
    v_shift_id uuid;
    v_target_id uuid;
    v_org_id uuid;
    v_auto_approve boolean;
begin
    select shift_id, target_employee_id
    into v_shift_id, v_target_id
    from swap_requests
    where id = p_swap_id and status = 'pending';

    if not found then
        raise exception 'Swap request not found or not pending';
    end if;

    -- Verify the accepting employee is the target (or is any employee if target is null)
    if v_target_id is not null and v_target_id != auth.uid() then
        raise exception 'This swap was offered to a specific employee';
    end if;

    -- For open swaps (target is null), assign the accepting employee as target
    if v_target_id is null then
        update swap_requests set target_employee_id = auth.uid() where id = p_swap_id;
    end if;

    -- Mark as accepted
    update swap_requests set status = 'accepted', updated_at = now() where id = p_swap_id;

    -- Check if auto-approve is on
    select s.organization_id into v_org_id from shifts s where s.id = v_shift_id;
    select auto_approve_swaps into v_auto_approve from organizations where id = v_org_id;

    if v_auto_approve then
        -- Atomically approve and reassign
        perform approve_swap(p_swap_id);
    end if;
end;
$$;
