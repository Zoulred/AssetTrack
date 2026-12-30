import 'package:flutter/material.dart';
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
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Welcome, $name',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Your devices and IT support, all in one place.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _metricCard(
                    'My devices',
                    devices.asData?.value.length.toString() ?? '—',
                    Icons.devices_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _metricCard(
                    'Open tickets',
                    tickets.asData?.value
                            .where((ticket) => !['resolved', 'closed']
                                .contains(ticket['status']))
                            .length
                            .toString() ??
                        '—',
                    Icons.confirmation_num_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _metricCard(
                    'Device requests',
                    deviceRequests.asData?.value
                            .where((request) => request['status'] == 'pending')
                            .length
                            .toString() ??
                        '—',
                    Icons.laptop_chromebook_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _metricCard(
                    'Maintenance requests',
                    maintenanceRequests.asData?.value
                            .where((request) => request['status'] == 'pending')
                            .length
                            .toString() ??
                        '—',
                    Icons.build_rounded,
                  ),
                ),
              ],
            ),
            if (devices.hasError ||
                tickets.hasError ||
                deviceRequests.hasError ||
                maintenanceRequests.hasError) ...[
              const SizedBox(height: 12),
              Text(
                'Some dashboard information could not be loaded. Pull down to retry.',
                style: TextStyle(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: 24),
            const Text(
              'Quick actions',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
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
            const SizedBox(height: 18),
            const Text(
              'Recently assigned devices',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            devices.when(
              loading: () => const Center(
                  child: Padding(
                      padding: EdgeInsets.all(20),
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
            const SizedBox(height: 12),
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
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.accentCyan),
            const SizedBox(height: 12),
            Text(value,
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            Text(title,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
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
      margin: const EdgeInsets.only(bottom: 12),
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
