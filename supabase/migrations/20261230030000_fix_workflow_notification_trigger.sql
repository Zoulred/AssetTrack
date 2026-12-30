-- Keep row-field access inside each table branch. Trigger records have a
-- different shape for each table, so combined ELSIF conditions can reference
-- fields that do not exist on the current row.
CREATE OR REPLACE FUNCTION public.inventra_notify_changes()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  ticket_employee uuid;
BEGIN
  IF TG_TABLE_NAME = 'support_tickets' THEN
    IF TG_OP = 'INSERT' THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      SELECT id, 'New support ticket', 'A new support ticket needs review.',
        'ticket_created', NEW.id
      FROM public.profiles
      WHERE role = 'admin' AND is_active;
    ELSIF TG_OP = 'UPDATE' AND OLD.status IS DISTINCT FROM NEW.status THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      VALUES (NEW.employee_id, 'Ticket updated',
        'Ticket ' || NEW.ticket_number || ' is now ' ||
          replace(NEW.status, '_', ' ') || '.',
        'ticket_status', NEW.id);
    END IF;
  ELSIF TG_TABLE_NAME = 'ticket_updates' THEN
    IF TG_OP = 'INSERT' AND NOT NEW.is_internal THEN
      SELECT employee_id INTO ticket_employee
      FROM public.support_tickets
      WHERE id = NEW.ticket_id;
      IF ticket_employee IS NOT NULL AND ticket_employee <> NEW.user_id THEN
        INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
        VALUES (ticket_employee, 'New ticket response',
          'A new response was added to your ticket.',
          'ticket_response', NEW.ticket_id);
      END IF;
    END IF;
  ELSIF TG_TABLE_NAME = 'device_requests' THEN
    IF TG_OP = 'INSERT' THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      SELECT id, 'New device request', 'A device request needs review.',
        'device_request_created', NEW.id
      FROM public.profiles
      WHERE role = 'admin' AND is_active;
    ELSIF TG_OP = 'UPDATE' AND OLD.status IS DISTINCT FROM NEW.status THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      VALUES (NEW.employee_id, 'Device request updated',
        'Your device request is ' || replace(NEW.status, '_', ' ') || '.',
        'device_request_status', NEW.id);
    END IF;
  ELSIF TG_TABLE_NAME = 'maintenance_requests' THEN
    IF TG_OP = 'INSERT' THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      SELECT id, 'New maintenance request', 'A maintenance request needs review.',
        'maintenance_request_created', NEW.id
      FROM public.profiles
      WHERE role = 'admin' AND is_active;
    ELSIF TG_OP = 'UPDATE' AND OLD.status IS DISTINCT FROM NEW.status THEN
      INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
      VALUES (NEW.employee_id, 'Maintenance request updated',
        'Your maintenance request is ' || replace(NEW.status, '_', ' ') || '.',
        'maintenance_request_status', NEW.id);
    END IF;
  ELSIF TG_TABLE_NAME = 'device_assignments' AND TG_OP = 'INSERT' THEN
    INSERT INTO public.notifications (user_id, title, message, type, related_record_id)
    VALUES (NEW.employee_id, 'Device assigned',
      'A device has been assigned to you.',
      'device_assigned', NEW.device_id);
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;
