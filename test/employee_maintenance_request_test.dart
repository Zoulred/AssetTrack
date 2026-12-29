import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:it_assettrack/features/support/providers/support_providers.dart';
import 'package:it_assettrack/features/support/screens/employee_requests_screen.dart';
import 'package:it_assettrack/shared/models/device.dart';

void main() {
  testWidgets(
    'maintenance request explains when no device is assigned and cannot submit',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            assignedDevicesProvider.overrideWith(
              (ref) async => const <Device>[],
            ),
            deviceRequestsProvider.overrideWith(
              (ref) async => <Map<String, dynamic>>[],
            ),
            maintenanceRequestsProvider.overrideWith(
              (ref) async => <Map<String, dynamic>>[],
            ),
          ],
          child: const MaterialApp(
            home: EmployeeRequestsScreen(
              initialRequestType: 'maintenance',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('No device is assigned to your account yet.'),
        findsOneWidget,
      );
      expect(find.widgetWithText(ElevatedButton, 'Submit'), findsOneWidget);
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Submit'),
            )
            .onPressed,
        isNull,
      );
    },
  );
}
