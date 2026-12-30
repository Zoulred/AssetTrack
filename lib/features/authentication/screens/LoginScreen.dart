import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../providers/AuthProvider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _remember = false;
  bool _loading = false;
  bool _isSignUp = false;
  final _nameCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadRemember();
  }

  Future<void> _loadRemember() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('remember') ?? false) {
      _emailCtrl.text = prefs.getString('email') ?? '';
      setState(() => _remember = true);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final auth = ref.read(authServiceProvider);
      if (_isSignUp) {
        final hasSession = await auth.signUp(
          _emailCtrl.text.trim(),
          _passCtrl.text,
          _nameCtrl.text.trim(),
        );
        if (!hasSession) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Account created. Check your email to confirm it, then sign in.',
                ),
              ),
            );
          }
          return;
        }
      } else {
        await auth.signIn(_emailCtrl.text.trim(), _passCtrl.text);
      }
      final prefs = await SharedPreferences.getInstance();
      if (_remember) {
        await prefs.setBool('remember', true);
        await prefs.setString('email', _emailCtrl.text.trim());
      } else {
        await prefs.setBool('remember', false);
      }
      if (mounted) {
        final profile = await auth.getCurrentProfile();
        if (mounted) {
          context.go(profile.isAdmin ? '/dashboard' : '/employee');
        }
      }
    } catch (e) {
      if (mounted) {
        AppNotifications.showError(
          context,
          message: _friendlyError(e.toString()),
          error: e,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _friendlyError(String e) {
    final message =
        e.replaceFirst(RegExp(r'^(AuthApiException|AuthException):\s*'), '');
    final normalized = message.toLowerCase();
    if (normalized.contains('invalid login')) {
      return 'Invalid email or password';
    }
    if (normalized.contains('already registered')) {
      return 'Email already registered';
    }
    if (normalized.contains('email not confirmed')) {
      return 'Confirm your email before signing in.';
    }
    if (normalized.contains('database error saving new user')) {
      return 'We could not finish creating your account. Please try again later.';
    }
    if (normalized.contains('invalid api key')) {
      return 'Sign-in is temporarily unavailable. Please contact support.';
    }
    return 'We could not sign you in. Check your details and try again.';
  }

  Future<void> _forgotPassword() async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: const Text('Reset Password'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'Email address'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (ctrl.text.isEmpty) return;
              try {
                await ref
                    .read(authServiceProvider)
                    .resetPassword(ctrl.text.trim());
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Reset link sent')),
                  );
                }
              } catch (e) {
                AppNotifications.showError(
                  context,
                  message:
                      'Could not send the password reset link. Please try again.',
                  error: e,
                );
              }
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(24.w),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 40.h),
                Center(
                  child: Container(
                    width: 80.w,
                    height: 80.h,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primaryBlue, AppColors.accentCyan],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(color: AppColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryBlue.withValues(alpha: 0.28),
                          blurRadius: 24.r,
                          spreadRadius: 2.r,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20.r),
                      child: Image.asset(
                        'assets/images/Icon.png',
                        fit: BoxFit.cover,
                        semanticLabel: 'Inventra',
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 24.h),
                Text(_isSignUp ? 'Create Account' : 'Welcome Back',
                    style: AppTextStyles.pageTitle.copyWith(fontSize: 28.sp)),
                SizedBox(height: 8.h),
                Text(
                    _isSignUp
                        ? 'Register to start managing assets'
                        : 'Sign in to continue',
                    style: TextStyle(color: AppColors.textSecondary)),
                SizedBox(height: 32.h),
                if (_isSignUp) ...[
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  SizedBox(height: 16.h),
                ],
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(v)) {
                      return 'Invalid email';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 16.h),
                TextFormField(
                  controller: _passCtrl,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Required';
                    if (v.length < 6) return 'Minimum 6 characters';
                    return null;
                  },
                ),
                SizedBox(height: 12.h),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Checkbox(
                          value: _remember,
                          activeColor: AppColors.primaryBlue,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onChanged: (v) =>
                              setState(() => _remember = v ?? false),
                        ),
                        Text('Remember Me', style: AppTextStyles.body),
                      ],
                    ),
                    if (!_isSignUp)
                      TextButton(
                        onPressed: _forgotPassword,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: EdgeInsets.symmetric(horizontal: 8.w),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text(
                          'Forgot Password?',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.body
                              .copyWith(color: AppColors.accentCyan),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 16.h),
                ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          height: 22.h,
                          width: 22.w,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Text(_isSignUp ? 'Create Account' : 'Login'),
                ),
                SizedBox(height: 16.h),
                Center(
                  child: TextButton(
                    onPressed: () => setState(() {
                      _isSignUp = !_isSignUp;
                      _formKey.currentState?.reset();
                    }),
                    child: Text(
                      _isSignUp
                          ? 'Already have an account? Sign In'
                          : 'Create Account / Sign Up',
                      style: const TextStyle(color: AppColors.accentCyan),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
