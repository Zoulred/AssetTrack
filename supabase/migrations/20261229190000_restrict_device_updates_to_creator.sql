CREATE POLICY devices_creator_update
  ON public.devices AS PERMISSIVE
  FOR UPDATE TO authenticated
  USING (created_by = (SELECT auth.uid()))
  WITH CHECK (created_by = (SELECT auth.uid()));

CREATE POLICY devices_creator_update_guard
  ON public.devices AS RESTRICTIVE
  FOR UPDATE TO authenticated
  USING (created_by = (SELECT auth.uid()))
  WITH CHECK (created_by = (SELECT auth.uid()));
