import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../support/providers/SupportProviders.dart';

class EmployeeDevicesScreen extends ConsumerWidget {
  const EmployeeDevicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devices = ref.watch(assignedDevicesProvider);
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(
        title: const Text('My Devices'),
        actions: [
          IconButton(
            tooltip: 'Scan a device QR code',
            onPressed: () => context.push('/scan'),
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
        ],
      ),
      body: devices.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: AppErrorState(
              message:
                  'Could not load your assigned devices. Pull down to refresh.',
            ),
          ),
        ),
        data: (items) => items.isEmpty
            ? Center(
                child: Text(
                  'No devices are assigned to your account.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(assignedDevicesProvider),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final device = items[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.devices_rounded),
                        ),
                        title: Text(device.deviceName),
                        subtitle: Text(
                          '${device.assetId}\n'
                          '${device.brand ?? ''} ${device.model ?? ''}\n'
                          '${device.condition ?? 'Condition not recorded'} · '
                          '${device.status ?? 'Status not recorded'}',
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push('/device/${device.id}'),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
