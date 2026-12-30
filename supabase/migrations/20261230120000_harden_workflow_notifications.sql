-- Access trigger rows through JSON so a field that belongs to another table
-- cannot break assignments or workflow changes.
CREATE OR REPLACE FUNCTION public.inventra_notify_changes()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  new_row jsonb;
  old_row jsonb;
  ticket_employee uuid;
BEGIN
  IF TG_OP <> 'DELETE' THEN
    new_row := to_jsonb(NEW);
  END IF;
  IF TG_OP <> 'INSERT' THEN
    old_row := to_jsonb(OLD);
  END IF;

  IF TG_TABLE_NAME = 'support_tickets' THEN
    IF TG_OP = 'INSERT' THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      SELECT id, 'New support ticket', 'A new support ticket needs review.',
        'ticket_created', (new_row ->> 'id')::uuid
      FROM public.profiles
      WHERE role = 'admin' AND is_active;
    ELSIF TG_OP = 'UPDATE'
      AND old_row ->> 'status' IS DISTINCT FROM new_row ->> 'status' THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      VALUES (
        (new_row ->> 'employee_id')::uuid,
        'Ticket updated',
        'Ticket ' || (new_row ->> 'ticket_number') || ' is now ' ||
          replace(new_row ->> 'status', '_', ' ') || '.',
        'ticket_status',
        (new_row ->> 'id')::uuid
      );
    END IF;
  ELSIF TG_TABLE_NAME = 'ticket_updates' AND TG_OP = 'INSERT' THEN
    IF COALESCE((new_row ->> 'is_internal')::boolean, false) = false THEN
      SELECT employee_id INTO ticket_employee
      FROM public.support_tickets
      WHERE id = (new_row ->> 'ticket_id')::uuid;
      IF ticket_employee IS NOT NULL
        AND ticket_employee <> (new_row ->> 'user_id')::uuid THEN
        INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
        VALUES (
          ticket_employee,
          'New ticket response',
          'A new response was added to your ticket.',
          'ticket_response',
          (new_row ->> 'ticket_id')::uuid
        );
      END IF;
    END IF;
  ELSIF TG_TABLE_NAME = 'device_requests' THEN
    IF TG_OP = 'INSERT' THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      SELECT id, 'New device request', 'A device request needs review.',
        'device_request_created', (new_row ->> 'id')::uuid
      FROM public.profiles
      WHERE role = 'admin' AND is_active;
    ELSIF TG_OP = 'UPDATE'
      AND old_row ->> 'status' IS DISTINCT FROM new_row ->> 'status' THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      VALUES (
        (new_row ->> 'employee_id')::uuid,
        'Device request updated',
        'Your device request is ' ||
          replace(new_row ->> 'status', '_', ' ') || '.',
        'device_request_status',
        (new_row ->> 'id')::uuid
      );
    END IF;
  ELSIF TG_TABLE_NAME = 'maintenance_requests' THEN
    IF TG_OP = 'INSERT' THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      SELECT id, 'New maintenance request',
        'A maintenance request needs review.',
        'maintenance_request_created', (new_row ->> 'id')::uuid
      FROM public.profiles
      WHERE role = 'admin' AND is_active;
    ELSIF TG_OP = 'UPDATE'
      AND old_row ->> 'status' IS DISTINCT FROM new_row ->> 'status' THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      VALUES (
        (new_row ->> 'employee_id')::uuid,
        'Maintenance request updated',
        'Your maintenance request is ' ||
          replace(new_row ->> 'status', '_', ' ') || '.',
        'maintenance_request_status',
        (new_row ->> 'id')::uuid
      );
    END IF;
  ELSIF TG_TABLE_NAME = 'device_assignments' AND TG_OP = 'INSERT' THEN
    INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
    VALUES (
      (new_row ->> 'employee_id')::uuid,
      'Device assigned',
      'A device has been assigned to you.',
      'device_assigned',
      (new_row ->> 'device_id')::uuid
    );
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;
