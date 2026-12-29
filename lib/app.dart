import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_constants.dart';
import 'core/services/app_settings.dart';
import 'core/theme/app_theme.dart';
import 'core/routes/app_router.dart';
import 'core/widgets/connectivity_gate.dart';

class ITAssetTrackApp extends ConsumerWidget {
  const ITAssetTrackApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(appSettingsProvider);
    AppColors.lightMode = settings.themeMode == ThemeMode.light;
    return MaterialApp.router(
      title: 'Assetttracker',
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
  }
}
