import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../../core/services/SupabaseService.dart';
import '../../../shared/models/Device.dart';
import '../../../shared/widgets/DeviceImage.dart';
import '../../dashboard/screens/DashboardScreen.dart';
import 'DeviceListScreen.dart';
import '../../support/providers/SupportProviders.dart';

final deviceDetailsProvider =
    FutureProvider.family<Device?, String>((ref, id) async {
  return ref.watch(deviceServiceProvider).getById(id);
});

final deviceMaintenanceProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>(
  (ref, deviceId) async {
    return ref.watch(maintenanceServiceProvider).getByDevice(deviceId);
  },
);
final deviceAssignmentHistoryProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>(
  (ref, deviceId) =>
      ref.watch(deviceServiceProvider).getAssignmentHistory(deviceId),
);

class DeviceDetailsScreen extends ConsumerWidget {
  final String deviceId;
  const DeviceDetailsScreen({super.key, required this.deviceId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(deviceDetailsProvider(deviceId));
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(
        title: const Text('Device Details'),
        actions: [
          if (SupabaseService.currentRole == 'admin')
            IconButton(
              icon: const Icon(Icons.edit_rounded),
              onPressed: () async {
                await context.push('/edit-device/$deviceId');
                ref.invalidate(deviceDetailsProvider(deviceId));
              },
            ),
          if (SupabaseService.currentRole == 'admin')
            IconButton(
              icon: const Icon(Icons.delete_rounded, color: AppColors.danger),
              onPressed: () => _confirmDelete(context, ref),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(
          child: AppErrorState(message: 'Could not load device details.'),
        ),
        data: (device) {
          if (device == null) {
            return const Center(child: Text('Device not found'));
          }
          return _body(context, ref, device);
        },
      ),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, Device d) {
    final maintAsync = ref.watch(deviceMaintenanceProvider(deviceId));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Image
        Container(
          height: 200,
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: d.imageUrl != null
              ? DeviceImage(imagePath: d.imageUrl!, fallbackSize: 64)
              : const Icon(Icons.devices_rounded,
                  size: 64, color: AppColors.accentCyan),
        ),
        const SizedBox(height: 16),
        Text(d.deviceName,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(d.assetId,
            style: const TextStyle(
                color: AppColors.accentCyan, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        Row(
          children: [
            _badge(d.status ?? 'Unknown', _statusColor(d.status)),
            const SizedBox(width: 8),
            _badge(d.condition ?? '-', AppColors.accentCyan),
            const SizedBox(width: 8),
            _badge(d.category ?? '-', AppColors.textSecondary),
          ],
        ),
        const SizedBox(height: 20),

        // Action buttons
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => _showQR(context, d),
                icon: const Icon(Icons.qr_code_2_rounded),
                label: const Text('QR Code'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: SupabaseService.currentRole == 'admin'
                    ? () => context.push('/maintenance/add?deviceId=${d.id}')
                    : () => context.push(
                        '/employee/requests?new=maintenance&deviceId=${Uri.encodeQueryComponent(d.id)}'),
                icon: const Icon(Icons.build_rounded),
                label: Text(SupabaseService.currentRole == 'admin'
                    ? 'Add Maintenance'
                    : 'Request Maintenance'),
              ),
            ),
          ],
        ),
        if (SupabaseService.currentRole == 'admin') ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _manageAssignment(context, ref, d),
              icon: const Icon(Icons.assignment_ind_outlined),
              label: Text(
                  d.assignedTo == null ? 'Assign Device' : 'Reassign Device'),
            ),
          ),
        ],
        const SizedBox(height: 24),

        _section('Device Information'),
        _infoRow('Brand', d.brand), _infoRow('Model', d.model),
        _infoRow('Serial Number', d.serialNumber),
        _infoRow('Category', d.category),

        _section('Hardware Specifications'),
        _infoRow('Processor', d.processor), _infoRow('RAM', d.ram),
        _infoRow('Storage', d.storage),
        _infoRow('Operating System', d.operatingSystem),

        _section('Assignment'),
        _infoRow('Assigned Employee', d.assignedEmployee),
        _infoRow('Department', d.department),
        _infoRow('Office Location', d.location),
        if (SupabaseService.currentRole == 'admin') ...[
          _section('Assignment History'),
          ref.watch(deviceAssignmentHistoryProvider(d.id)).when(
                loading: () => const Center(
                    child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator())),
                error: (_, __) => const AppErrorState(
                  message: 'Could not load assignment history.',
                ),
                data: (assignments) => assignments.isEmpty
                    ? Text('No assignment history',
                        style: TextStyle(color: AppColors.textSecondary))
                    : Column(
                        children: assignments.map((assignment) {
                          final employee = assignment['employee'];
                          final name = employee is Map
                              ? employee['full_name']?.toString() ?? 'Employee'
                              : 'Employee';
                          final assignedAt = DateTime.tryParse(
                              assignment['assigned_at']?.toString() ?? '');
                          final returnedAt = DateTime.tryParse(
                              assignment['returned_at']?.toString() ?? '');
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(name),
                            subtitle: Text(
                              'Assigned ${assignedAt == null ? '-' : DateFormat.yMMMd().format(assignedAt.toLocal())}'
                              '${returnedAt == null ? ' · Current' : ' · Returned ${DateFormat.yMMMd().format(returnedAt.toLocal())}'}',
                            ),
                          );
                        }).toList(),
                      ),
              ),
        ],

        _section('Timeline'),
        _infoRow(
            'Purchase Date',
            d.purchaseDate != null
                ? DateFormat('MMM dd, yyyy').format(d.purchaseDate!)
                : null),
        _infoRow(
            'Warranty Expiration',
            d.warrantyExpiration != null
                ? DateFormat('MMM dd, yyyy').format(d.warrantyExpiration!)
                : null),

        _section('Maintenance History'),
        maintAsync.when(
          loading: () => const Center(
              child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator())),
          error: (_, __) => const AppErrorState(
            message: 'Could not load maintenance history.',
          ),
          data: (records) => records.isEmpty
              ? Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No maintenance records',
                      style: TextStyle(color: AppColors.textSecondary)))
              : Column(
                  children: records
                      .map((r) => Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: const Icon(Icons.build_rounded,
                                  color: AppColors.warning),
                              title: Text(r['maintenance_type'] ?? '-'),
                              subtitle: Text(
                                  '${r['maintenance_date']} • ${r['status']}\n'
                                  '${r['issue_description'] ?? ''}',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary)),
                              isThreeLine: true,
                            ),
                          ))
                      .toList()),
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Future<void> _manageAssignment(
    BuildContext context,
    WidgetRef ref,
    Device device,
  ) async {
    try {
      final employees = await ref.read(supportServiceProvider).getEmployees();
      if (!context.mounted) return;
      final eligible = employees
          .where((employee) =>
              employee['role'] == 'employee' && employee['is_active'] == true)
          .toList();
      final employeeId = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Assign device to an employee'),
          children: [
            if (device.assignedTo != null)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, ''),
                child: const Text('Unassign current employee'),
              ),
            ...eligible.map((employee) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(
                    context,
                    employee['id'] as String,
                  ),
                  child: Text(
                    '${employee['full_name']} · ${employee['email']}',
                  ),
                )),
            if (eligible.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No active Employee accounts are available.'),
              ),
          ],
        ),
      );
      if (employeeId == null) return;
      if (employeeId.isEmpty) {
        await ref.read(deviceServiceProvider).unassign(device.id);
      } else {
        await ref.read(deviceServiceProvider).assignToEmployee(
              device.id,
              employeeId,
            );
      }
      ref.invalidate(deviceDetailsProvider(device.id));
      ref.invalidate(deviceAssignmentHistoryProvider(device.id));
      ref.invalidate(deviceListProvider);
      ref.invalidate(assignedDevicesProvider);
      ref.invalidate(employeesProvider);
      ref.invalidate(notificationsProvider);
    } catch (error) {
      AppNotifications.showError(
        context,
        message: 'Could not update the device assignment. Please try again.',
        error: error,
      );
    }
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Text(t,
            style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.accentCyan)),
      );

  Widget _infoRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 140,
              child: Text(label,
                  style:
                      TextStyle(color: AppColors.textSecondary, fontSize: 13))),
          Expanded(
              child: Text((value == null || value.isEmpty) ? '-' : value,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }

  Widget _badge(String text, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: c.withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
        child: Text(text,
            style:
                TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w600)),
      );

  Color _statusColor(String? s) {
    switch (s) {
      case 'Active':
        return AppColors.success;
      case 'Under Maintenance':
        return AppColors.warning;
      case 'Inactive':
        return AppColors.textSecondary;
      case 'Disposed':
        return AppColors.danger;
      default:
        return AppColors.textSecondary;
    }
  }

  void _showQR(BuildContext context, Device d) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppColors.cardBg,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(d.deviceName,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(d.assetId,
                  style: const TextStyle(
                      color: AppColors.accentCyan, fontSize: 12)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12)),
                child: QrImageView(
                  data: d.assetId,
                  size: 200,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              Text('Scan to view device info',
                  style:
                      TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: const Text('Delete Device'),
        content: const Text(
            'Move this device to Recently Deleted? It will be permanently deleted after 3 days.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref.read(deviceServiceProvider).delete(deviceId);
        ref.invalidate(deviceListProvider);
        ref.invalidate(statsProvider);
        ref.invalidate(recentDevicesProvider);
        if (context.mounted) context.go('/devices');
      } catch (e) {
        AppNotifications.showError(
          context,
          message: 'Could not delete the device. Please try again.',
          error: e,
        );
      }
    }
  }
}
