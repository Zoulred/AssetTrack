import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/supabase_service.dart';
import '../../features/authentication/screens/login_screen.dart';
import '../../features/authentication/screens/splash_screen.dart';
import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/dashboard/screens/employee_dashboard_screen.dart';
import '../../features/dashboard/screens/main_shell.dart';
import '../../features/devices/screens/add_device_screen.dart';
import '../../features/devices/screens/device_details_screen.dart';
import '../../features/devices/screens/device_list_screen.dart';
import '../../features/devices/screens/employee_devices_screen.dart';
import '../../features/devices/screens/recently_deleted_screen.dart';
import '../../features/maintenance/screens/add_maintenance_screen.dart';
import '../../features/maintenance/screens/maintenance_list_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/qr_scanner/screens/qr_scanner_screen.dart';
import '../../features/qr_scanner/screens/scan_result_screen.dart';
import '../../features/reports/screens/reports_screen.dart';
import '../../features/support/screens/activity_logs_screen.dart';
import '../../features/support/screens/admin_requests_screen.dart';
import '../../features/support/screens/employee_management_screen.dart';
import '../../features/support/screens/employee_requests_screen.dart';
import '../../features/support/screens/more_screen.dart';
import '../../features/support/screens/notifications_screen.dart';
import '../../features/support/screens/support_tickets_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefreshNotifier();
  final roleNotifier = SupabaseService.currentRoleNotifier;
  void refreshForRole() => refresh.refresh();
  roleNotifier.addListener(refreshForRole);
  final authSubscription =
      Supabase.instance.client.auth.onAuthStateChange.listen((event) {
    if (event.event == AuthChangeEvent.signedOut) {
      SupabaseService.setCurrentRole(null);
    }
    refresh.refresh();
  });

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final logged = Supabase.instance.client.auth.currentSession != null;
      final path = state.matchedLocation;
      final atStartup = path == '/';
      final atLogin = path == '/login';
      if (!logged) {
        return atStartup || atLogin ? null : '/login';
      }

      final role = SupabaseService.currentRole;
      if (role == null) {
        return atStartup ? null : '/';
      }
      if (atLogin) return role == 'admin' ? '/dashboard' : '/employee';
      if (atStartup) return null;

      final isEmployeeRoute =
          path == '/employee' || path.startsWith('/employee/');
      final isAdminRoute = path == '/dashboard' ||
          path == '/devices' ||
          path.startsWith('/devices/') ||
          path == '/add-device' ||
          path.startsWith('/edit-device/') ||
          path == '/maintenance' ||
          path == '/maintenance/add' ||
          path == '/reports' ||
          path == '/more' ||
          path == '/employees' ||
          path == '/admin/tickets' ||
          path == '/admin/requests' ||
          path == '/admin/activity';

      if (role == 'employee' && isAdminRoute) return '/employee';
      if (role == 'admin' && isEmployeeRoute) return '/dashboard';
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
              path: '/employee',
              builder: (_, __) => const EmployeeDashboardScreen()),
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
          GoRoute(path: '/more', builder: (_, __) => const MoreScreen()),
          GoRoute(
              path: '/employees',
              builder: (_, __) => const EmployeeManagementScreen()),
          GoRoute(
              path: '/admin/tickets',
              builder: (_, __) => const SupportTicketsScreen(adminMode: true)),
          GoRoute(
              path: '/admin/requests',
              builder: (_, __) => const AdminRequestsScreen()),
          GoRoute(
              path: '/admin/activity',
              builder: (_, __) => const ActivityLogsScreen()),
          GoRoute(
              path: '/employee/devices',
              builder: (_, __) => const EmployeeDevicesScreen()),
          GoRoute(
              path: '/employee/tickets',
              builder: (_, __) => const SupportTicketsScreen(adminMode: false)),
          GoRoute(
              path: '/employee/tickets/new',
              builder: (_, __) => const SupportTicketsScreen(
                  adminMode: false, createNew: true)),
          GoRoute(
              path: '/employee/requests',
              builder: (_, state) => EmployeeRequestsScreen(
                  initialRequestType: state.uri.queryParameters['new'])),
          GoRoute(
              path: '/notifications',
              builder: (_, __) => const NotificationsScreen()),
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

  ref.onDispose(() {
    roleNotifier.removeListener(refreshForRole);
    unawaited(authSubscription.cancel());
    router.dispose();
    refresh.dispose();
  });
  return router;
});

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}
