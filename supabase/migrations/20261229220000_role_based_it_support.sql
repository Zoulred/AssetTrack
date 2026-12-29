-- Inventra roles and employee support workflows.
-- Run after the existing device ownership and trash migrations.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS role text NOT NULL DEFAULT 'employee',
  ADD COLUMN IF NOT EXISTS department text,
  ADD COLUMN IF NOT EXISTS position text,
  ADD COLUMN IF NOT EXISTS avatar_url text,
  ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

ALTER TABLE public.devices
  ADD COLUMN IF NOT EXISTS assigned_to uuid,
  ADD COLUMN IF NOT EXISTS purchase_price numeric(12, 2),
  ADD COLUMN IF NOT EXISTS qr_code_identifier text,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

ALTER TABLE public.profiles
  ALTER COLUMN role DROP DEFAULT;

DO $$
DECLARE
  constraint_name text;
BEGIN
  FOR constraint_name IN
    SELECT conname
    FROM pg_constraint
    WHERE conrelid = 'public.profiles'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) ILIKE '%role%'
      AND conname <> 'profiles_role_inventra_check'
  LOOP
    EXECUTE format('ALTER TABLE public.profiles DROP CONSTRAINT %I', constraint_name);
  END LOOP;
END;
$$;

ALTER TABLE public.profiles
  ALTER COLUMN role TYPE text USING role::text;

UPDATE public.profiles
SET role = 'employee'
WHERE role IS NULL OR role NOT IN ('admin', 'employee');

ALTER TABLE public.profiles
  ALTER COLUMN role SET DEFAULT 'employee',
  ALTER COLUMN role SET NOT NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conrelid = 'public.profiles'::regclass
      AND conname = 'profiles_role_inventra_check'
  ) THEN
    ALTER TABLE public.profiles
      ADD CONSTRAINT profiles_role_inventra_check
      CHECK (role IN ('admin', 'employee'));
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conrelid = 'public.devices'::regclass
      AND conname = 'devices_assigned_to_profiles_fkey'
  ) THEN
    ALTER TABLE public.devices
      ADD CONSTRAINT devices_assigned_to_profiles_fkey
      FOREIGN KEY (assigned_to) REFERENCES public.profiles(id)
      ON DELETE SET NULL;
  END IF;
END;
$$;

CREATE INDEX IF NOT EXISTS devices_assigned_to_idx
  ON public.devices (assigned_to)
  WHERE assigned_to IS NOT NULL;

CREATE TABLE IF NOT EXISTS public.device_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  device_id uuid NOT NULL REFERENCES public.devices(id) ON DELETE CASCADE,
  employee_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  assigned_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  assigned_at timestamptz NOT NULL DEFAULT now(),
  returned_at timestamptz,
  assignment_notes text
);

CREATE UNIQUE INDEX IF NOT EXISTS device_assignments_one_active_per_device
  ON public.device_assignments (device_id)
  WHERE returned_at IS NULL;
CREATE INDEX IF NOT EXISTS device_assignments_employee_idx
  ON public.device_assignments (employee_id, assigned_at DESC);

CREATE TABLE IF NOT EXISTS public.support_tickets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_number text NOT NULL UNIQUE DEFAULT
    ('INV-' || to_char(now(), 'YYYYMMDD') || '-' ||
      upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8))),
  employee_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  device_id uuid REFERENCES public.devices(id) ON DELETE SET NULL,
  title text NOT NULL,
  category text NOT NULL DEFAULT 'Other',
  description text NOT NULL,
  priority text NOT NULL DEFAULT 'normal'
    CHECK (priority IN ('low', 'normal', 'high', 'urgent')),
  status text NOT NULL DEFAULT 'open'
    CHECK (status IN ('open', 'in_progress', 'waiting_for_employee', 'resolved', 'closed')),
  assigned_technician_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  resolution_details text,
  resolved_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS support_tickets_employee_idx
  ON public.support_tickets (employee_id, created_at DESC);
CREATE INDEX IF NOT EXISTS support_tickets_status_idx
  ON public.support_tickets (status, priority, created_at DESC);

CREATE TABLE IF NOT EXISTS public.ticket_updates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id uuid NOT NULL REFERENCES public.support_tickets(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  message text NOT NULL,
  attachment_url text,
  is_internal boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS ticket_updates_ticket_idx
  ON public.ticket_updates (ticket_id, created_at);

CREATE TABLE IF NOT EXISTS public.device_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  employee_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  requested_category text NOT NULL,
  device_type text NOT NULL,
  reason text NOT NULL,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'approved', 'rejected', 'cancelled', 'fulfilled')),
  reviewed_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  review_notes text,
  fulfilled_device_id uuid REFERENCES public.devices(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS device_requests_employee_idx
  ON public.device_requests (employee_id, created_at DESC);
CREATE INDEX IF NOT EXISTS device_requests_status_idx
  ON public.device_requests (status, created_at DESC);

CREATE TABLE IF NOT EXISTS public.maintenance_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  employee_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  device_id uuid NOT NULL REFERENCES public.devices(id) ON DELETE RESTRICT,
  maintenance_type text NOT NULL DEFAULT 'Repair',
  description text NOT NULL,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'approved', 'in_progress', 'rejected', 'completed', 'cancelled')),
  reviewed_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  review_notes text,
  scheduled_date date,
  maintenance_record_id uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conrelid = 'public.maintenance_requests'::regclass
      AND conname = 'maintenance_requests_record_fkey'
  ) THEN
    ALTER TABLE public.maintenance_requests
      ADD CONSTRAINT maintenance_requests_record_fkey
      FOREIGN KEY (maintenance_record_id)
      REFERENCES public.maintenance_records(id) ON DELETE SET NULL;
  END IF;
END;
$$;

CREATE INDEX IF NOT EXISTS maintenance_requests_employee_idx
  ON public.maintenance_requests (employee_id, created_at DESC);
CREATE INDEX IF NOT EXISTS maintenance_requests_status_idx
  ON public.maintenance_requests (status, created_at DESC);

CREATE TABLE IF NOT EXISTS public.notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title text NOT NULL,
  message text NOT NULL,
  type text NOT NULL,
  related_record_id uuid,
  is_read boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.notifications
  ADD COLUMN IF NOT EXISTS title text,
  ADD COLUMN IF NOT EXISTS message text,
  ADD COLUMN IF NOT EXISTS type text,
  ADD COLUMN IF NOT EXISTS related_record_id uuid,
  ADD COLUMN IF NOT EXISTS is_read boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT now();

