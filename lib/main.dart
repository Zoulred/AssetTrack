import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';
import 'core/constants/app_constants.dart';
import 'core/services/app_settings.dart';
import 'core/services/connectivity_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/offline_connection_screen.dart';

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
  final serverUri = Uri.parse(supabaseUrl);
  final hasConnection = await ConnectivityService.hasConnection(
    host: serverUri.host,
  );
  if (!hasConnection) {
    runApp(const _OfflineApp());
    return;
  }
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );
  await _runConfiguredApp();
}

class _OfflineApp extends StatefulWidget {
  const _OfflineApp();

  @override
  State<_OfflineApp> createState() => _OfflineAppState();
}

class _OfflineAppState extends State<_OfflineApp> {
  bool _checking = false;

  Future<void> _retry() async {
    setState(() => _checking = true);
    final connected = await ConnectivityService.hasConnection(
      host: Uri.parse(supabaseUrl).host,
    );
    if (!mounted) return;
    if (connected) {
      await Supabase.initialize(
        url: supabaseUrl,
        publishableKey: supabaseAnonKey,
      );
      if (!mounted) return;
      await _runConfiguredApp();
      if (!mounted) return;
      return;
    }
    setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: OfflineConnectionScreen(
        checking: _checking,
        onRetry: _checking ? null : _retry,
      ),
    );
  }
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
