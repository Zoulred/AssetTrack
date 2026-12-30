import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:it_assettrack/features/support/providers/SupportProviders.dart';
import 'package:it_assettrack/features/support/screens/EmployeeRequestsScreen.dart';
import 'package:it_assettrack/shared/models/Device.dart';

void main() {
  testWidgets(
    'maintenance request explains when no device is assigned and cannot submit',
    (tester) async {
      await tester.pumpWidget(
        _withScreenUtil(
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

  testWidgets(
    'maintenance request opened from a device preselects that device',
    (tester) async {
      const deviceId = 'device-1';
      await tester.pumpWidget(
        _withScreenUtil(
          ProviderScope(
            overrides: [
              assignedDevicesProvider.overrideWith(
                (ref) async => [
                  Device(
                    id: deviceId,
                    assetId: 'IT-0001',
                    deviceName: 'Laptop',
                  ),
                ],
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
                initialDeviceId: deviceId,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('IT-0001 · Laptop'), findsOneWidget);
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is DropdownButtonFormField<String> &&
                    widget.initialValue == deviceId,
              ),
            )
            .initialValue,
        deviceId,
      );
    },
  );
}

Widget _withScreenUtil(Widget child) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    minTextAdapt: true,
    splitScreenMode: true,
    builder: (context, _) => child,
  );
}
