import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'core/constants/AppConstants.dart';
import 'core/services/AppSettings.dart';
import 'core/routes/AppRouter.dart';
import 'core/theme/AppTheme.dart';
import 'core/widgets/ConnectivityGate.dart';

class ITAssetTrackApp extends ConsumerWidget {
  const ITAssetTrackApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(appSettingsProvider);
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        AppColors.lightMode = settings.themeMode == ThemeMode.light;
        return MaterialApp.router(
          title: 'Inventra',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: settings.themeMode,
          routerConfig: router,
          builder: (context, child) => ConnectivityGate(
            host: Uri.parse(supabaseUrl).host,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