CREATE INDEX IF NOT EXISTS notifications_user_unread_idx
  ON public.notifications (user_id, created_at DESC)
  WHERE is_read = false;

CREATE TABLE IF NOT EXISTS public.activity_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  action text NOT NULL,
  description text NOT NULL,
  entity_type text NOT NULL,
  entity_id uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS activity_logs_created_at_idx
  ON public.activity_logs (created_at DESC);
CREATE INDEX IF NOT EXISTS activity_logs_entity_idx
  ON public.activity_logs (entity_type, entity_id, created_at DESC);

CREATE OR REPLACE FUNCTION public.inventra_is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = 'admin'
      AND p.is_active
  );
$$;

REVOKE ALL ON FUNCTION public.inventra_is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.inventra_is_admin() TO authenticated;

CREATE OR REPLACE FUNCTION public.inventra_is_active_user()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.is_active
  );
$$;

REVOKE ALL ON FUNCTION public.inventra_is_active_user() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.inventra_is_active_user() TO authenticated;

CREATE OR REPLACE FUNCTION public.inventra_guard_profile_changes()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.role := 'employee';
    RETURN NEW;
  END IF;

  IF NEW.id IS DISTINCT FROM OLD.id THEN
    RAISE EXCEPTION 'A profile owner cannot be changed.';
  END IF;

  IF (NEW.role IS DISTINCT FROM OLD.role
      OR NEW.is_active IS DISTINCT FROM OLD.is_active)
     AND current_setting('inventra.allow_profile_admin_change', true) IS DISTINCT FROM 'on'
     AND NOT (current_user = 'postgres' AND session_user = 'postgres') THEN
    RAISE EXCEPTION 'Use the authorized Admin account-management operation.';
  END IF;

  IF OLD.role = 'admin' AND OLD.is_active
     AND (NEW.role <> 'admin' OR NOT NEW.is_active)
     AND (SELECT count(*) FROM public.profiles
          WHERE role = 'admin' AND is_active) <= 1 THEN
    RAISE EXCEPTION 'The last active Admin cannot be demoted or deactivated.';
  END IF;

  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS inventra_guard_profile_changes ON public.profiles;
CREATE TRIGGER inventra_guard_profile_changes
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.inventra_guard_profile_changes();

CREATE OR REPLACE FUNCTION public.inventra_force_employee_profile()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  PERFORM set_config('inventra.allow_profile_admin_change', 'on', true);
  INSERT INTO public.profiles (id, email, full_name, role, is_active)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data ->> 'full_name', ''),
    'employee',
    true
  )
  ON CONFLICT (id) DO UPDATE
    SET email = EXCLUDED.email,
        role = 'employee',
        is_active = true;
  PERFORM set_config('inventra.allow_profile_admin_change', 'off', true);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS zzz_inventra_force_employee_profile ON auth.users;
CREATE TRIGGER zzz_inventra_force_employee_profile
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.inventra_force_employee_profile();

