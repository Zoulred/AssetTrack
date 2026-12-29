CREATE OR REPLACE FUNCTION public.inventra_add_ticket_update(
  p_ticket_id uuid,
  p_message text,
  p_is_internal boolean DEFAULT false,
  p_attachment_url text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  ticket_employee_id uuid;
  update_id uuid;
BEGIN
  IF NOT public.inventra_is_active_user() THEN
    RAISE EXCEPTION 'An active Inventra account is required to reply.';
  END IF;

  SELECT employee_id
  INTO ticket_employee_id
  FROM public.support_tickets
  WHERE id = p_ticket_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'The support ticket does not exist.';
  END IF;

  IF NOT public.inventra_is_admin() THEN
    IF ticket_employee_id <> (SELECT auth.uid()) THEN
      RAISE EXCEPTION 'You can only reply to your own support tickets.';
    END IF;
    IF p_is_internal THEN
      RAISE EXCEPTION 'Only an Admin can add a private ticket note.';
    END IF;
  END IF;

  IF nullif(btrim(p_message), '') IS NULL
     AND nullif(btrim(p_attachment_url), '') IS NULL THEN
    RAISE EXCEPTION 'Enter a response or attach an image.';
  END IF;

  INSERT INTO public.ticket_updates (
    ticket_id,
    user_id,
    message,
    attachment_url,
    is_internal
  )
  VALUES (
    p_ticket_id,
    (SELECT auth.uid()),
    COALESCE(nullif(btrim(p_message), ''), 'Image attachment'),
    nullif(btrim(p_attachment_url), ''),
    p_is_internal
  )
  RETURNING id INTO update_id;

  RETURN update_id;
END;
$$;

REVOKE ALL ON FUNCTION public.inventra_add_ticket_update(uuid, text, boolean, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.inventra_add_ticket_update(uuid, text, boolean, text)
  TO authenticated;
