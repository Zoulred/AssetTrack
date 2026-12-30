import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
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
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 900.w),
        child: ListView(
          padding: EdgeInsets.all(16.w),
          children: [
            // Image
            Container(
              height: 200.h,
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(16.r),
              ),
              clipBehavior: Clip.antiAlias,
              child: d.imageUrl != null
                  ? DeviceImage(imagePath: d.imageUrl!, fallbackSize: 64)
                  : Icon(Icons.devices_rounded,
                      size: 64.r, color: AppColors.accentCyan),
            ),
            SizedBox(height: 16.h),
            Text(d.deviceName, style: AppTextStyles.pageTitle),
            SizedBox(height: 4.h),
            Text(d.assetId,
                style: AppTextStyles.body.copyWith(
                    color: AppColors.accentCyan, fontWeight: FontWeight.w600)),
            SizedBox(height: 12.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                _badge(d.status ?? 'Unknown', _statusColor(d.status)),
                _badge(d.condition ?? '-', AppColors.accentCyan),
                _badge(d.category ?? '-', AppColors.textSecondary),
              ],
            ),
            SizedBox(height: 20.h),

            // Action buttons
            LayoutBuilder(
              builder: (context, constraints) {
                final actions = [
                  ElevatedButton.icon(
                    onPressed: () => _showQR(context, d),
                    icon: const Icon(Icons.qr_code_2_rounded),
                    label: const Text('QR Code'),
                  ),
                  ElevatedButton.icon(
                    onPressed: SupabaseService.currentRole == 'admin'
                        ? () =>
                            context.push('/maintenance/add?deviceId=${d.id}')
                        : () => context.push(
                            '/employee/requests?new=maintenance&deviceId=${Uri.encodeQueryComponent(d.id)}'),
                    icon: const Icon(Icons.build_rounded),
                    label: Text(SupabaseService.currentRole == 'admin'
                        ? 'Add Maintenance'
                        : 'Request Maintenance'),
                  ),
                ];
                if (constraints.maxWidth < 520.w) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      actions[0],
                      SizedBox(height: 8.h),
                      actions[1],
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: actions[0]),
                    SizedBox(width: 12.w),
                    Expanded(child: actions[1]),
                  ],
                );
              },
            ),
            if (SupabaseService.currentRole == 'admin') ...[
              SizedBox(height: 10.h),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _manageAssignment(context, ref, d),
                  icon: const Icon(Icons.assignment_ind_outlined),
                  label: Text(d.assignedTo == null
                      ? 'Assign Device'
                      : 'Reassign Device'),
                ),
              ),
            ],
            SizedBox(height: 24.h),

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
                    loading: () => Center(
                        child: Padding(
                            padding: EdgeInsets.all(12.r),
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
                                  ? employee['full_name']?.toString() ??
                                      'Employee'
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
              loading: () => Center(
                  child: Padding(
                      padding: EdgeInsets.all(20.r),
                      child: CircularProgressIndicator())),
              error: (_, __) => const AppErrorState(
                message: 'Could not load maintenance history.',
              ),
              data: (records) => records.isEmpty
                  ? Padding(
                      padding: EdgeInsets.all(16.r),
                      child: Text('No maintenance records',
                          style: TextStyle(color: AppColors.textSecondary)))
                  : Column(
                      children: records
                          .map((r) => Card(
                                margin: EdgeInsets.only(bottom: 8.h),
                                child: Padding(
                                  padding: EdgeInsets.all(12.r),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.build_rounded,
                                              color: AppColors.warning,
                                              size: 20.r),
                                          SizedBox(width: 8.w),
                                          Expanded(
                                            child: Text(
                                              r['maintenance_type'] ?? '-',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyles.title,
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 4.h),
                                      Text(
                                        '${r['maintenance_date']} • ${r['status']}',
                                        style: AppTextStyles.caption.copyWith(
                                            color: AppColors.textSecondary),
                                      ),
                                      if ((r['issue_description'] ?? '')
                                          .toString()
                                          .isNotEmpty) ...[
                                        SizedBox(height: 6.h),
                                        Text(
                                          r['issue_description'].toString(),
                                          style: AppTextStyles.body.copyWith(
                                              color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ))
                          .toList()),
            ),
            SizedBox(height: 40.h),
          ],
        ),
      ),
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
              Padding(
                padding: EdgeInsets.all(16.r),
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
        padding: EdgeInsets.only(top: 20.h, bottom: 10.h),
        child: Text(t,
            style: AppTextStyles.title.copyWith(color: AppColors.accentCyan)),
      );

  Widget _infoRow(String label, String? value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(label,
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary)),
          ),
          SizedBox(width: 12.w),
          Expanded(
              flex: 6,
              child: Text((value == null || value.isEmpty) ? '-' : value,
                  style: AppTextStyles.caption
                      .copyWith(fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }

  Widget _badge(String text, Color c) => Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
        decoration: BoxDecoration(
            color: c.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(8.r)),
        child: Text(text,
            style: AppTextStyles.caption.copyWith(
                color: c, fontSize: 11.sp, fontWeight: FontWeight.w600)),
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
          padding: EdgeInsets.all(20.r),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(d.deviceName, style: AppTextStyles.title),
              SizedBox(height: 4.h),
              Text(d.assetId,
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.accentCyan)),
              SizedBox(height: 16.h),
              Container(
                padding: EdgeInsets.all(16.r),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12.r)),
                child: QrImageView(
                  data: d.assetId,
                  size: 200.r,
                  backgroundColor: Colors.white,
                ),
              ),
              SizedBox(height: 12.h),
              Text('Scan to view device info',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textSecondary)),
              SizedBox(height: 12.h),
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