CREATE OR REPLACE FUNCTION public.inventra_admin_set_role(
  p_user_id uuid,
  p_role text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  target_role text;
BEGIN
  IF NOT public.inventra_is_admin() THEN
    RAISE EXCEPTION 'Only an active Admin can change account roles.';
  END IF;
  IF p_role NOT IN ('admin', 'employee') THEN
    RAISE EXCEPTION 'Role must be admin or employee.';
  END IF;
  IF p_user_id = (SELECT auth.uid()) THEN
    RAISE EXCEPTION 'You cannot change your own role.';
  END IF;

  SELECT role INTO target_role
  FROM public.profiles
  WHERE id = p_user_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The target profile does not exist.';
  END IF;
  IF target_role = p_role THEN
    RETURN;
  END IF;

  PERFORM set_config('inventra.allow_profile_admin_change', 'on', true);
  UPDATE public.profiles SET role = p_role WHERE id = p_user_id;
  PERFORM set_config('inventra.allow_profile_admin_change', 'off', true);

  INSERT INTO public.activity_logs
    (user_id, action, description, entity_type, entity_id)
  VALUES (
    (SELECT auth.uid()),
    'account_role_changed',
    'Changed account role to ' || p_role,
    'profile',
    p_user_id
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.inventra_admin_set_active(
  p_user_id uuid,
  p_is_active boolean
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  target_role text;
BEGIN
  IF NOT public.inventra_is_admin() THEN
    RAISE EXCEPTION 'Only an active Admin can change account status.';
  END IF;
  IF p_user_id = (SELECT auth.uid()) AND NOT p_is_active THEN
    RAISE EXCEPTION 'You cannot deactivate your own account.';
  END IF;

  SELECT role INTO target_role
  FROM public.profiles
  WHERE id = p_user_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The target profile does not exist.';
  END IF;
  IF target_role = 'admin' AND NOT p_is_active
     AND (SELECT count(*) FROM public.profiles
          WHERE role = 'admin' AND is_active) <= 1 THEN
    RAISE EXCEPTION 'The last active Admin cannot be deactivated.';
  END IF;

  PERFORM set_config('inventra.allow_profile_admin_change', 'on', true);
  UPDATE public.profiles SET is_active = p_is_active WHERE id = p_user_id;
  PERFORM set_config('inventra.allow_profile_admin_change', 'off', true);

  INSERT INTO public.activity_logs
    (user_id, action, description, entity_type, entity_id)
  VALUES (
    (SELECT auth.uid()),
    CASE WHEN p_is_active THEN 'account_activated' ELSE 'account_deactivated' END,
    CASE WHEN p_is_active THEN 'Activated an account' ELSE 'Deactivated an account' END,
    'profile',
    p_user_id
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.inventra_admin_assign_device(
  p_device_id uuid,
  p_employee_id uuid,
  p_notes text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  assignment_id uuid;
  employee_name text;
BEGIN
  IF NOT public.inventra_is_admin() THEN
    RAISE EXCEPTION 'Only an active Admin can assign devices.';
  END IF;
  SELECT full_name INTO employee_name
  FROM public.profiles
  WHERE id = p_employee_id AND role = 'employee' AND is_active;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Choose an active Employee account.';
  END IF;
  PERFORM 1 FROM public.devices
  WHERE id = p_device_id AND deleted_at IS NULL
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The active device does not exist.';
  END IF;

  UPDATE public.device_assignments
  SET returned_at = now()
  WHERE device_id = p_device_id AND returned_at IS NULL;

  INSERT INTO public.device_assignments
    (device_id, employee_id, assigned_by, assignment_notes)
  VALUES (p_device_id, p_employee_id, (SELECT auth.uid()), p_notes)
  RETURNING id INTO assignment_id;

  UPDATE public.devices
  SET assigned_to = p_employee_id,
      assigned_employee = employee_name
  WHERE id = p_device_id;
  RETURN assignment_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.inventra_admin_unassign_device(
  p_device_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT public.inventra_is_admin() THEN
    RAISE EXCEPTION 'Only an active Admin can unassign devices.';
  END IF;

  UPDATE public.device_assignments
  SET returned_at = now()
  WHERE device_id = p_device_id AND returned_at IS NULL;
  UPDATE public.devices
  SET assigned_to = NULL, assigned_employee = NULL
  WHERE id = p_device_id AND deleted_at IS NULL;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The active device does not exist.';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.inventra_admin_fulfill_device_request(
  p_request_id uuid,
  p_device_id uuid
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  request_row public.device_requests%ROWTYPE;
  assignment_id uuid;
BEGIN
  IF NOT public.inventra_is_admin() THEN
    RAISE EXCEPTION 'Only an active Admin can fulfill device requests.';
  END IF;

  SELECT * INTO request_row
  FROM public.device_requests
  WHERE id = p_request_id AND status = 'approved'
    AND fulfilled_device_id IS NULL
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The request must be approved and not already fulfilled.';
  END IF;

  assignment_id := public.inventra_admin_assign_device(
    p_device_id,
    request_row.employee_id,
    'Fulfilled device request ' || request_row.id::text
  );
  UPDATE public.device_requests
  SET status = 'fulfilled',
      fulfilled_device_id = p_device_id,
      reviewed_by = (SELECT auth.uid())
  WHERE id = p_request_id;
  RETURN assignment_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.inventra_admin_review_maintenance_request(
  p_request_id uuid,
  p_status text,
  p_notes text DEFAULT NULL,
  p_scheduled_date date DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  request_row public.maintenance_requests%ROWTYPE;
  record_id uuid;
  record_status text;
BEGIN
  IF NOT public.inventra_is_admin() THEN
    RAISE EXCEPTION 'Only an active Admin can review maintenance requests.';
  END IF;
  IF p_status NOT IN ('approved', 'in_progress', 'rejected', 'completed') THEN
    RAISE EXCEPTION 'Unsupported maintenance request status.';
  END IF;

  SELECT * INTO request_row
  FROM public.maintenance_requests
  WHERE id = p_request_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The maintenance request does not exist.';
  END IF;

  record_id := request_row.maintenance_record_id;
  IF p_status = 'approved' AND record_id IS NULL THEN
    INSERT INTO public.maintenance_records (
      device_id,
      maintenance_date,
      maintenance_type,
      issue_description,
      diagnosis,
      action_taken,
      replacement_parts,
      technician_name,
      maintenance_cost,
      status,
      remarks,
      created_by
    )
    VALUES (
      request_row.device_id,
      COALESCE(p_scheduled_date, CURRENT_DATE),
      request_row.maintenance_type,
      request_row.description,
      '',
      '',
      '',
      (SELECT full_name FROM public.profiles WHERE id = (SELECT auth.uid())),
      0,
      'Pending',
      COALESCE(p_notes, ''),
      (SELECT auth.uid())
    )
    RETURNING id INTO record_id;
  END IF;

  record_status := CASE p_status
    WHEN 'approved' THEN 'Pending'
    WHEN 'in_progress' THEN 'In Progress'
    WHEN 'completed' THEN 'Completed'
    ELSE NULL
  END;
  IF record_id IS NOT NULL AND record_status IS NOT NULL THEN
    UPDATE public.maintenance_records
    SET status = record_status
    WHERE id = record_id;
  END IF;

  UPDATE public.maintenance_requests
  SET status = p_status,
      reviewed_by = (SELECT auth.uid()),
      review_notes = p_notes,
      scheduled_date = COALESCE(p_scheduled_date, scheduled_date),
      maintenance_record_id = record_id
  WHERE id = p_request_id;
  RETURN record_id;
END;
$$;

REVOKE ALL ON FUNCTION public.inventra_admin_set_role(uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.inventra_admin_set_active(uuid, boolean) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.inventra_admin_assign_device(uuid, uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.inventra_admin_unassign_device(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.inventra_admin_fulfill_device_request(uuid, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.inventra_admin_review_maintenance_request(uuid, text, text, date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.inventra_admin_set_role(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.inventra_admin_set_active(uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.inventra_admin_assign_device(uuid, uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.inventra_admin_unassign_device(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.inventra_admin_fulfill_device_request(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.inventra_admin_review_maintenance_request(uuid, text, text, date) TO authenticated;

CREATE OR REPLACE FUNCTION public.inventra_log_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  changed_id uuid;
  operation text := lower(TG_OP);
BEGIN
  IF TG_OP = 'DELETE' THEN
    changed_id := (to_jsonb(OLD) ->> 'id')::uuid;
  ELSE
    changed_id := (to_jsonb(NEW) ->> 'id')::uuid;
  END IF;

  INSERT INTO public.activity_logs
    (user_id, action, description, entity_type, entity_id)
  VALUES (
    (SELECT auth.uid()),
    TG_TABLE_NAME || '_' || operation,
    initcap(replace(TG_TABLE_NAME, '_', ' ')) || ' ' || operation,
    TG_TABLE_NAME,
    changed_id
  );
  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.inventra_notify_changes()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  recipient_id uuid;
  ticket_employee uuid;
BEGIN
  IF TG_TABLE_NAME = 'support_tickets' AND TG_OP = 'INSERT' THEN
    INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
    SELECT id, 'New support ticket', 'A new support ticket needs review.', 'ticket_created', NEW.id
    FROM public.profiles
    WHERE role = 'admin' AND is_active;
  ELSIF TG_TABLE_NAME = 'support_tickets'
        AND OLD.status IS DISTINCT FROM NEW.status THEN
    INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
    VALUES (NEW.employee_id, 'Ticket updated',
      'Ticket ' || NEW.ticket_number || ' is now ' || replace(NEW.status, '_', ' ') || '.',
      'ticket_status', NEW.id);
  ELSIF TG_TABLE_NAME = 'ticket_updates' AND TG_OP = 'INSERT'
        AND NOT NEW.is_internal THEN
    SELECT employee_id INTO ticket_employee
    FROM public.support_tickets WHERE id = NEW.ticket_id;
    IF ticket_employee IS NOT NULL AND ticket_employee <> NEW.user_id THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      VALUES (ticket_employee, 'New ticket response', 'A new response was added to your ticket.',
        'ticket_response', NEW.ticket_id);
    END IF;
  ELSIF TG_TABLE_NAME = 'device_requests' AND TG_OP = 'INSERT' THEN
    INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
    SELECT id, 'New device request', 'A device request needs review.', 'device_request_created', NEW.id
    FROM public.profiles
    WHERE role = 'admin' AND is_active;
  ELSIF TG_TABLE_NAME = 'device_requests'
        AND OLD.status IS DISTINCT FROM NEW.status THEN
    INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
    VALUES (NEW.employee_id, 'Device request updated',
      'Your device request is ' || replace(NEW.status, '_', ' ') || '.',
      'device_request_status', NEW.id);
  ELSIF TG_TABLE_NAME = 'maintenance_requests' AND TG_OP = 'INSERT' THEN
    INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
    SELECT id, 'New maintenance request', 'A maintenance request needs review.',
      'maintenance_request_created', NEW.id
    FROM public.profiles
    WHERE role = 'admin' AND is_active;
  ELSIF TG_TABLE_NAME = 'maintenance_requests'
        AND OLD.status IS DISTINCT FROM NEW.status THEN
    INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
    VALUES (NEW.employee_id, 'Maintenance request updated',
      'Your maintenance request is ' || replace(NEW.status, '_', ' ') || '.',
      'maintenance_request_status', NEW.id);
  ELSIF TG_TABLE_NAME = 'device_assignments' AND TG_OP = 'INSERT' THEN
    INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
    VALUES (NEW.employee_id, 'Device assigned', 'A device has been assigned to you.',
      'device_assigned', NEW.device_id);
  END IF;
  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.inventra_touch_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.inventra_guard_employee_workflows()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF public.inventra_is_admin() THEN
    RETURN NEW;
  END IF;

  IF TG_TABLE_NAME = 'support_tickets' THEN
    IF TG_OP = 'UPDATE' THEN
      RAISE EXCEPTION 'Only an Admin can update a support ticket.';
    END IF;
    IF NEW.employee_id <> (SELECT auth.uid())
       OR NEW.status <> 'open'
       OR NEW.priority <> 'normal'
       OR NEW.assigned_technician_id IS NOT NULL
       OR NEW.resolution_details IS NOT NULL
       OR NEW.resolved_at IS NOT NULL THEN
      RAISE EXCEPTION 'Employees can only submit a new standard support ticket for themselves.';
    END IF;
    IF NEW.device_id IS NOT NULL AND NOT EXISTS (
      SELECT 1 FROM public.devices d
      WHERE d.id = NEW.device_id AND d.assigned_to = (SELECT auth.uid())
        AND d.deleted_at IS NULL
    ) THEN
      RAISE EXCEPTION 'Choose one of your currently assigned devices.';
    END IF;
  ELSIF TG_TABLE_NAME = 'device_requests'
      OR TG_TABLE_NAME = 'maintenance_requests' THEN
    IF TG_OP = 'INSERT' THEN
      IF NEW.employee_id <> (SELECT auth.uid())
         OR NEW.status <> 'pending'
         OR NEW.reviewed_by IS NOT NULL
         OR NEW.review_notes IS NOT NULL THEN
        RAISE EXCEPTION 'Employees can only submit pending requests for themselves.';
      END IF;
      IF TG_TABLE_NAME = 'device_requests'
         AND NEW.fulfilled_device_id IS NOT NULL THEN
        RAISE EXCEPTION 'Employees cannot fulfill device requests.';
      END IF;
      IF TG_TABLE_NAME = 'maintenance_requests'
         AND (NEW.scheduled_date IS NOT NULL OR NEW.maintenance_record_id IS NOT NULL) THEN
        RAISE EXCEPTION 'Employees cannot schedule or complete maintenance.';
      END IF;
    ELSE
      IF OLD.employee_id <> (SELECT auth.uid())
         OR OLD.status <> 'pending'
         OR NEW.employee_id IS DISTINCT FROM OLD.employee_id
         OR NEW.reviewed_by IS DISTINCT FROM OLD.reviewed_by
         OR NEW.review_notes IS DISTINCT FROM OLD.review_notes
         OR NEW.status <> 'cancelled' THEN
        RAISE EXCEPTION 'Employees can only cancel their own pending requests.';
      END IF;
      IF TG_TABLE_NAME = 'device_requests'
         AND (NEW.requested_category IS DISTINCT FROM OLD.requested_category
           OR NEW.device_type IS DISTINCT FROM OLD.device_type
           OR NEW.reason IS DISTINCT FROM OLD.reason
           OR NEW.fulfilled_device_id IS DISTINCT FROM OLD.fulfilled_device_id) THEN
        RAISE EXCEPTION 'Employees cannot change reviewed device request details.';
      END IF;
      IF TG_TABLE_NAME = 'maintenance_requests'
         AND (NEW.device_id IS DISTINCT FROM OLD.device_id
           OR NEW.maintenance_type IS DISTINCT FROM OLD.maintenance_type
           OR NEW.description IS DISTINCT FROM OLD.description
           OR NEW.scheduled_date IS DISTINCT FROM OLD.scheduled_date
           OR NEW.maintenance_record_id IS DISTINCT FROM OLD.maintenance_record_id) THEN
        RAISE EXCEPTION 'Employees cannot change reviewed maintenance request details.';
      END IF;
    END IF;
  ELSIF TG_TABLE_NAME = 'notifications' AND TG_OP = 'UPDATE' THEN
    IF OLD.user_id <> (SELECT auth.uid())
       OR NEW.id IS DISTINCT FROM OLD.id
       OR NEW.user_id IS DISTINCT FROM OLD.user_id
       OR NEW.title IS DISTINCT FROM OLD.title
       OR NEW.message IS DISTINCT FROM OLD.message
       OR NEW.type IS DISTINCT FROM OLD.type
       OR NEW.related_record_id IS DISTINCT FROM OLD.related_record_id
       OR NEW.created_at IS DISTINCT FROM OLD.created_at
       OR NEW.is_read IS DISTINCT FROM true THEN
      RAISE EXCEPTION 'Users can only mark their own notifications as read.';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS inventra_guard_employee_ticket ON public.support_tickets;
CREATE TRIGGER inventra_guard_employee_ticket
  BEFORE INSERT OR UPDATE ON public.support_tickets
  FOR EACH ROW EXECUTE FUNCTION public.inventra_guard_employee_workflows();
DROP TRIGGER IF EXISTS inventra_guard_employee_device_request ON public.device_requests;
CREATE TRIGGER inventra_guard_employee_device_request
  BEFORE INSERT OR UPDATE ON public.device_requests
  FOR EACH ROW EXECUTE FUNCTION public.inventra_guard_employee_workflows();
DROP TRIGGER IF EXISTS inventra_guard_employee_maintenance_request ON public.maintenance_requests;
CREATE TRIGGER inventra_guard_employee_maintenance_request
  BEFORE INSERT OR UPDATE ON public.maintenance_requests
  FOR EACH ROW EXECUTE FUNCTION public.inventra_guard_employee_workflows();
DROP TRIGGER IF EXISTS inventra_guard_notification_update ON public.notifications;
CREATE TRIGGER inventra_guard_notification_update
  BEFORE UPDATE ON public.notifications
  FOR EACH ROW EXECUTE FUNCTION public.inventra_guard_employee_workflows();

DROP TRIGGER IF EXISTS inventra_touch_profiles ON public.profiles;
CREATE TRIGGER inventra_touch_profiles BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.inventra_touch_updated_at();
DROP TRIGGER IF EXISTS inventra_touch_devices ON public.devices;
CREATE TRIGGER inventra_touch_devices BEFORE UPDATE ON public.devices
  FOR EACH ROW EXECUTE FUNCTION public.inventra_touch_updated_at();

DO $$
DECLARE
  table_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY[
    'support_tickets', 'device_requests', 'maintenance_requests'
  ] LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS inventra_touch_updated_at ON public.%I', table_name);
    EXECUTE format(
      'CREATE TRIGGER inventra_touch_updated_at BEFORE UPDATE ON public.%I '
      'FOR EACH ROW EXECUTE FUNCTION public.inventra_touch_updated_at()',
      table_name
    );
    EXECUTE format('DROP TRIGGER IF EXISTS inventra_log_change ON public.%I', table_name);
    EXECUTE format(
      'CREATE TRIGGER inventra_log_change AFTER INSERT OR UPDATE OR DELETE ON public.%I '
      'FOR EACH ROW EXECUTE FUNCTION public.inventra_log_change()',
      table_name
    );
    EXECUTE format('DROP TRIGGER IF EXISTS inventra_notify_changes ON public.%I', table_name);
    EXECUTE format(
      'CREATE TRIGGER inventra_notify_changes AFTER INSERT OR UPDATE ON public.%I '
      'FOR EACH ROW EXECUTE FUNCTION public.inventra_notify_changes()',
      table_name
    );
  END LOOP;
END;
$$;

DROP TRIGGER IF EXISTS inventra_log_device_assignments ON public.device_assignments;
CREATE TRIGGER inventra_log_device_assignments
  AFTER INSERT OR UPDATE OR DELETE ON public.device_assignments
  FOR EACH ROW EXECUTE FUNCTION public.inventra_log_change();
DROP TRIGGER IF EXISTS inventra_notify_assignments ON public.device_assignments;
CREATE TRIGGER inventra_notify_assignments
  AFTER INSERT ON public.device_assignments
  FOR EACH ROW EXECUTE FUNCTION public.inventra_notify_changes();
DROP TRIGGER IF EXISTS inventra_log_devices ON public.devices;
CREATE TRIGGER inventra_log_devices
  AFTER INSERT OR UPDATE OR DELETE ON public.devices
  FOR EACH ROW EXECUTE FUNCTION public.inventra_log_change();
DROP TRIGGER IF EXISTS inventra_log_maintenance_records ON public.maintenance_records;
CREATE TRIGGER inventra_log_maintenance_records
  AFTER INSERT OR UPDATE OR DELETE ON public.maintenance_records
  FOR EACH ROW EXECUTE FUNCTION public.inventra_log_change();
DROP TRIGGER IF EXISTS inventra_notify_ticket_updates ON public.ticket_updates;
CREATE TRIGGER inventra_notify_ticket_updates
  AFTER INSERT ON public.ticket_updates
  FOR EACH ROW EXECUTE FUNCTION public.inventra_notify_changes();
DROP TRIGGER IF EXISTS inventra_log_ticket_updates ON public.ticket_updates;
CREATE TRIGGER inventra_log_ticket_updates
  AFTER INSERT OR UPDATE OR DELETE ON public.ticket_updates
  FOR EACH ROW EXECUTE FUNCTION public.inventra_log_change();

GRANT USAGE ON SCHEMA public TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.profiles TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.devices TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.maintenance_records TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.device_assignments TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.support_tickets TO authenticated;
GRANT SELECT, INSERT ON public.ticket_updates TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.device_requests TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.maintenance_requests TO authenticated;
GRANT SELECT, UPDATE ON public.notifications TO authenticated;
GRANT SELECT ON public.activity_logs TO authenticated;
REVOKE INSERT, DELETE ON public.notifications, public.activity_logs
  FROM anon, authenticated;
REVOKE DELETE ON public.devices, public.profiles, public.maintenance_records,
  public.device_assignments, public.support_tickets, public.ticket_updates,
  public.device_requests, public.maintenance_requests, public.notifications,
  public.activity_logs FROM anon, authenticated;

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.maintenance_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.device_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.support_tickets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ticket_updates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.device_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.maintenance_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.activity_logs ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE
  table_name text;
  policy_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY[
    'profiles', 'devices', 'maintenance_records', 'device_assignments',
    'support_tickets', 'ticket_updates', 'device_requests',
    'maintenance_requests', 'notifications', 'activity_logs'
  ] LOOP
    FOR policy_name IN
      SELECT p.policyname
      FROM pg_policies p
      WHERE p.schemaname = 'public'
        AND p.tablename = table_name
    LOOP
      EXECUTE format('DROP POLICY %I ON public.%I', policy_name, table_name);
    END LOOP;
  END LOOP;
END;
$$;

DO $$
DECLARE
  table_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY[
    'devices', 'maintenance_records', 'device_assignments',
    'support_tickets', 'ticket_updates', 'device_requests',
    'maintenance_requests', 'notifications', 'activity_logs'
  ] LOOP
    EXECUTE format('DROP POLICY IF EXISTS inventra_active_user_guard ON public.%I', table_name);
    EXECUTE format(
      'CREATE POLICY inventra_active_user_guard ON public.%I AS RESTRICTIVE '
      'FOR ALL TO authenticated USING (public.inventra_is_active_user()) '
      'WITH CHECK (public.inventra_is_active_user())',
      table_name
    );
  END LOOP;
END;
$$;

DROP POLICY IF EXISTS devices_active_or_creator_select ON public.devices;
DROP POLICY IF EXISTS devices_creator_update ON public.devices;
DROP POLICY IF EXISTS devices_creator_update_guard ON public.devices;
DROP POLICY IF EXISTS inventra_profiles_select ON public.profiles;
DROP POLICY IF EXISTS inventra_profiles_select_guard ON public.profiles;
DROP POLICY IF EXISTS inventra_profiles_update ON public.profiles;
DROP POLICY IF EXISTS inventra_profiles_update_guard ON public.profiles;
CREATE POLICY inventra_profiles_select ON public.profiles
  FOR SELECT TO authenticated
  USING (id = (SELECT auth.uid()) OR public.inventra_is_admin());
CREATE POLICY inventra_profiles_select_guard ON public.profiles AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (id = (SELECT auth.uid()) OR public.inventra_is_admin());
CREATE POLICY inventra_profiles_update ON public.profiles
  FOR UPDATE TO authenticated
  USING (id = (SELECT auth.uid()) OR public.inventra_is_admin())
  WITH CHECK (id = (SELECT auth.uid()) OR public.inventra_is_admin());
CREATE POLICY inventra_profiles_update_guard ON public.profiles AS RESTRICTIVE
  FOR UPDATE TO authenticated
  USING (id = (SELECT auth.uid()) OR public.inventra_is_admin())
  WITH CHECK (id = (SELECT auth.uid()) OR public.inventra_is_admin());

CREATE POLICY inventra_devices_select ON public.devices
  FOR SELECT TO authenticated
  USING (public.inventra_is_admin() OR
    (deleted_at IS NULL AND assigned_to = (SELECT auth.uid())));
CREATE POLICY inventra_devices_select_guard ON public.devices AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (public.inventra_is_admin() OR
    (deleted_at IS NULL AND assigned_to = (SELECT auth.uid())));
CREATE POLICY inventra_devices_insert ON public.devices
  FOR INSERT TO authenticated
  WITH CHECK (public.inventra_is_admin());
CREATE POLICY inventra_devices_insert_guard ON public.devices AS RESTRICTIVE
  FOR INSERT TO authenticated
  WITH CHECK (public.inventra_is_admin());
CREATE POLICY inventra_devices_update ON public.devices
  FOR UPDATE TO authenticated
  USING (public.inventra_is_admin())
  WITH CHECK (public.inventra_is_admin());
CREATE POLICY inventra_devices_update_guard ON public.devices AS RESTRICTIVE
  FOR UPDATE TO authenticated
  USING (public.inventra_is_admin())
  WITH CHECK (public.inventra_is_admin());

CREATE POLICY inventra_assignments_select ON public.device_assignments
  FOR SELECT TO authenticated
  USING (public.inventra_is_admin() OR employee_id = (SELECT auth.uid()));
CREATE POLICY inventra_assignments_select_guard ON public.device_assignments AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (public.inventra_is_admin() OR employee_id = (SELECT auth.uid()));
CREATE POLICY inventra_assignments_admin_write ON public.device_assignments
  FOR ALL TO authenticated
  USING (public.inventra_is_admin())
  WITH CHECK (public.inventra_is_admin());
CREATE POLICY inventra_assignments_admin_write_guard ON public.device_assignments AS RESTRICTIVE
  FOR INSERT TO authenticated WITH CHECK (public.inventra_is_admin());
CREATE POLICY inventra_assignments_admin_update_guard ON public.device_assignments AS RESTRICTIVE
  FOR UPDATE TO authenticated
  USING (public.inventra_is_admin())
  WITH CHECK (public.inventra_is_admin());

CREATE POLICY inventra_tickets_select ON public.support_tickets
  FOR SELECT TO authenticated
  USING (public.inventra_is_admin() OR employee_id = (SELECT auth.uid()));
CREATE POLICY inventra_tickets_select_guard ON public.support_tickets AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (public.inventra_is_admin() OR employee_id = (SELECT auth.uid()));
CREATE POLICY inventra_tickets_insert ON public.support_tickets
  FOR INSERT TO authenticated
  WITH CHECK (public.inventra_is_admin() OR employee_id = (SELECT auth.uid()));
CREATE POLICY inventra_tickets_insert_guard ON public.support_tickets AS RESTRICTIVE
  FOR INSERT TO authenticated
  WITH CHECK (public.inventra_is_admin() OR employee_id = (SELECT auth.uid()));
CREATE POLICY inventra_tickets_update ON public.support_tickets
  FOR UPDATE TO authenticated
  USING (public.inventra_is_admin())
  WITH CHECK (public.inventra_is_admin());
CREATE POLICY inventra_tickets_update_guard ON public.support_tickets AS RESTRICTIVE
  FOR UPDATE TO authenticated
  USING (public.inventra_is_admin())
  WITH CHECK (public.inventra_is_admin());

CREATE POLICY inventra_ticket_updates_select ON public.ticket_updates
  FOR SELECT TO authenticated
  USING (
    public.inventra_is_admin()
    OR (
      is_internal = false
      AND EXISTS (
        SELECT 1 FROM public.support_tickets t
        WHERE t.id = ticket_id AND t.employee_id = (SELECT auth.uid())
      )
    )
  );
CREATE POLICY inventra_ticket_updates_select_guard ON public.ticket_updates AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (
    public.inventra_is_admin()
    OR (
      is_internal = false
      AND EXISTS (
        SELECT 1 FROM public.support_tickets t
        WHERE t.id = ticket_id AND t.employee_id = (SELECT auth.uid())
      )
    )
  );
CREATE POLICY inventra_ticket_updates_insert ON public.ticket_updates
  FOR INSERT TO authenticated
  WITH CHECK (
    user_id = (SELECT auth.uid())
    AND (
      (public.inventra_is_admin())
      OR (
        is_internal = false
        AND EXISTS (
          SELECT 1 FROM public.support_tickets t
          WHERE t.id = ticket_id AND t.employee_id = (SELECT auth.uid())
        )
      )
    )
  );
CREATE POLICY inventra_ticket_updates_insert_guard ON public.ticket_updates AS RESTRICTIVE
  FOR INSERT TO authenticated
  WITH CHECK (
    user_id = (SELECT auth.uid())
    AND (public.inventra_is_admin() OR is_internal = false)
  );

CREATE POLICY inventra_device_requests_select ON public.device_requests
  FOR SELECT TO authenticated
  USING (public.inventra_is_admin() OR employee_id = (SELECT auth.uid()));
CREATE POLICY inventra_device_requests_select_guard ON public.device_requests AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (public.inventra_is_admin() OR employee_id = (SELECT auth.uid()));
CREATE POLICY inventra_device_requests_insert ON public.device_requests
  FOR INSERT TO authenticated
  WITH CHECK (employee_id = (SELECT auth.uid()) AND NOT public.inventra_is_admin());
CREATE POLICY inventra_device_requests_insert_guard ON public.device_requests AS RESTRICTIVE
  FOR INSERT TO authenticated
  WITH CHECK (employee_id = (SELECT auth.uid()) AND NOT public.inventra_is_admin());
CREATE POLICY inventra_device_requests_update ON public.device_requests
  FOR UPDATE TO authenticated
  USING (
    public.inventra_is_admin()
    OR (employee_id = (SELECT auth.uid()) AND status = 'pending')
  )
  WITH CHECK (
    public.inventra_is_admin()
    OR (employee_id = (SELECT auth.uid()) AND status = 'cancelled')
  );
CREATE POLICY inventra_device_requests_update_guard ON public.device_requests AS RESTRICTIVE
  FOR UPDATE TO authenticated
  USING (
    public.inventra_is_admin()
    OR (employee_id = (SELECT auth.uid()) AND status = 'pending')
  )
  WITH CHECK (
    public.inventra_is_admin()
    OR (employee_id = (SELECT auth.uid()) AND status = 'cancelled')
  );

CREATE POLICY inventra_maintenance_requests_select ON public.maintenance_requests
  FOR SELECT TO authenticated
  USING (public.inventra_is_admin() OR employee_id = (SELECT auth.uid()));
CREATE POLICY inventra_maintenance_requests_select_guard ON public.maintenance_requests AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (public.inventra_is_admin() OR employee_id = (SELECT auth.uid()));
CREATE POLICY inventra_maintenance_requests_insert ON public.maintenance_requests
  FOR INSERT TO authenticated
  WITH CHECK (
    employee_id = (SELECT auth.uid())
    AND EXISTS (
      SELECT 1 FROM public.devices d
      WHERE d.id = device_id AND d.assigned_to = (SELECT auth.uid())
        AND d.deleted_at IS NULL
    )
  );
CREATE POLICY inventra_maintenance_requests_insert_guard ON public.maintenance_requests AS RESTRICTIVE
  FOR INSERT TO authenticated
  WITH CHECK (
    public.inventra_is_admin()
    OR (
      employee_id = (SELECT auth.uid())
      AND EXISTS (
        SELECT 1 FROM public.devices d
        WHERE d.id = device_id AND d.assigned_to = (SELECT auth.uid())
          AND d.deleted_at IS NULL
      )
    )
  );
CREATE POLICY inventra_maintenance_requests_update ON public.maintenance_requests
  FOR UPDATE TO authenticated
  USING (
    public.inventra_is_admin()
    OR (employee_id = (SELECT auth.uid()) AND status = 'pending')
  )
  WITH CHECK (
    public.inventra_is_admin()
    OR (employee_id = (SELECT auth.uid()) AND status = 'cancelled')
  );
CREATE POLICY inventra_maintenance_requests_update_guard ON public.maintenance_requests AS RESTRICTIVE
  FOR UPDATE TO authenticated
  USING (
    public.inventra_is_admin()
    OR (employee_id = (SELECT auth.uid()) AND status = 'pending')
  )
  WITH CHECK (
    public.inventra_is_admin()
    OR (employee_id = (SELECT auth.uid()) AND status = 'cancelled')
  );

CREATE POLICY inventra_maintenance_records_select ON public.maintenance_records
  FOR SELECT TO authenticated
  USING (
    public.inventra_is_admin()
    OR EXISTS (
      SELECT 1 FROM public.devices d
      WHERE d.id = device_id AND d.assigned_to = (SELECT auth.uid())
        AND d.deleted_at IS NULL
    )
  );
CREATE POLICY inventra_maintenance_records_select_guard ON public.maintenance_records AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (
    public.inventra_is_admin()
    OR EXISTS (
      SELECT 1 FROM public.devices d
      WHERE d.id = device_id AND d.assigned_to = (SELECT auth.uid())
        AND d.deleted_at IS NULL
    )
  );
CREATE POLICY inventra_maintenance_records_admin_insert ON public.maintenance_records
  FOR INSERT TO authenticated WITH CHECK (public.inventra_is_admin());
CREATE POLICY inventra_maintenance_records_insert_guard ON public.maintenance_records AS RESTRICTIVE
  FOR INSERT TO authenticated WITH CHECK (public.inventra_is_admin());
CREATE POLICY inventra_maintenance_records_admin_update ON public.maintenance_records
  FOR UPDATE TO authenticated
  USING (public.inventra_is_admin()) WITH CHECK (public.inventra_is_admin());
CREATE POLICY inventra_maintenance_records_update_guard ON public.maintenance_records AS RESTRICTIVE
  FOR UPDATE TO authenticated
  USING (public.inventra_is_admin()) WITH CHECK (public.inventra_is_admin());

CREATE POLICY inventra_notifications_select ON public.notifications
  FOR SELECT TO authenticated USING (user_id = (SELECT auth.uid()));
CREATE POLICY inventra_notifications_select_guard ON public.notifications AS RESTRICTIVE
  FOR SELECT TO authenticated USING (user_id = (SELECT auth.uid()));
CREATE POLICY inventra_notifications_update ON public.notifications
  FOR UPDATE TO authenticated
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));
CREATE POLICY inventra_notifications_update_guard ON public.notifications AS RESTRICTIVE
  FOR UPDATE TO authenticated
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

CREATE POLICY inventra_activity_logs_select ON public.activity_logs
  FOR SELECT TO authenticated USING (public.inventra_is_admin());
CREATE POLICY inventra_activity_logs_select_guard ON public.activity_logs AS RESTRICTIVE
  FOR SELECT TO authenticated USING (public.inventra_is_admin());

-- Keep device photos private; the first 36 characters of the stored object
-- name are the device UUID used by DeviceService.
UPDATE storage.buckets
SET public = false
WHERE id = 'device-images';

DROP POLICY IF EXISTS inventra_device_images_select_guard ON storage.objects;
CREATE POLICY inventra_device_images_select_guard ON storage.objects AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (
    bucket_id <> 'device-images'
    OR public.inventra_is_admin()
    OR EXISTS (
      SELECT 1 FROM public.devices d
      WHERE d.id::text = substring(storage.objects.name FROM 1 FOR 36)
        AND d.assigned_to = (SELECT auth.uid())
        AND d.deleted_at IS NULL
    )
  );
DROP POLICY IF EXISTS inventra_device_images_insert_guard ON storage.objects;
CREATE POLICY inventra_device_images_insert_guard ON storage.objects AS RESTRICTIVE
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id <> 'device-images' OR public.inventra_is_admin());
DROP POLICY IF EXISTS inventra_device_images_update_guard ON storage.objects;
CREATE POLICY inventra_device_images_update_guard ON storage.objects AS RESTRICTIVE
  FOR UPDATE TO authenticated
  USING (bucket_id <> 'device-images' OR public.inventra_is_admin())
  WITH CHECK (bucket_id <> 'device-images' OR public.inventra_is_admin());

INSERT INTO storage.buckets (id, name, public, file_size_limit)
VALUES ('support-attachments', 'support-attachments', false, 10485760)
ON CONFLICT (id) DO UPDATE
SET public = false, file_size_limit = 10485760;

DROP POLICY IF EXISTS inventra_support_attachments_select ON storage.objects;
CREATE POLICY inventra_support_attachments_select ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'support-attachments'
    AND (
      public.inventra_is_admin()
      OR (storage.foldername(name))[1] = (SELECT auth.uid())::text
    )
  );
DROP POLICY IF EXISTS inventra_support_attachments_insert ON storage.objects;
CREATE POLICY inventra_support_attachments_insert ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'support-attachments'
    AND (
      public.inventra_is_admin()
      OR (storage.foldername(name))[1] = (SELECT auth.uid())::text
    )
  );
DROP POLICY IF EXISTS inventra_support_attachments_update ON storage.objects;
CREATE POLICY inventra_support_attachments_update ON storage.objects
  FOR UPDATE TO authenticated
  USING (
    bucket_id = 'support-attachments'
    AND (
      public.inventra_is_admin()
      OR (storage.foldername(name))[1] = (SELECT auth.uid())::text
    )
  )
  WITH CHECK (
    bucket_id = 'support-attachments'
    AND (
      public.inventra_is_admin()
      OR (storage.foldername(name))[1] = (SELECT auth.uid())::text
    )
  );

DO $$
DECLARE
  table_name text;
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    FOREACH table_name IN ARRAY ARRAY[
      'profiles', 'notifications', 'support_tickets',
      'device_requests', 'maintenance_requests'
    ] LOOP
      IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime'
          AND schemaname = 'public'
          AND tablename = table_name
      ) THEN
        EXECUTE format(
          'ALTER PUBLICATION supabase_realtime ADD TABLE public.%I',
          table_name
        );
      END IF;
    END LOOP;
  END IF;
END;
$$;

-- Replace the former creator-only soft-delete guard with Admin authorization.
CREATE OR REPLACE FUNCTION public.prevent_expired_device_restore()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.created_by IS DISTINCT FROM OLD.created_by THEN
    RAISE EXCEPTION 'A device creator cannot be changed.';
  END IF;
  IF NEW.deleted_at IS DISTINCT FROM OLD.deleted_at
     AND NOT public.inventra_is_admin()
     AND NOT (current_user = 'postgres' AND session_user = 'postgres') THEN
    RAISE EXCEPTION 'Only an active Admin can delete or restore a device.';
  END IF;
  IF OLD.deleted_at IS NOT NULL AND NEW.deleted_at IS NULL
     AND OLD.deleted_at <= now() - interval '3 days' THEN
    RAISE EXCEPTION 'This device has passed its 3-day restore period.';
  END IF;
  RETURN NEW;
END;
$$;

DO $$
DECLARE
  table_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY[
    'device_assignments', 'support_tickets', 'ticket_updates',
    'device_requests', 'maintenance_requests', 'notifications',
    'activity_logs'
  ] LOOP
    EXECUTE format('DROP POLICY IF EXISTS inventra_admin_all_guard ON public.%I', table_name);
  END LOOP;
END;
$$;

-- Grant Admins organization-wide device reads, writes, trash access, and
-- maintenance management; Employees remain limited by the restrictive policies.
ALTER TABLE public.devices FORCE ROW LEVEL SECURITY;

DO $$
DECLARE
  table_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY[
    'support_tickets', 'ticket_updates', 'device_requests',
    'maintenance_requests', 'device_assignments', 'activity_logs'
  ] LOOP
    EXECUTE format('ALTER TABLE public.%I FORCE ROW LEVEL SECURITY', table_name);
  END LOOP;
END;
$$;

-- Initial Admin bootstrap (run once manually in the Supabase SQL Editor):
-- UPDATE public.profiles
-- SET role = 'admin'
-- WHERE id = 'YOUR_SUPABASE_USER_UUID' AND role = 'employee';
