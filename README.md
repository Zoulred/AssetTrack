# Inventra

Inventra is a Flutter app for an organization's IT asset inventory and support
operations. It gives Admins organization-wide tools to manage employees,
devices, assignments, maintenance, reports, and support requests. Employees can
view devices assigned to them, report IT issues, request equipment or
maintenance, and track responses. Supabase provides authentication, database
access, row-level security, notifications, and private image storage.

## What you can do

- **Accounts and sign-in:** Register, sign in, reset a password, and update
  profile details. New accounts are Employees by default. A saved session is
  restored on launch after the splash screen; sign out to end the session.
- **Admin dashboard:** Review inventory and support metrics, new devices,
  maintenance, and recent activity.
- **Employee management:** View employee profiles, assigned devices, and ticket
  history; promote or demote users and activate or deactivate accounts.
- **Device inventory:** Add and update device records, assign or return devices,
  track assignment history, scan QR codes, and view device and maintenance
  details. Device photos are stored privately.
- **Support tickets:** Employees can submit tickets about hardware, software,
  network, access, or other issues, attach an image, and follow responses.
  Admins can prioritize, assign, update, and resolve tickets, and add private
  internal notes.
- **Equipment and maintenance requests:** Employees can request a device or
  maintenance for an assigned device. Admins can review requests, schedule work,
  and fulfill approved device requests.
- **Notifications and activity:** Users receive notifications about relevant
  ticket, request, and assignment changes. Admins can inspect the activity log.
- **Reports and preferences:** Review inventory reports, export or print PDFs,
  and manage profile, theme, notification preferences, and password.
- **Recently deleted devices:** Admins can move devices to Recently Deleted and
  restore them during the 3-day retention window. Expired records are purged.

## Roles and access rules

- **Admins** manage all devices, inventory assignments, maintenance, requests,
  support tickets, and employee accounts. They can view system activity.
- **Employees** can view only their assigned active devices and related
  maintenance history. They can submit support/device/maintenance requests and
  view their own requests and tickets.
- Every new sign-up is assigned the Employee role. Only an active Admin can
  promote or demote accounts or deactivate/reactivate them. The last active
  Admin cannot be demoted or deactivated.
- The app checks role-based access for navigation and actions, and Supabase
  RLS, database triggers, and protected RPCs enforce it on the server. Apply
  all migrations before using the app; hiding a UI action alone is not a
  security control.
- Sign out from Profile & Settings when finished on a shared device.

## Using Inventra

1. Launch the app. The Inventra splash screen appears at startup. If you have
   an active session, the app continues to the dashboard; otherwise, sign in
   or create an account.
2. The first Admin must be bootstrapped manually in Supabase after applying the
   migrations; see [Supabase setup](./supabase/README.md). Subsequent account
   roles are managed in the Admin **Employees** screen.
3. Admins use **Devices** to register equipment and assign it to an active
   Employee. Device details show its assignment history, QR code, and
   maintenance history.
4. Employees use **My Devices** to view assigned equipment. Use **Report an
   Issue** to create a ticket, or **Requests** to ask for equipment or
   maintenance. Open a ticket or request later to track its status.
5. Admins review new tickets and requests from their dashboard/navigation,
   respond or add a private note, schedule maintenance, and fulfill approved
   device requests.
6. Use **Scan QR** to look up a device label. Allow camera access when prompted.
   Admins can open **Reports** to filter inventory summaries and export or
   print a PDF.
7. Open Profile & Settings to update profile/preferences or sign out.

Inventra needs a network connection to reach Supabase. If the service cannot
be reached, the app shows a connection screen with a retry option.

## Requirements

- Flutter SDK and Dart SDK compatible with the versions in `pubspec.yaml`
- A Supabase project with the base `profiles`, `devices`, and
  `maintenance_records` tables and authentication enabled
- A `device-images` Supabase Storage bucket for device photos
- An Android device or emulator for Android builds

## Configure Supabase

Copy `dart_defines.example.json` to `dart_defines.json` in the project root and
fill in your Supabase project URL and publishable/anon key. Use the project
URL without `/rest/v1`. The local `dart_defines.json` is git-ignored; do not
commit it.

Never put a Supabase secret or service-role key in the Flutter app. If a
secret key was previously committed, rotate it in the Supabase dashboard.

Apply the SQL migrations in `supabase/migrations/` in order, then bootstrap the
first Admin. See [Supabase setup](./supabase/README.md) for prerequisites,
migration order, and bootstrap instructions.

## Run the app

From the project root:

```sh
flutter pub get
flutter run --dart-define-from-file=dart_defines.json
```

## Build Android APKs

```sh
flutter build apk --debug --dart-define-from-file=dart_defines.json
flutter build apk --release --dart-define-from-file=dart_defines.json
```

Flutter writes APKs under `build/app/outputs/flutter-apk/`. Before distributing
a new build, update the `version` in `pubspec.yaml` (for example, `1.0.3+5`);
the number after `+` is the Android build number. The current Android release
build uses the debug signing key. Configure a private release keystore before
distributing through an app store.

## Tests

Run the Flutter test suite with:

```sh
flutter test
```

## Project structure

- `lib/core/` — app configuration, routing, services, theme, and shared core
- `lib/features/` — authentication, role-aware dashboards, devices,
  maintenance, support, QR scanner, reports, and profile
- `lib/shared/` — shared models and widgets
- `assets/images/` — app icon and image assets
- `supabase/` — database migrations and setup notes

The Android and iOS launcher icons are generated from
`assets/images/Icon.png` using `flutter pub run flutter_launcher_icons`.
