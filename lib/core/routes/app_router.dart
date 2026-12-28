import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/authentication/screens/login_screen.dart';
import '../../features/authentication/screens/splash_screen.dart';
import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/dashboard/screens/main_shell.dart';
import '../../features/devices/screens/device_list_screen.dart';
import '../../features/devices/screens/add_device_screen.dart';
import '../../features/devices/screens/device_details_screen.dart';
import '../../features/devices/screens/recently_deleted_screen.dart';
import '../../features/maintenance/screens/maintenance_list_screen.dart';
import '../../features/maintenance/screens/add_maintenance_screen.dart';
import '../../features/qr_scanner/screens/qr_scanner_screen.dart';
import '../../features/qr_scanner/screens/scan_result_screen.dart';
import '../../features/reports/screens/reports_screen.dart';
import '../../features/profile/screens/profile_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final logged = Supabase.instance.client.auth.currentSession != null;
      final atAuth =
          state.matchedLocation == '/login' || state.matchedLocation == '/';
      if (!logged && !atAuth && state.matchedLocation != '/splash') {
        return '/login';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      ShellRoute(
        builder: (_, __, child) => MainShell(child: child),
        routes: [
          GoRoute(
              path: '/dashboard', builder: (_, __) => const DashboardScreen()),
          GoRoute(
              path: '/devices', builder: (_, __) => const DeviceListScreen()),
          GoRoute(
              path: '/devices/recently-deleted',
              builder: (_, __) => const RecentlyDeletedScreen()),
          GoRoute(
              path: '/add-device', builder: (_, __) => const AddDeviceScreen()),
          GoRoute(
              path: '/maintenance',
              builder: (_, __) => const MaintenanceListScreen()),
          GoRoute(path: '/reports', builder: (_, __) => const ReportsScreen()),
          GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
        ],
      ),
      GoRoute(
        path: '/device/:id',
        builder: (_, state) =>
            DeviceDetailsScreen(deviceId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/edit-device/:id',
        builder: (_, state) =>
            AddDeviceScreen(deviceId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/maintenance/add',
        builder: (_, state) => AddMaintenanceScreen(
            preselectDeviceId: state.uri.queryParameters['deviceId']),
      ),
      GoRoute(path: '/scan', builder: (_, __) => const QrScannerScreen()),
      GoRoute(
        path: '/scan-result',
        builder: (_, state) =>
            ScanResultScreen(code: state.uri.queryParameters['code'] ?? ''),
      ),
    ],
  );
});
