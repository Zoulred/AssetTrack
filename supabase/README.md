# Supabase setup

Inventra uses Supabase Auth, Postgres, row-level security (RLS), Realtime, and
Storage. Configure the project before launching the Flutter app.

## Prerequisites

- An existing Supabase project with Auth enabled.
- The core `public.profiles`, `public.devices`, and
  `public.maintenance_records` tables. The app's existing schema must include
  the columns used by the app, including `profiles.id`, `devices.id`,
  `devices.created_by`, and the maintenance-record fields described in the app.
- A `device-images` Storage bucket. The role migration makes it private.
- Access to the Supabase SQL Editor with permission to apply schema changes.
- The `pg_cron` extension for the existing 3-day deleted-device purge
  migration.

Back up existing data and review the SQL against your project's schema before
applying it. Apply these files in timestamp order:

1. `migrations/20261227210500_enable_authenticated_data_access.sql` grants
   authenticated table privileges.
2. `migrations/20261227220800_allow_device_image_storage.sql` configures device
   photo upload/update policies. The `device-images` bucket must exist.
3. `migrations/20261228120000_device_trash_and_creator_permissions.sql`
   configures deleted-device retention and requires `pg_cron`.
4. `migrations/20261229190000_restrict_device_updates_to_creator.sql`
   applies the prior device-creator rule.
5. `migrations/20261229220000_role_based_it_support.sql` installs the current
   Admin/Employee roles, workflows, policies, triggers, RPCs, and private
   support-attachment bucket. This role migration replaces the old
   creator-only device access policy: active Admins manage the inventory, and
   Employees access devices assigned to them.
6. `migrations/20261230010000_fix_employee_request_workflow_guard.sql` fixes
   the request trigger for the different device-request and maintenance-request
   row schemas. Run it after the role migration; if that migration was already
   applied, this is the only migration needed for this fix.
7. `migrations/20261230020000_secure_ticket_reply_rpc.sql` enables secure ticket
   replies for Admins and ticket-owning Employees. Run it after the role
   migration and request-trigger fix.
8. `migrations/20261230030000_fix_workflow_notification_trigger.sql` fixes
   notification-trigger errors caused by reading fields from a different
   table's trigger row. Run it after the role, request-guard, and ticket-reply
   migrations.
9. `migrations/20261230120000_harden_workflow_notifications.sql` hardens the
   notification trigger against mismatched row fields for assignments, requests,
   and ticket updates. Apply it after the earlier workflow migrations.

The role migration creates the support-workflow tables. It assumes the
existing core tables and their relevant foreign-key columns are present. It
does not create or populate your core inventory schema.

## Bootstrap the first Admin

All accounts created through public sign-up are Employees. After the final
migration, create/sign in to the account that should be the first Admin, then
find its UUID in **Authentication → Users**. In the SQL Editor, run the
following statement after replacing the placeholder with that UUID:

```sql
UPDATE public.profiles
SET role = 'admin'
WHERE id = 'YOUR_SUPABASE_USER_UUID'
  AND role = 'employee';
```

Verify that exactly one intended account has the Admin role. Later role changes
and account activation/deactivation should be done from Inventra's Admin
**Employees** screen; protected database functions prevent self-demotion and
the last-active-Admin lockout.

## App configuration and validation

Copy the project-root `dart_defines.example.json` to `dart_defines.json`, and
set the Supabase project URL and publishable/anon key. Never put a
service-role/secret key in the mobile app.

After migrations are applied, sign in once as an Admin and once as an Employee
to verify the role-appropriate navigation, device assignments, ticket and
request flows, notifications, and RLS. These checks require the target
Supabase project; running Flutter tests alone does not validate live RLS,
Storage, or Realtime behavior.
