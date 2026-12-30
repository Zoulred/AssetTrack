import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/AppSettings.dart';
import '../../../core/services/SupabaseService.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../authentication/providers/AuthProvider.dart';

final profileImageProvider =
    FutureProvider.family<Uint8List?, String>((ref, userId) async {
  try {
    return await SupabaseService.client.storage
        .from('profile-images')
        .download('$userId/avatar');
  } catch (_) {
    return null;
  }
});

final profileProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  ref.watch(authStateProvider);
  final userId = SupabaseService.currentUser?.id;
  if (userId == null) return null;
  final data = await SupabaseService.client
      .from('profiles')
      .select()
      .eq('id', userId)
      .maybeSingle();
  final authEmail = SupabaseService.currentUser?.email;
  if (data != null && authEmail != null && data['email'] != authEmail) {
    await SupabaseService.client
        .from('profiles')
        .update({'email': authEmail}).eq('id', userId);
    data['email'] = authEmail;
  }
  return data;
});

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _uploadingAvatar = false;

  Future<void> _pickAndUploadAvatar() async {
    final userId = SupabaseService.currentUser?.id;
    if (userId == null) return;
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 512,
    );
    if (image == null || !mounted) return;
    setState(() => _uploadingAvatar = true);
    try {
      final bytes = await image.readAsBytes();
      await SupabaseService.client.storage
          .from('profile-images')
          .uploadBinary(
            '$userId/avatar',
            bytes,
            fileOptions: const FileOptions(
              upsert: true,
              contentType: 'image/jpeg',
            ),
          );
      ref.invalidate(profileImageProvider(userId));
    } catch (error) {
      if (mounted) {
        AppNotifications.showError(
          context,
          message: 'Could not upload profile image. Please try again.',
          error: error,
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final userId = SupabaseService.currentUser?.id;
    final avatarAsync =
        userId != null ? ref.watch(profileImageProvider(userId)) : null;
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: ListView(
        padding: EdgeInsets.all(16.w),
        children: [
          profileAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const AppErrorState(
              message: 'Could not load your profile. Please try again.',
            ),
            data: (p) {
              final name = p?['full_name'] ??
                  SupabaseService.currentUser?.userMetadata?['full_name'] ??
                  SupabaseService.currentUser?.email?.split('@').first ??
                  'User';
              final email =
                  SupabaseService.currentUser?.email ?? p?['email'] ?? '';
              final role = p?['role'] ?? 'employee';
              return Card(
                child: Padding(
                  padding: EdgeInsets.all(16.w),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: _uploadingAvatar ? null : _pickAndUploadAvatar,
                        child: Stack(
                          children: [
                            CircleAvatar(
                              radius: 32.r,
                              backgroundColor: AppColors.primaryBlue,
                              backgroundImage: avatarAsync?.asData?.value != null
                                  ? MemoryImage(avatarAsync!.asData!.value!)
                                  : null,
                              child: avatarAsync?.asData?.value == null
                                  ? _uploadingAvatar
                                      ? SizedBox(
                                          width: 20.w,
                                          height: 20.h,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          name.isNotEmpty
                                              ? name[0].toUpperCase()
                                              : 'U',
                                          style: AppTextStyles.title.copyWith(
                                            fontSize: 26.sp,
                                            color: Colors.white,
                                          ),
                                        )
                                  : null,
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: EdgeInsets.all(3.r),
                                decoration: BoxDecoration(
                                  color: AppColors.accentCyan,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.camera_alt_rounded,
                                    size: 12.r, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 16.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: AppTextStyles.title.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Text(email,
                                style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12.sp)),
                            SizedBox(height: 6.h),
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 8.w, vertical: 3.h),
                              decoration: BoxDecoration(
                                  color: AppColors.accentCyan
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6.r)),
                              child: Text(role.toUpperCase(),
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.accentCyan,
                                    fontSize: 10.sp,
                                    fontWeight: FontWeight.w600,
                                  )),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          SizedBox(height: 20.h),
          _section('Account'),
          _item(Icons.edit_rounded, 'Edit Profile',
              () => _editProfile(context, ref)),
          _item(Icons.lock_rounded, 'Change Password',
              () => _changePassword(context)),
          _section('Preferences'),
          _notificationPreference(context, ref),
          _item(Icons.brightness_6_rounded, 'Dark / Light Theme',
              () => _changeTheme(context, ref)),
          _section('Information'),
          _item(Icons.info_outline_rounded, 'About Inventra',
              () => _about(context)),
          _item(Icons.help_outline_rounded, 'Help and Support',
              () => _help(context)),
          _item(Icons.privacy_tip_outlined, 'Privacy Policy',
              () => _privacy(context)),
          SizedBox(height: 20.h),
          ElevatedButton.icon(
            onPressed: () => _logout(context, ref),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Logout'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
          ),
          SizedBox(height: 40.h),
        ],
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: EdgeInsets.only(top: 16.h, bottom: 8.h),
        child: Text(
          t,
          style: AppTextStyles.caption.copyWith(
            fontSize: 13.sp,
            fontWeight: FontWeight.bold,
            color: AppColors.accentCyan,
          ),
        ),
      );

  Widget _item(IconData icon, String label, VoidCallback onTap) => Card(
        margin: EdgeInsets.only(bottom: 8.h),
        child: ListTile(
          leading: Icon(icon, color: AppColors.accentCyan),
          title: Text(label),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
      );

  Widget _notificationPreference(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(appSettingsProvider).maintenanceAlertsEnabled;
    return Card(
      margin: EdgeInsets.only(bottom: 8.h),
      child: SwitchListTile(
        secondary: const Icon(Icons.notifications_outlined,
            color: AppColors.accentCyan),
        title: const Text('Notification Preferences'),
        subtitle: const Text('Show the maintenance alert on the dashboard'),
        value: enabled,
        onChanged: (value) => _setMaintenanceAlerts(
          context: context,
          ref: ref,
          enabled: value,
        ),
      ),
    );
  }

  Future<void> _setMaintenanceAlerts({
    required BuildContext context,
    required WidgetRef ref,
    required bool enabled,
  }) async {
    try {
      await ref
          .read(appSettingsProvider.notifier)
          .setMaintenanceAlertsEnabled(enabled);
    } catch (error) {
      AppNotifications.showError(
        context,
        message:
            'Could not save your notification preference. Please try again.',
        error: error,
      );
    }
  }

  Future<void> _changeTheme(BuildContext context, WidgetRef ref) async {
    final current = ref.read(appSettingsProvider).themeMode;
    final selected = await showDialog<ThemeMode>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Choose Theme'),
        children: [
          for (final mode in [ThemeMode.dark, ThemeMode.light])
            RadioListTile<ThemeMode>(
              value: mode,
              groupValue: current,
              title: Text(mode == ThemeMode.dark ? 'Dark' : 'Light'),
              onChanged: (value) => Navigator.pop(dialogContext, value),
            ),
        ],
      ),
    );
    if (selected == null) return;
    try {
      await ref.read(appSettingsProvider.notifier).setThemeMode(selected);
    } catch (error) {
      AppNotifications.showError(
        context,
        message: 'Could not save your theme preference. Please try again.',
        error: error,
      );
    }
  }

  Future<void> _editProfile(BuildContext context, WidgetRef ref) async {
    final userId = SupabaseService.currentUser?.id;
    if (userId == null) return;
    Map<String, dynamic>? current;
    try {
      current = await ref.read(profileProvider.future);
    } catch (error) {
      AppNotifications.showError(
        context,
        message: 'Could not load your profile for editing. Please try again.',
        error: error,
      );
      return;
    }
    if (!context.mounted) return;

    final initialName = current?['full_name'] ??
        SupabaseService.currentUser?.userMetadata?['full_name'] ??
        '';
    final initialEmail =
        SupabaseService.currentUser?.email ?? current?['email'] ?? '';
    final result = await showDialog<_ProfileEditResult>(
      context: context,
      builder: (_) => _EditProfileDialog(
        initialName: initialName.toString(),
        initialEmail: initialEmail.toString(),
      ),
    );
    if (result == null || !context.mounted) return;

    try {
      final currentEmail = SupabaseService.currentUser?.email ?? '';
      await SupabaseService.client
          .from('profiles')
          .update({'full_name': result.fullName}).eq('id', userId);
      final emailChanged =
          result.email.toLowerCase() != currentEmail.toLowerCase();
      if (emailChanged) {
        await SupabaseService.client.auth
            .updateUser(UserAttributes(email: result.email));
      }
      if (context.mounted) {
        ref.invalidate(profileProvider);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(emailChanged
              ? 'Profile updated. Confirm the email change from your inbox.'
              : 'Profile updated'),
        ));
      }
    } catch (error) {
      AppNotifications.showError(
        context,
        message: 'Could not update your profile. Please try again.',
        error: error,
      );
    }
  }

  Future<void> _changePassword(BuildContext context) async {
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (password == null || !context.mounted) return;

    try {
      await SupabaseService.client.auth
          .updateUser(UserAttributes(password: password));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password updated')),
        );
      }
    } catch (error) {
      AppNotifications.showError(
        context,
        message: 'Could not update your password. Please try again.',
        error: error,
      );
    }
  }

  void _about(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: const Text('About Inventra'),
        content: const Text(
          'Inventra v1.0.2\n\n'
          'Smart Device Inventory Management System\n\n'
          'Designed for IT Specialists, Technicians, and Administrators '
          'to manage organizational IT equipment efficiently.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _help(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: const Text('Help & Support'),
        content: const Text(
          'For assistance, contact your IT administrator.\n\n'
          'Common tasks:\n'
          '• Use the + button to add devices\n'
          '• Scan QR codes to view devices\n'
          '• View reports from the dashboard\n'
          '• Track maintenance in the Maintenance tab',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _privacy(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: const Text('Privacy Policy'),
        content: const SingleChildScrollView(
          child: Text(
            'Inventra stores inventory and maintenance data securely '
            'in Supabase. Only authenticated users can access device records. '
            'Personal information is limited to assigned employee names, '
            'departments, and locations necessary for asset tracking. '
            'No data is shared with third parties.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('email');
      await ref.read(authServiceProvider).signOut();
      if (context.mounted) context.go('/login');
    }
  }
}

class _ProfileEditResult {
  const _ProfileEditResult({
    required this.fullName,
    required this.email,
  });

  final String fullName;
  final String email;
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({
    required this.initialName,
    required this.initialEmail,
  });

  final String initialName;
  final String initialEmail;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(text: widget.initialName);
  late final _emailController =
      TextEditingController(text: widget.initialEmail);

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      backgroundColor: AppColors.cardBg,
      title: const Text('Edit Profile'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            SizedBox(height: 12.h),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: (value) {
                if (value == null ||
                    !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                        .hasMatch(value.trim())) {
                  return 'Enter a valid email address';
                }
                return null;
              },
            ),
            SizedBox(height: 8.h),
            Text(
              'Changing your email may require confirmation from your inbox.',
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context).pop(
              _ProfileEditResult(
                fullName: _nameController.text.trim(),
                email: _emailController.text.trim(),
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBg,
      title: const Text('Change Password'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _passwordController,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'New Password'),
          validator: (value) => value == null || value.length < 6
              ? 'Password must be at least 6 characters'
              : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context).pop(_passwordController.text);
          },
          child: const Text('Update'),
        ),
      ],
    );
  }
}
