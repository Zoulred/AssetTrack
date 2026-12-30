import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:it_assettrack/features/support/providers/SupportProviders.dart';
import 'package:it_assettrack/features/support/screens/AdminRequestsScreen.dart';
import 'package:it_assettrack/features/support/screens/SupportTicketsScreen.dart';
import 'package:it_assettrack/features/support/services/SupportService.dart';
import 'package:it_assettrack/features/profile/screens/ProfileScreen.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://localhost:54321',
      publishableKey: 'test-key',
    );
  });

  testWidgets(
      'profile password dialog closes without disposing its field early',
      (tester) async {
    await tester.pumpWidget(
      _withScreenUtil(
        ProviderScope(
          overrides: [
            profileProvider.overrideWith(
              (_) async => <String, dynamic>{
                'full_name': 'Alex',
                'email': 'alex@example.com',
                'role': 'employee',
              },
            ),
          ],
          child: const MaterialApp(home: ProfileScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Change Password'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('device request review note dialog completes cleanly',
      (tester) async {
    final service = _FakeSupportService();
    await tester.pumpWidget(
      _withScreenUtil(
        ProviderScope(
          overrides: [
            supportServiceProvider.overrideWithValue(service),
            deviceRequestsProvider.overrideWith(
              (_) async => [_deviceRequest],
            ),
            maintenanceRequestsProvider
                .overrideWith((_) async => <Map<String, dynamic>>[]),
            notificationsProvider
                .overrideWith((_) async => <Map<String, dynamic>>[]),
          ],
          child: const MaterialApp(home: AdminRequestsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Not needed');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(service.reviewDeviceNote, 'Not needed');
    expect(tester.takeException(), isNull);
  });

  testWidgets('device request approval note dialog completes cleanly',
      (tester) async {
    final service = _FakeSupportService();
    await tester.pumpWidget(
      _withScreenUtil(
        ProviderScope(
          overrides: [
            supportServiceProvider.overrideWithValue(service),
            deviceRequestsProvider.overrideWith((_) async => [_deviceRequest]),
            maintenanceRequestsProvider
                .overrideWith((_) async => <Map<String, dynamic>>[]),
            notificationsProvider
                .overrideWith((_) async => <Map<String, dynamic>>[]),
          ],
          child: const MaterialApp(home: AdminRequestsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Approved');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(service.reviewDeviceNote, 'Approved');
    expect(tester.takeException(), isNull);
  });

  testWidgets('maintenance approval note dialog completes cleanly',
      (tester) async {
    final service = _FakeSupportService();
    await tester.pumpWidget(
      _withScreenUtil(
        ProviderScope(
          overrides: [
            supportServiceProvider.overrideWithValue(service),
            deviceRequestsProvider
                .overrideWith((_) async => <Map<String, dynamic>>[]),
            maintenanceRequestsProvider
                .overrideWith((_) async => [_maintenanceRequest]),
            notificationsProvider
                .overrideWith((_) async => <Map<String, dynamic>>[]),
          ],
          child: const MaterialApp(
            home: AdminRequestsScreen(initialTab: 1),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Approve & schedule'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Schedule repair');
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();

    expect(service.reviewMaintenanceNote, 'Schedule repair');
    expect(service.scheduledDate, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ticket resolution note dialog completes cleanly',
      (tester) async {
    final service = _FakeSupportService();
    await tester.pumpWidget(
      _withScreenUtil(
        ProviderScope(
          overrides: [
            supportServiceProvider.overrideWithValue(service),
            ticketsProvider.overrideWith((_) async => [_ticket]),
          ],
          child: const MaterialApp(
            home: SupportTicketsScreen(adminMode: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resolve').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Replaced the device');
    await tester.tap(find.text('Resolve').last);
    await tester.pumpAndSettle();

    expect(service.resolutionNote, 'Replaced the device');
    expect(tester.takeException(), isNull);
  });
}

Widget _withScreenUtil(Widget child) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    minTextAdapt: true,
    splitScreenMode: true,
    builder: (_, __) => child,
  );
}

const _deviceRequest = <String, dynamic>{
  'id': 'device-request-1',
  'status': 'pending',
  'device_type': 'Laptop',
  'requested_category': 'Work',
  'reason': 'Need a laptop',
  'employee': {'full_name': 'Alex'},
};

const _maintenanceRequest = <String, dynamic>{
  'id': 'maintenance-request-1',
  'status': 'pending',
  'maintenance_type': 'Repair',
  'description': 'Screen issue',
  'devices': {'asset_id': 'IT-0001', 'device_name': 'Laptop'},
  'employee': {'full_name': 'Alex'},
};

const _ticket = <String, dynamic>{
  'id': 'ticket-1',
  'ticket_number': 'SUP-0001',
  'title': 'Laptop issue',
  'category': 'Hardware',
  'status': 'in_progress',
  'employee_id': 'employee-1',
  'description': 'The screen is flickering',
  'devices': null,
  'employee': {'full_name': 'Alex'},
};

class _FakeSupportService implements SupportService {
  String? reviewDeviceNote;
  String? reviewMaintenanceNote;
  DateTime? scheduledDate;
  String? resolutionNote;

  @override
  Future<void> reviewDeviceRequest(
    String requestId, {
    required String status,
    String? notes,
  }) async {
    reviewDeviceNote = notes;
  }

  @override
  Future<void> reviewMaintenanceRequest(
    String requestId, {
    required String status,
    String? notes,
    DateTime? scheduledDate,
  }) async {
    reviewMaintenanceNote = notes;
    this.scheduledDate = scheduledDate;
  }

  @override
  Future<void> updateTicket(
    String ticketId, {
    String? status,
    String? priority,
    String? resolutionDetails,
    String? assignedTechnicianId,
  }) async {
    resolutionNote = resolutionDetails;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
