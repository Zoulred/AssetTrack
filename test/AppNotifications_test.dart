import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:it_assettrack/core/widgets/AppNotifications.dart';

void main() {
  testWidgets('error popup shows friendly text without backend details',
      (tester) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (context, child) => const MaterialApp(
          home: Scaffold(body: SizedBox.shrink()),
        ),
      ),
    );

    AppNotifications.showError(
      tester.element(find.byType(Scaffold)),
      message: 'Could not submit your request. Please try again.',
      error: StateError('record "new" has no field "is_internal"'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Something went wrong'), findsOneWidget);
    expect(
      find.text('Could not submit your request. Please try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('is_internal'), findsNothing);
  });
}
