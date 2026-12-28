ALTER TABLE public.devices
  ADD COLUMN IF NOT EXISTS deleted_at timestamptz;

CREATE INDEX IF NOT EXISTS devices_deleted_at_idx
  ON public.devices (deleted_at)
  WHERE deleted_at IS NOT NULL;

REVOKE DELETE ON TABLE public.devices FROM authenticated;

DROP POLICY IF EXISTS devices_active_or_creator_select ON public.devices;
CREATE POLICY devices_active_or_creator_select
  ON public.devices AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (deleted_at IS NULL OR created_by = (SELECT auth.uid()));

CREATE OR REPLACE FUNCTION public.prevent_expired_device_restore()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NEW.created_by IS DISTINCT FROM OLD.created_by THEN
    RAISE EXCEPTION 'A device creator cannot be changed.';
  END IF;

  IF NEW.deleted_at IS DISTINCT FROM OLD.deleted_at
     AND OLD.created_by IS DISTINCT FROM auth.uid() THEN
    RAISE EXCEPTION 'Only the device creator can delete or restore this device.';
  END IF;

  IF OLD.deleted_at IS NOT NULL
     AND NEW.deleted_at IS NULL
     AND OLD.deleted_at <= now() - interval '3 days' THEN
    RAISE EXCEPTION 'This device has passed its 3-day restore period.';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS prevent_expired_device_restore ON public.devices;
CREATE TRIGGER prevent_expired_device_restore
  BEFORE UPDATE OF deleted_at ON public.devices
  FOR EACH ROW
  EXECUTE FUNCTION public.prevent_expired_device_restore();

CREATE EXTENSION IF NOT EXISTS pg_cron;

CREATE OR REPLACE FUNCTION public.purge_expired_devices()
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  DELETE FROM public.devices
  WHERE deleted_at IS NOT NULL
    AND deleted_at <= now() - interval '3 days';
$$;

REVOKE ALL ON FUNCTION public.purge_expired_devices() FROM PUBLIC, anon, authenticated;

DO $$
DECLARE
  existing_job_id bigint;
BEGIN
  SELECT jobid INTO existing_job_id
  FROM cron.job
  WHERE jobname = 'purge-expired-devices';

  IF existing_job_id IS NOT NULL THEN
    PERFORM cron.unschedule(existing_job_id);
  END IF;

  PERFORM cron.schedule(
    'purge-expired-devices',
    '*/15 * * * *',
    'SELECT public.purge_expired_devices();'
  );
END;
$$;
