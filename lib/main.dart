import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';
import 'core/constants/app_constants.dart';
import 'core/services/app_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? configurationError;
  if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
    configurationError =
        'Configure SUPABASE_URL and SUPABASE_ANON_KEY in dart_defines.json, '
        'then run with --dart-define-from-file=dart_defines.json.';
  } else {
    final uri = Uri.tryParse(supabaseUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      configurationError =
          'SUPABASE_URL must be the HTTPS project URL without /rest/v1.';
    }
  }
  if (configurationError != null) {
    runApp(_SupabaseConfigurationApp(message: configurationError));
    return;
  }
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );
  await _runConfiguredApp();
}

Future<void> _runConfiguredApp() async {
  final settings = await AppSettings.load();
  runApp(
    ProviderScope(
      overrides: [
        appSettingsProvider.overrideWith(
          (ref) => AppSettingsController(settings),
        ),
      ],
      child: const ITAssetTrackApp(),
    ),
  );
}

class _SupabaseConfigurationApp extends StatelessWidget {
  const _SupabaseConfigurationApp({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFF071426),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
          ),
        ),
      ),
    );
  }
}
