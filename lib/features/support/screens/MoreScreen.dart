import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/AppTheme.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = [
      _MoreItem(Icons.qr_code_scanner_rounded, 'QR Scanner',
          'Scan a registered device label', '/scan'),
      _MoreItem(Icons.request_quote_outlined, 'Device Requests',
          'Review employee equipment requests', '/admin/requests'),
      _MoreItem(Icons.people_alt_outlined, 'Employees',
          'Manage employee accounts and roles', '/employees'),
      _MoreItem(Icons.analytics_outlined, 'Reports',
          'Review inventory and maintenance reports', '/reports'),
      _MoreItem(Icons.history_rounded, 'Activity Logs',
          'Review recent company IT changes', '/admin/activity'),
      _MoreItem(Icons.notifications_outlined, 'Notifications',
          'See ticket and request updates', '/notifications'),
      _MoreItem(
          Icons.delete_outline_rounded,
          'Recently Deleted',
          'Restore devices deleted in the last 3 days',
          '/devices/recently-deleted'),
      _MoreItem(Icons.settings_outlined, 'Settings',
          'Profile, preferences, and account settings', '/profile'),
    ];

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: EdgeInsets.all(16.r),
        children: items
            .map((item) => Card(
                  margin: EdgeInsets.only(bottom: 12.h),
                  child: ListTile(
                    leading: Icon(item.icon, color: AppColors.accentCyan),
                    title: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title,
                    ),
                    subtitle: Text(item.description),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(item.route),
                  ),
                ))
            .toList(),
      ),
    );
  }
}

class _MoreItem {
  const _MoreItem(this.icon, this.title, this.description, this.route);

  final IconData icon;
  final String title;
  final String description;
  final String route;
}
