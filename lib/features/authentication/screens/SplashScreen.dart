import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/AppConstants.dart';
import '../../../core/services/SupabaseService.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/services/ConnectivityService.dart';
import '../../../core/widgets/OfflineConnectionScreen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  bool _checkingConnection = true;
  String? _startupError;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    final minimumSplashTime = Future<void>.delayed(
      const Duration(milliseconds: 900),
    );
    final serverUri = Uri.tryParse(supabaseUrl);
    final hasConnection = serverUri == null
        ? false
        : await ConnectivityService.hasConnection(host: serverUri.host);
    await minimumSplashTime;
    if (!mounted) return;
    if (!hasConnection) {
      setState(() => _checkingConnection = false);
      return;
    }
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) {
      SupabaseService.setCurrentRole(null);
      context.go('/login');
      return;
    }

    try {
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('role, is_active')
          .eq('id', session.user.id)
          .maybeSingle();
      if (profile == null) {
        throw StateError(
          'Your Inventra profile is missing. Contact your system administrator.',
        );
      }
      if (profile['is_active'] != true) {
        await Supabase.instance.client.auth.signOut();
        SupabaseService.setCurrentRole(null);
        throw StateError(
          'Your account is deactivated. Contact your system administrator.',
        );
      }

      final role = profile['role'] as String?;
      if (role != 'admin' && role != 'employee') {
        throw StateError(
          'Your account has an unsupported role. Contact support.',
        );
      }
      SupabaseService.setCurrentRole(role);
      if (mounted) context.go(role == 'admin' ? '/dashboard' : '/employee');
    } catch (error) {
      if (!mounted) return;
      debugPrint('Startup account check failed: $error');
      setState(() {
        _checkingConnection = false;
        _startupError = error is StateError
            ? error.message.toString()
            : 'Could not verify your account. Please try again.';
      });
    }
  }

  Future<void> _retryConnection() async {
    setState(() {
      _checkingConnection = true;
      _startupError = null;
    });
    await _checkAuth();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: SafeArea(
        child: _startupError != null
            ? Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(32.w),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _startupError!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.danger),
                      ),
                      SizedBox(height: 20.h),
                      ElevatedButton(
                        onPressed: () => context.go('/login'),
                        child: const Text('Go to Sign In'),
                      ),
                      TextButton(
                        onPressed: _retryConnection,
                        child: const Text('Try Again'),
                      ),
                    ],
                  ),
                ),
              )
            : _checkingConnection
                ? Center(
                    child: SingleChildScrollView(
                      child: FadeTransition(
                        opacity: _ctrl,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                          ScaleTransition(
                            scale: _ctrl,
                            child: Container(
                              width: 110.w,
                              height: 110.h,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    AppColors.primaryBlue,
                                    AppColors.accentCyan,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(28.r),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primaryBlue
                                        .withValues(alpha: 0.5),
                                    blurRadius: 30.r,
                                    spreadRadius: 5.r,
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(28.r),
                                child: Image.asset(
                                  'assets/images/Icon.png',
                                  fit: BoxFit.cover,
                                  semanticLabel: 'Inventra',
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 28.h),
                          Text(
                            'Inventra',
                            style: TextStyle(
                              fontSize: 28.sp,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            'Smart Device Inventory Management System',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          SizedBox(height: 40.h),
                            CircularProgressIndicator(
                              color: AppColors.accentCyan,
                              strokeWidth: 2.w,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : OfflineConnectionScreen(
                    checking: false,
                    onRetry: _retryConnection,
                  ),
      ),
    );
  }
}
