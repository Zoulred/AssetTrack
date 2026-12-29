-- Fix request inserts when the shared workflow trigger receives different row shapes.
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
      WHERE d.id = NEW.device_id
        AND d.assigned_to = (SELECT auth.uid())
        AND d.deleted_at IS NULL
    ) THEN
      RAISE EXCEPTION 'Choose one of your currently assigned devices.';
    END IF;
  ELSIF TG_TABLE_NAME = 'device_requests' THEN
    IF TG_OP = 'INSERT' THEN
      IF NEW.employee_id <> (SELECT auth.uid())
         OR NEW.status <> 'pending'
         OR NEW.reviewed_by IS NOT NULL
         OR NEW.review_notes IS NOT NULL
         OR NEW.fulfilled_device_id IS NOT NULL THEN
        RAISE EXCEPTION 'Employees can only submit pending device requests for themselves.';
      END IF;
    ELSE
      IF OLD.employee_id <> (SELECT auth.uid())
         OR OLD.status <> 'pending'
         OR NEW.employee_id IS DISTINCT FROM OLD.employee_id
         OR NEW.reviewed_by IS DISTINCT FROM OLD.reviewed_by
         OR NEW.review_notes IS DISTINCT FROM OLD.review_notes
         OR NEW.status <> 'cancelled'
         OR NEW.requested_category IS DISTINCT FROM OLD.requested_category
         OR NEW.device_type IS DISTINCT FROM OLD.device_type
         OR NEW.reason IS DISTINCT FROM OLD.reason
         OR NEW.fulfilled_device_id IS DISTINCT FROM OLD.fulfilled_device_id THEN
        RAISE EXCEPTION 'Employees can only cancel their own pending device requests.';
      END IF;
    END IF;
  ELSIF TG_TABLE_NAME = 'maintenance_requests' THEN
    IF TG_OP = 'INSERT' THEN
      IF NEW.employee_id <> (SELECT auth.uid())
         OR NEW.status <> 'pending'
         OR NEW.reviewed_by IS NOT NULL
         OR NEW.review_notes IS NOT NULL
         OR NEW.scheduled_date IS NOT NULL
         OR NEW.maintenance_record_id IS NOT NULL THEN
        RAISE EXCEPTION 'Employees can only submit pending maintenance requests for themselves.';
      END IF;
    ELSE
      IF OLD.employee_id <> (SELECT auth.uid())
         OR OLD.status <> 'pending'
         OR NEW.employee_id IS DISTINCT FROM OLD.employee_id
         OR NEW.reviewed_by IS DISTINCT FROM OLD.reviewed_by
         OR NEW.review_notes IS DISTINCT FROM OLD.review_notes
         OR NEW.status <> 'cancelled'
         OR NEW.device_id IS DISTINCT FROM OLD.device_id
         OR NEW.maintenance_type IS DISTINCT FROM OLD.maintenance_type
         OR NEW.description IS DISTINCT FROM OLD.description
         OR NEW.scheduled_date IS DISTINCT FROM OLD.scheduled_date
         OR NEW.maintenance_record_id IS DISTINCT FROM OLD.maintenance_record_id THEN
        RAISE EXCEPTION 'Employees can only cancel their own pending maintenance requests.';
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
