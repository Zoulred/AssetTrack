# Supabase setup

Place database migrations in `migrations/` and seed data in this directory.

Create the tables and row-level security policies before applying the SQL
migrations. For an existing project, run
`migrations/20261227210500_enable_authenticated_data_access.sql` in the
Supabase SQL Editor. It adds the table privileges required by the app without
changing the existing row-level security policies.

To allow signed-in users to upload and update device photos, also run
`migrations/20261227220800_allow_device_image_storage.sql`. The
`device-images` storage bucket must already exist.

Run `migrations/20261228120000_device_trash_and_creator_permissions.sql` to
enable creator-only device deletion, the Recently Deleted/restore flow, and
automatic permanent deletion after the 3-day retention period. It requires the
Supabase `pg_cron` extension.
