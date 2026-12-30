import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/services/SupabaseService.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../../shared/widgets/StatCard.dart';
import '../../authentication/providers/AuthProvider.dart';
import '../../devices/services/DeviceService.dart';
import '../../maintenance/services/MaintenanceService.dart';
import '../../support/providers/SupportProviders.dart';

final deviceServiceProvider = Provider((_) => DeviceService());
final maintenanceServiceProvider = Provider((_) => MaintenanceService());

final statsProvider = FutureProvider<Map<String, int>>((ref) async {
  return ref.watch(deviceServiceProvider).getStats();
});

final recentDevicesProvider = FutureProvider((ref) async {
  return ref.watch(deviceServiceProvider).recentlyAdded(limit: 5);
});

final deviceImageBytesProvider =
    FutureProvider.family<Uint8List?, String>((ref, imageUrl) {
  return ref.watch(deviceServiceProvider).downloadImage(imageUrl);
});

final recentMaintenanceProvider = FutureProvider((ref) async {
  return ref.watch(maintenanceServiceProvider).getRecent(limit: 5);
});
final adminMetricsProvider = FutureProvider((ref) {
  return ref.watch(supportServiceProvider).getAdminMetrics();
});

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(statsProvider);
    final metricsAsync = ref.watch(adminMetricsProvider);
    final notificationsAsync = ref.watch(notificationsProvider);
    final user = SupabaseService.currentUser;
    final profile = ref.watch(currentProfileProvider).asData?.value;
    final name = profile?.fullName ??
        user?.userMetadata?['full_name'] ??
        user?.email?.split('@').first ??
        'User';

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(statsProvider);
          ref.invalidate(adminMetricsProvider);
          ref.invalidate(recentDevicesProvider);
          ref.invalidate(recentMaintenanceProvider);
          ref.invalidate(notificationsProvider);
          ref.invalidate(activityLogsProvider);
        },
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.all(20.w),
            children: [
              // Header
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Hello, $name',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.pageTitle
                                .copyWith(fontWeight: FontWeight.w800)),
                        SizedBox(height: 4.h),
                        Text(DateFormat('EEEE, MMM d').format(DateTime.now()),
                            style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12.sp)),
                      ],
                    ),
                  ),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IconButton(
                        icon: Icon(Icons.notifications_outlined,
                            color: AppColors.textPrimary),
                        tooltip: 'Notifications',
                        onPressed: () => context.go('/notifications'),
                      ),
                      if (notificationsAsync.asData?.value
                              .any((item) => item['is_read'] != true) ==
                          true)
                        Positioned(
                          right: 8,
                          top: 8,
                          child: Container(
                            width: 8.w,
                            height: 8.h,
                            decoration: const BoxDecoration(
                              color: AppColors.danger,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                  GestureDetector(
                    onTap: () => context.go('/profile'),
                    child: Container(
                      width: 42.w,
                      height: 42.h,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.primaryBlue, AppColors.accentCyan],
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Center(
                        child: Text(
                          (name.isNotEmpty ? name[0] : 'U').toUpperCase(),
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 24.h),

              // Stats
              statsAsync.when(
                loading: () => Center(
                    child: Padding(
                        padding: EdgeInsets.all(32.w),
                        child: const CircularProgressIndicator())),
                error: (_, __) => const AppErrorState(
                  message: 'Could not load dashboard statistics.',
                ),
                data: (stats) => metricsAsync.when(
                  loading: () => Center(
                      child: Padding(
                          padding: EdgeInsets.all(24.w),
                          child: const CircularProgressIndicator())),
                  error: (_, __) => const AppErrorState(
                    message: 'Could not load dashboard metrics.',
                  ),
                  data: (metrics) => OrientationBuilder(
                    builder: (context, orientation) => LayoutBuilder(
                      builder: (context, constraints) {
                        final minCardWidth =
                            orientation == Orientation.landscape
                                ? 180.w
                                : 150.w;
                        final columns = (constraints.maxWidth / minCardWidth)
                            .floor()
                            .clamp(1, 4)
                            .toInt();
                        final screenHeight = MediaQuery.sizeOf(context).height;
                        final cardHeight = (screenHeight * 0.16)
                            .clamp(112.h, 144.h)
                            .toDouble();
                        final cards = [
                          StatCard(
                              title: 'Total Devices',
                              value: '${stats['total']}',
                              icon: Icons.inventory_2_rounded,
                              color: AppColors.primaryBlue),
                          StatCard(
                              title: 'Active',
                              value: '${stats['active']}',
                              icon: Icons.check_circle_rounded,
                              color: AppColors.success),
                          StatCard(
                              title: 'Under Maintenance',
                              value: '${stats['maintenance']}',
                              icon: Icons.build_rounded,
                              color: AppColors.warning),
                          StatCard(
                              title: 'Disposed',
                              value: '${stats['disposed']}',
                              icon: Icons.delete_rounded,
                              color: AppColors.danger),
                          StatCard(
                              title: 'Available',
                              value: '${stats['available']}',
                              icon: Icons.inventory_outlined,
                              color: AppColors.accentCyan),
                          StatCard(
                              title: 'Assigned',
                              value: '${stats['assigned']}',
                              icon: Icons.assignment_ind_outlined,
                              color: AppColors.primaryBlue),
                          StatCard(
                              title: 'Employees',
                              value: '${metrics['employees']}',
                              icon: Icons.people_alt_outlined,
                              color: AppColors.accentCyan),
                          StatCard(
                              title: 'Open Tickets',
                              value: '${metrics['open_tickets']}',
                              icon: Icons.confirmation_num_outlined,
                              color: AppColors.warning),
                          StatCard(
                              title: 'Pending Device Requests',
                              value: '${metrics['pending_device_requests']}',
                              icon: Icons.request_quote_outlined,
                              color: AppColors.warning),
                          StatCard(
                              title: 'Scheduled Maintenance',
                              value: '${metrics['maintenance_scheduled']}',
                              icon: Icons.event_note_outlined,
                              color: AppColors.success),
                        ];
                        return GridView.builder(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: columns,
                            mainAxisExtent: cardHeight,
                            mainAxisSpacing: 12.h,
                            crossAxisSpacing: 12.w,
                          ),
                          itemCount: cards.length,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemBuilder: (context, index) => cards[index],
                        );
                      },
                    ),
                  ),
                ),
              ),
              SizedBox(height: 28.h),

              // Quick access
              Text('Quick Access', style: AppTextStyles.sectionTitle),
              SizedBox(height: 12.h),
              LayoutBuilder(
                builder: (context, constraints) {
                  const minActionWidth = 76.0;
                  final columns = (constraints.maxWidth / minActionWidth)
                      .floor()
                      .clamp(1, 4);
                  final actionWidth =
                      (constraints.maxWidth - 8.w * (columns - 1)) / columns;
                  final actions = [
                    _quickAction(Icons.devices_rounded, 'Devices',
                        () => context.go('/devices')),
                    _quickAction(Icons.add_box_rounded, 'Add Device',
                        () => context.go('/add-device')),
                    _quickAction(Icons.build_rounded, 'Maintenance',
                        () => context.go('/maintenance')),
                    _quickAction(Icons.qr_code_scanner_rounded, 'Scan QR',
                        () => context.push('/scan')),
                  ];
                  return Wrap(
                    spacing: 8.w,
                    runSpacing: 8.h,
                    children: actions
                        .map((action) => SizedBox(
                              width: actionWidth,
                              child: action,
                            ))
                        .toList(),
                  );
                },
              ),
              SizedBox(height: 28.h),

              // Recent Devices
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Recently Added Devices',
                      style: AppTextStyles.title,
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go('/devices'),
                    child: const Text('View All'),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              ref.watch(recentDevicesProvider).when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, __) => const AppErrorState(
                      message: 'Could not load recent devices.',
                    ),
                    data: (devices) => devices.isEmpty
                        ? const _EmptyMini(label: 'No devices yet')
                        : Column(
                            children: devices
                                .map((d) => Card(
                                      margin: EdgeInsets.only(bottom: 10.h),
                                      child: ListTile(
                                        leading: CircleAvatar(
                                          backgroundColor: AppColors.primaryBlue
                                              .withValues(alpha: 0.2),
                                          child:
                                              _deviceThumbnail(ref, d.imageUrl),
                                        ),
                                        title: Text(d.deviceName,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600)),
                                        subtitle: Text(
                                            '${d.assetId} • ${d.category ?? '-'}',
                                            style: TextStyle(
                                                color: AppColors.textSecondary,
                                                fontSize: 12.sp)),
                                        trailing: const Icon(
                                            Icons.chevron_right_rounded),
                                        onTap: () =>
                                            context.push('/device/${d.id}'),
                                      ),
                                    ))
                                .toList(),
                          ),
                  ),
              SizedBox(height: 20.h),

              // Recent Maintenance
              Text('Recent Maintenance', style: AppTextStyles.title),
              SizedBox(height: 8.h),
              ref.watch(recentMaintenanceProvider).when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, __) => const AppErrorState(
                      message: 'Could not load recent maintenance records.',
                    ),
                    data: (records) => records.isEmpty
                        ? const _EmptyMini(label: 'No maintenance yet')
                        : Column(
                            children: records
                                .map((r) => Card(
                                      margin: EdgeInsets.only(bottom: 10.h),
                                      child: ListTile(
                                        leading: const CircleAvatar(
                                          backgroundColor: Color(0x33FFB020),
                                          child: Icon(Icons.build_rounded,
                                              color: AppColors.warning),
                                        ),
                                        title: Text(r['maintenance_type'] ??
                                            'Maintenance'),
                                        subtitle: Text(
                                            '${r['device_name'] ?? 'Unknown'} • ${r['status']}',
                                            style: TextStyle(
                                                color: AppColors.textSecondary,
                                                fontSize: 12.sp)),
                                      ),
                                    ))
                                .toList(),
                          ),
                  ),
              SizedBox(height: 20.h),

              Row(
                children: [
                  Expanded(
                    child: Text('Recent Activity', style: AppTextStyles.title),
                  ),
                  TextButton(
                    onPressed: () => context.go('/admin/activity'),
                    child: const Text('View All'),
                  ),
                ],
              ),
              ref.watch(activityLogsProvider).when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, __) => const AppErrorState(
                      message: 'Could not load recent activity.',
                    ),
                    data: (items) => items.isEmpty
                        ? const _EmptyMini(label: 'No recent activity')
                        : Column(
                            children: items.take(5).map((item) {
                              final profile = item['profile'];
                              final actor = profile is Map
                                  ? profile['full_name']?.toString() ??
                                      'Former user'
                                  : 'System';
                              return Card(
                                margin: EdgeInsets.only(bottom: 8.h),
                                child: ListTile(
                                  leading: const Icon(Icons.history_rounded),
                                  title: Text(
                                    item['description']?.toString() ?? '',
                                  ),
                                  subtitle: Text(
                                    '$actor · ${item['created_at'] ?? ''}',
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                  ),
              SizedBox(height: 20.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickAction(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.r),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8.h),
        child: Column(
          children: [
            Container(
              width: 52.w,
              height: 52.h,
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(14.r),
              ),
              child: Icon(icon, color: AppColors.accentCyan, size: 26.sp),
            ),
            SizedBox(height: 6.h),
            Text(label,
                style:
                    TextStyle(fontSize: 11.sp, color: AppColors.textSecondary),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _deviceThumbnail(WidgetRef ref, String? imageUrl) {
    const fallback = Icon(
      Icons.devices_rounded,
      color: AppColors.accentCyan,
    );
    if (imageUrl == null || imageUrl.isEmpty) return fallback;

    return ref.watch(deviceImageBytesProvider(imageUrl)).when(
          loading: () => fallback,
          error: (_, __) => fallback,
          data: (bytes) => bytes == null
              ? fallback
              : ClipOval(
                  child: Image.memory(
                    bytes,
                    width: 40.w,
                    height: 40.h,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => fallback,
                  ),
                ),
        );
  }
}

class _EmptyMini extends StatelessWidget {
  final String label;
  const _EmptyMini({required this.label});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inbox_rounded, color: AppColors.textSecondary),
          SizedBox(width: 10.w),
          Expanded(
            child:
                Text(label, style: TextStyle(color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }
}
