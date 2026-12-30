import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/SupabaseService.dart';
import '../../features/authentication/screens/LoginScreen.dart';
import '../../features/authentication/screens/SplashScreen.dart';
import '../../features/dashboard/screens/DashboardScreen.dart';
import '../../features/dashboard/screens/EmployeeDashboardScreen.dart';
import '../../features/dashboard/screens/MainShell.dart';
import '../../features/devices/screens/AddDeviceScreen.dart';
import '../../features/devices/screens/DeviceDetailsScreen.dart';
import '../../features/devices/screens/DeviceListScreen.dart';
import '../../features/devices/screens/EmployeeDevicesScreen.dart';
import '../../features/devices/screens/RecentlyDeletedScreen.dart';
import '../../features/maintenance/screens/AddMaintenanceScreen.dart';
import '../../features/maintenance/screens/MaintenanceListScreen.dart';
import '../../features/profile/screens/ProfileScreen.dart';
import '../../features/qr_scanner/screens/QrScannerScreen.dart';
import '../../features/qr_scanner/screens/ScanResultScreen.dart';
import '../../features/reports/screens/ReportsScreen.dart';
import '../../features/support/screens/ActivityLogsScreen.dart';
import '../../features/support/screens/AdminRequestsScreen.dart';
import '../../features/support/screens/EmployeeManagementScreen.dart';
import '../../features/support/screens/EmployeeRequestsScreen.dart';
import '../../features/support/screens/MoreScreen.dart';
import '../../features/support/screens/NotificationsScreen.dart';
import '../../features/support/screens/SupportTicketsScreen.dart';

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
              builder: (_, state) => AdminRequestsScreen(
                initialTab:
                    state.uri.queryParameters['tab'] == 'maintenance' ? 1 : 0,
              )),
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
                initialRequestType: state.uri.queryParameters['new'],
                initialDeviceId: state.uri.queryParameters['deviceId'],
              )),
          GoRoute(
              path: '/notifications',
              builder: (_, __) => const NotificationsScreen()),
          GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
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
        ],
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
