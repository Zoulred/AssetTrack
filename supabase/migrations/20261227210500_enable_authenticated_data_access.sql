-- Table privileges complement the row-level security policies in the schema.
GRANT USAGE ON SCHEMA public TO authenticated;
REVOKE ALL ON TABLE public.devices, public.maintenance_records,
  public.profiles, public.notifications FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE
  ON TABLE public.devices, public.maintenance_records,
  public.notifications TO authenticated;
GRANT SELECT, UPDATE ON TABLE public.profiles TO authenticated;

ALTER TABLE public.devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.maintenance_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
