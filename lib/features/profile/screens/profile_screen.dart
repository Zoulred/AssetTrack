import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/app_settings.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../authentication/providers/auth_provider.dart';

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

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileProvider);
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          profileAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error: $e'),
            data: (p) {
              final name = p?['full_name'] ??
                  SupabaseService.currentUser?.userMetadata?['full_name'] ??
                  SupabaseService.currentUser?.email?.split('@').first ??
                  'User';
              final email =
                  SupabaseService.currentUser?.email ?? p?['email'] ?? '';
              final role = p?['role'] ?? 'technician';
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: AppColors.primaryBlue,
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : 'U',
                          style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name,
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text(email,
                                style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12)),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                  color: AppColors.accentCyan
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6)),
                              child: Text(role.toUpperCase(),
                                  style: const TextStyle(
                                      color: AppColors.accentCyan,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600)),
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
          const SizedBox(height: 20),
          _section('Account'),
          _item(Icons.edit_rounded, 'Edit Profile',
              () => _editProfile(context, ref)),
          _item(Icons.lock_rounded, 'Change Password',
              () => _changePassword(context, ref)),
          _section('Preferences'),
          _notificationPreference(context, ref),
          _item(Icons.brightness_6_rounded, 'Dark / Light Theme',
              () => _changeTheme(context, ref)),
          _section('Information'),
          _item(Icons.info_outline_rounded, 'About Assetttracker',
              () => _about(context)),
          _item(Icons.help_outline_rounded, 'Help and Support',
              () => _help(context)),
          _item(Icons.privacy_tip_outlined, 'Privacy Policy',
              () => _privacy(context)),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => _logout(context, ref),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Logout'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(t,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.accentCyan)),
      );

  Widget _item(IconData icon, String label, VoidCallback onTap) => Card(
        margin: const EdgeInsets.only(bottom: 8),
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
      margin: const EdgeInsets.only(bottom: 8),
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
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not save notification preference: $error'),
          backgroundColor: AppColors.danger,
        ));
      }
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
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not save theme preference: $error'),
          backgroundColor: AppColors.danger,
        ));
      }
    }
  }

  Future<void> _editProfile(BuildContext context, WidgetRef ref) async {
    final userId = SupabaseService.currentUser?.id;
    if (userId == null) return;
    final current = await ref.read(profileProvider.future);
    final nameCtrl = TextEditingController(
        text: current?['full_name'] ??
            SupabaseService.currentUser?.userMetadata?['full_name'] ??
            '');
    final emailCtrl = TextEditingController(
        text: SupabaseService.currentUser?.email ?? current?['email'] ?? '');
    if (!context.mounted) return;
    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            const SizedBox(height: 8),
            Text(
              'Changing your email may require confirmation from your inbox.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final updatedEmail = emailCtrl.text.trim();
              if (updatedEmail.isEmpty ||
                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                      .hasMatch(updatedEmail)) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Enter a valid email address'),
                    backgroundColor: AppColors.danger));
                return;
              }
              try {
                final currentEmail = SupabaseService.currentUser?.email ?? '';
                await SupabaseService.client.from('profiles').update(
                    {'full_name': nameCtrl.text.trim()}).eq('id', userId);
                final emailChanged =
                    updatedEmail.toLowerCase() != currentEmail.toLowerCase();
                if (emailChanged) {
                  await SupabaseService.client.auth
                      .updateUser(UserAttributes(email: updatedEmail));
                }
                if (context.mounted && dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                  ref.invalidate(profileProvider);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(emailChanged
                        ? 'Profile updated. Confirm the email change from your inbox.'
                        : 'Profile updated'),
                  ));
                }
              } catch (error) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('Could not update profile: $error'),
                    backgroundColor: AppColors.danger,
                  ));
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
  }

  Future<void> _changePassword(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: const Text('Change Password'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'New Password'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (ctrl.text.length < 6) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Min 6 characters'),
                    backgroundColor: AppColors.danger));
                return;
              }
              try {
                await SupabaseService.client.auth
                    .updateUser(UserAttributes(password: ctrl.text));
                if (context.mounted && dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Password updated')));
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Error: $e'),
                      backgroundColor: AppColors.danger));
                }
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  void _about(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: const Text('About Assetttracker'),
        content: const Text(
          'Assetttracker v1.0.2\n\n'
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
            'Assetttracker stores inventory and maintenance data securely '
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
