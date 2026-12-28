# Assetttracker

Assetttracker is a Flutter application for managing an organization's IT
equipment and maintenance records. It connects to Supabase for authentication,
inventory data, maintenance data, and device images.

## Key features

- **Authentication:** Sign in, create an account, reset a password, and sign
  out. App routes for authenticated users are protected.
- **Dashboard:** View total, active, under-maintenance, and disposed device
  counts, plus recent devices and maintenance activity.
- **Device inventory:** Search and filter devices by category and status, sort
  results, and view device details. Create and edit devices; only their creator
  can move them to Recently Deleted. Restore them within 3 days before
  automatic permanent deletion.
- **Device images:** Upload and view device photos through Supabase Storage.
- **QR scanning:** Scan an asset QR code and look up its registered device.
- **Maintenance:** Create and review maintenance records, with status, type,
  date, technician, and issue information.
- **Reports:** Review device status and category charts, filter reports by
  date range, and export or print a PDF report.
- **Profile and settings:** View account details, update profile information
  and email (with email confirmation when required), change the password, and
  open the About, Help, and Privacy information.
- **Connectivity handling:** Check the Supabase endpoint and show an offline
  screen with a retry action when it cannot be reached.
- **Responsive navigation and dashboard:** Use the shared navigation bar and
  dashboard statistic cards that adapt to screen width and orientation.

## Requirements

- Flutter SDK and Dart SDK compatible with the versions in `pubspec.yaml`
- A Supabase project configured with the tables, policies, and storage bucket
  required by the app
- Android device or emulator for Android builds

## Supabase configuration

Copy `dart_defines.example.json` to `dart_defines.json` in the project root,
then replace the example values with your Supabase project URL and its
publishable/anon key. Keep `dart_defines.json` private; it is git-ignored.
Use the project URL without `/rest/v1`.

Never put a Supabase secret or service-role key in a Flutter app. If a secret
key was previously committed, rotate it in the Supabase dashboard.

Before using the app, configure the Supabase database tables and row-level
security policies. See [Supabase setup](./supabase/README.md) for the
repository's migrations and the `device-images` storage bucket requirements.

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

Flutter writes the APKs under `build/app/outputs/flutter-apk/`. Before
distributing a new build, update the `version` in `pubspec.yaml` (for example,
`1.0.3+5`), where the value after `+` is the Android build number. The current
Android release build uses the debug signing key; configure a private release
keystore before distributing through an app store.

## Tests

Run the Flutter test suite with:

```sh
flutter test
```

## Project structure

- `lib/core/` — app configuration, routing, services, theme, and shared core
- `lib/features/` — authentication, dashboard, devices, maintenance, QR
  scanner, reports, and profile screens
- `lib/shared/` — shared models and widgets
- `supabase/` — database migrations and setup notes

The Android and iOS launcher icons are generated from
`assets/images/Icon.png` using `flutter pub run flutter_launcher_icons`.
