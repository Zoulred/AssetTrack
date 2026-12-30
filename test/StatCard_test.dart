import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:it_assettrack/shared/widgets/StatCard.dart';

void main() {
  testWidgets('stat card avoids overflow on compact and scaled layouts',
      (tester) async {
    for (final size in [const Size(130, 112), const Size(170, 144)]) {
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          minTextAdapt: true,
          builder: (context, child) => MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(390, 844),
                textScaler: TextScaler.linear(size.width < 150 ? 3 : 1.5),
              ),
              child: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: size.width,
                    height: size.height,
                    child: const StatCard(
                      title: 'Under Maintenance',
                      value: '123456789',
                      icon: Icons.build_rounded,
                      color: Colors.orange,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    }
  });
}
