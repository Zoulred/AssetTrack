# Inventra

Inventra is a Flutter app for managing an organization's IT equipment in one
shared inventory. Use it to register devices, see their assignment and
condition, record maintenance, scan asset QR codes, and prepare inventory
reports. The app uses Supabase for accounts, data, and device images.

## What you can do

- **Sign in and manage an account:** Create an account, sign in, reset a
  password, and update profile details from Profile & Settings. A saved session
  stays signed in between app launches until you sign out or the session
  expires.
- **See the dashboard:** Review device totals and status counts, recently added
  devices, recent maintenance, and shortcuts to common actions.
- **Manage the device inventory:** Browse, search, and filter active devices;
  open a device to see its details, assignment, timeline, and maintenance
  history. Add devices with asset ID, category, specifications, assignment,
  dates, condition, status, and an optional photo.
- **Scan QR codes:** Scan a device's QR code to look up its inventory record.
  The device details view also provides a QR code to scan.
- **Track maintenance:** Add maintenance or repair records for devices and
  review their dates, type, status, technician, and issue details.
- **Review and export reports:** Explore device status and category summaries,
  filter report data by date range, and export or print a PDF.
- **Restore recently deleted devices:** Find devices you deleted and restore
  them during the retention period.
- **Personalize the app:** Change the theme, notification preference, profile,
  or password in Profile & Settings.

## Device access rules

- Signed-in users can view active inventory devices.
- Only the user who created a device can edit it, move it to Recently Deleted,
  or restore it. Other users won't see edit or delete actions for that device.
- Deleting a device moves it to the creator's Recently Deleted list. It is
  permanently removed after 3 days and cannot be restored after that.
- Device ownership is checked by the app and enforced by Supabase policies.
  Apply the repository's migrations to enable the same rules in your project.
- Sign out from Profile & Settings when you are finished on a shared device.

## Using Inventra

1. Launch the app. The Inventra splash screen appears at startup. If you have
   an active session, the app continues to the dashboard; otherwise, sign in
   or create an account.
2. From the dashboard, use the navigation bar to open Devices, Maintenance,
   Reports, or Profile. Dashboard shortcuts can take you directly to common
   tasks.
3. In Devices, search or filter the inventory, then select a device to inspect
   it. Use **Add Device** to register a device. You can edit or delete only
   devices you created.
4. Open a device and choose **Add Maintenance**, or go to Maintenance to create
   a record and review the maintenance list.
5. Choose **Scan QR** from the dashboard or navigation to scan a device label.
   Allow camera access when prompted.
6. Open Reports to review summaries, set a date range, and export or print a
   PDF.
7. Open Profile & Settings to change preferences, manage your account, or
   sign out.

Inventra needs a network connection to reach Supabase. If the service cannot
be reached, the app shows a connection screen with a retry option.

## Requirements

- Flutter SDK and Dart SDK compatible with the versions in `pubspec.yaml`
- A Supabase project with the required database tables and row-level security
  policies
- A `device-images` Supabase Storage bucket for device photos
- An Android device or emulator for Android builds

## Configure Supabase

Copy `dart_defines.example.json` to `dart_defines.json` in the project root and
fill in your Supabase project URL and publishable/anon key. Use the project
URL without `/rest/v1`. The local `dart_defines.json` is git-ignored; do not
commit it.

Never put a Supabase secret or service-role key in the Flutter app. If a
secret key was previously committed, rotate it in the Supabase dashboard.

Create the required database tables and row-level security policies, create
the `device-images` storage bucket, and apply the SQL migrations in
`supabase/migrations/`. See [Supabase setup](./supabase/README.md) for notes
about the migrations and bucket.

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
- `lib/features/` — authentication, dashboard, devices, maintenance, QR
  scanner, reports, and profile
- `lib/shared/` — shared models and widgets
- `assets/images/` — app icon and image assets
- `supabase/` — database migrations and setup notes

The Android and iOS launcher icons are generated from
`assets/images/Icon.png` using `flutter pub run flutter_launcher_icons`.
