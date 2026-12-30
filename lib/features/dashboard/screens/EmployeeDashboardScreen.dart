import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../authentication/providers/AuthProvider.dart';
import '../../support/providers/SupportProviders.dart';

class EmployeeDashboardScreen extends ConsumerWidget {
  const EmployeeDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).asData?.value;
    final devices = ref.watch(assignedDevicesProvider);
    final tickets = ref.watch(ticketsProvider);
    final deviceRequests = ref.watch(deviceRequestsProvider);
    final maintenanceRequests = ref.watch(maintenanceRequestsProvider);
    final name = profile?.fullName.split(' ').first ?? 'there';

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(
        title: const Text('Inventra'),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.push('/notifications'),
            icon: const Icon(Icons.notifications_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(assignedDevicesProvider);
          ref.invalidate(ticketsProvider);
          ref.invalidate(deviceRequestsProvider);
          ref.invalidate(maintenanceRequestsProvider);
          ref.invalidate(notificationsProvider);
        },
        child: ListView(
          padding: EdgeInsets.all(20.w),
          children: [
            Text(
              'Welcome, $name',
              style: AppTextStyles.pageTitle.copyWith(fontSize: 24.sp),
            ),
            SizedBox(height: 6.h),
            Text(
              'Your devices and IT support, all in one place.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            SizedBox(height: 20.h),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 340.w ? 1 : 2;
                final cardWidth = (constraints.maxWidth -
                        10.w * (columns - 1)) /
                    columns;
                final cards = [
                  _metricCard(
                    'My devices',
                    devices.asData?.value.length.toString() ?? '—',
                    Icons.devices_rounded,
                  ),
                  _metricCard(
                    'Open tickets',
                    tickets.asData?.value
                            .where((ticket) => !['resolved', 'closed']
                                .contains(ticket['status']))
                            .length
                            .toString() ??
                        '—',
                    Icons.confirmation_num_rounded,
                  ),
                  _metricCard(
                    'Device requests',
                    deviceRequests.asData?.value
                            .where((request) => request['status'] == 'pending')
                            .length
                            .toString() ??
                        '—',
                    Icons.laptop_chromebook_rounded,
                  ),
                  _metricCard(
                    'Maintenance requests',
                    maintenanceRequests.asData?.value
                            .where((request) => request['status'] == 'pending')
                            .length
                            .toString() ??
                        '—',
                    Icons.build_rounded,
                  ),
                ];
                return Wrap(
                  spacing: 10.w,
                  runSpacing: 10.h,
                  children: cards
                      .map((card) => SizedBox(width: cardWidth, child: card))
                      .toList(),
                );
              },
            ),
            if (devices.hasError ||
                tickets.hasError ||
                deviceRequests.hasError ||
                maintenanceRequests.hasError) ...[
              SizedBox(height: 12.h),
              Text(
                'Some dashboard information could not be loaded. Pull down to retry.',
                style: TextStyle(color: AppColors.danger),
              ),
            ],
            SizedBox(height: 24.h),
            Text('Quick actions', style: AppTextStyles.sectionTitle),
            SizedBox(height: 10.h),
            _action(
              context,
              icon: Icons.report_problem_outlined,
              title: 'Report an issue',
              subtitle: 'Create a support ticket for IT',
              onTap: () => context.push('/employee/tickets/new'),
            ),
            _action(
              context,
              icon: Icons.add_box_outlined,
              title: 'Request a device',
              subtitle: 'Ask for equipment you need',
              onTap: () => context.push('/employee/requests?new=device'),
            ),
            _action(
              context,
              icon: Icons.handyman_outlined,
              title: 'Request maintenance',
              subtitle: 'Report a problem with an assigned device',
              onTap: () => context.push('/employee/requests?new=maintenance'),
            ),
            _action(
              context,
              icon: Icons.devices_outlined,
              title: 'My devices',
              subtitle: 'View devices assigned to you',
              onTap: () => context.go('/employee/devices'),
            ),
            SizedBox(height: 18.h),
            Text('Recently assigned devices',
                style: AppTextStyles.sectionTitle),
            SizedBox(height: 8.h),
            devices.when(
              loading: () => const Center(
                  child: Padding(
                      padding: EdgeInsets.all(20.w),
                      child: CircularProgressIndicator())),
              error: (_, __) => const AppErrorState(
                message: 'Could not load assigned devices. Please try again.',
              ),
              data: (items) => items.isEmpty
                  ? Text(
                      'No devices are assigned to you yet.',
                      style: TextStyle(color: AppColors.textSecondary),
                    )
                  : Column(
                      children: items
                          .take(3)
                          .map((device) => Card(
                                child: ListTile(
                                  leading: const Icon(Icons.devices_rounded),
                                  title: Text(device.deviceName),
                                  subtitle: Text(
                                      '${device.assetId} · ${device.status ?? 'Unknown'}'),
                                  trailing:
                                      const Icon(Icons.chevron_right_rounded),
                                  onTap: () =>
                                      context.push('/device/${device.id}'),
                                ),
                              ))
                          .toList(),
                    ),
            ),
            SizedBox(height: 12.h),
            TextButton(
              onPressed: () => context.push('/notifications'),
              child: const Text('View notifications'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricCard(String title, String value, IconData icon) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(14.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.accentCyan),
            SizedBox(height: 12.h),
            Text(value,
                style:
                    AppTextStyles.title.copyWith(fontSize: 22.sp)),
            Text(title,
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }

  Widget _action(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: EdgeInsets.only(bottom: 12.h),
      child: ListTile(
        leading: Icon(icon, color: AppColors.accentCyan),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}
