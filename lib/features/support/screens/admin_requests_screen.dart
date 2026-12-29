import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../dashboard/screens/dashboard_screen.dart';
import '../../devices/screens/device_list_screen.dart';
import '../../maintenance/screens/maintenance_list_screen.dart';
import '../providers/support_providers.dart';

class AdminRequestsScreen extends ConsumerWidget {
  const AdminRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.primaryBg,
        appBar: AppBar(
          title: const Text('Requests'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Devices'),
              Tab(text: 'Maintenance'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _DeviceRequestList(),
            _MaintenanceRequestList(),
          ],
        ),
      ),
    );
  }
}

class _DeviceRequestList extends ConsumerWidget {
  const _DeviceRequestList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(deviceRequestsProvider);
    return requests.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not load device requests: $error',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.danger),
          ),
        ),
      ),
      data: (items) => items.isEmpty
          ? Center(
              child: Text('No device requests.',
                  style: TextStyle(color: AppColors.textSecondary)),
            )
          : RefreshIndicator(
              onRefresh: () async => ref.invalidate(deviceRequestsProvider),
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final request = items[index];
                  final employee = request['employee'];
                  final employeeName =
                      employee is Map ? employee['full_name'] : 'Employee';
                  final status = request['status']?.toString() ?? 'pending';
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${request['device_type']} · ${request['requested_category']}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 4),
                          Text('$employeeName · $status'),
                          const SizedBox(height: 8),
                          Text(request['reason']?.toString() ?? ''),
                          if (request['review_notes'] != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Review: ${request['review_notes']}',
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          ],
                          if (status == 'pending') ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              children: [
                                OutlinedButton(
                                  onPressed: () => _review(
                                    context,
                                    ref,
                                    request,
                                    'rejected',
                                  ),
                                  child: const Text('Reject'),
                                ),
                                ElevatedButton(
                                  onPressed: () => _review(
                                    context,
                                    ref,
                                    request,
                                    'approved',
                                  ),
                                  child: const Text('Approve'),
                                ),
                              ],
                            ),
                          ],
                          if (status == 'approved') ...[
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              onPressed: () => _fulfill(context, ref, request),
                              icon: const Icon(Icons.assignment_ind_outlined),
                              label: const Text('Assign an available device'),
                            ),
                          ],
                          if (status == 'fulfilled')
                            const Chip(label: Text('Fulfilled')),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  Future<void> _review(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> request,
    String status,
  ) async {
    final notes = await _reviewNotes(context, status);
    if (notes == null) return;
    try {
      await ref.read(supportServiceProvider).reviewDeviceRequest(
            request['id'] as String,
            status: status,
            notes: notes,
          );
      ref.invalidate(deviceRequestsProvider);
      ref.invalidate(notificationsProvider);
    } catch (error) {
      _error(context, 'Could not review request: $error');
    }
  }

  Future<void> _fulfill(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> request,
  ) async {
    try {
      final choices =
          await ref.read(supportServiceProvider).getAvailableDevices();
      if (!context.mounted) return;
      if (choices.isEmpty) {
        _error(context, 'There are no unassigned devices available.');
        return;
      }
      final deviceId = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Select a device to assign'),
          children: choices
              .map((device) => SimpleDialogOption(
                    onPressed: () =>
                        Navigator.pop(context, device['id'] as String),
                    child: Text(
                      '${device['asset_id']} · ${device['device_name']}',
                    ),
                  ))
              .toList(),
        ),
      );
      if (deviceId == null) return;
      await ref.read(supportServiceProvider).fulfillDeviceRequest(
            request['id'] as String,
            deviceId,
          );
      ref.invalidate(deviceRequestsProvider);
      ref.invalidate(deviceListProvider);
      ref.invalidate(employeesProvider);
      ref.invalidate(notificationsProvider);
    } catch (error) {
      _error(context, 'Could not fulfill request: $error');
    }
  }
}

class _MaintenanceRequestList extends ConsumerWidget {
  const _MaintenanceRequestList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(maintenanceRequestsProvider);
    return requests.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not load maintenance requests: $error',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.danger),
          ),
        ),
      ),
      data: (items) => items.isEmpty
          ? Center(
              child: Text('No maintenance requests.',
                  style: TextStyle(color: AppColors.textSecondary)),
            )
          : RefreshIndicator(
              onRefresh: () async =>
                  ref.invalidate(maintenanceRequestsProvider),
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final request = items[index];
                  final employee = request['employee'];
                  final device = request['devices'];
                  final deviceName = device is Map
                      ? '${device['asset_id']} · ${device['device_name']}'
                      : 'Device';
                  final employeeName =
                      employee is Map ? employee['full_name'] : 'Employee';
                  final status = request['status']?.toString() ?? 'pending';
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${request['maintenance_type']} · $deviceName',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 4),
                          Text('$employeeName · $status'),
                          const SizedBox(height: 8),
                          Text(request['description']?.toString() ?? ''),
                          if (request['review_notes'] != null) ...[
                            const SizedBox(height: 6),
                            Text('Review: ${request['review_notes']}'),
                          ],
                          if (status == 'pending') ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              children: [
                                OutlinedButton(
                                  onPressed: () => _review(
                                    context,
                                    ref,
                                    request,
                                    'rejected',
                                  ),
                                  child: const Text('Reject'),
                                ),
                                ElevatedButton(
                                  onPressed: () => _review(
                                    context,
                                    ref,
                                    request,
                                    'approved',
                                  ),
                                  child: const Text('Approve & schedule'),
                                ),
                              ],
                            ),
                          ],
                          if (status == 'approved')
                            Wrap(
                              spacing: 8,
                              children: [
                                TextButton(
                                  onPressed: () => _review(
                                    context,
                                    ref,
                                    request,
                                    'in_progress',
                                  ),
                                  child: const Text('Start work'),
                                ),
                                TextButton(
                                  onPressed: () => _review(
                                    context,
                                    ref,
                                    request,
                                    'completed',
                                  ),
                                  child: const Text('Complete'),
                                ),
                              ],
                            ),
                          if (status == 'in_progress')
                            TextButton(
                              onPressed: () => _review(
                                context,
                                ref,
                                request,
                                'completed',
                              ),
                              child: const Text('Mark completed'),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  Future<void> _review(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> request,
    String status,
  ) async {
    final notes = await _reviewNotes(context, status);
    if (notes == null) return;
    try {
      await ref.read(supportServiceProvider).reviewMaintenanceRequest(
            request['id'] as String,
            status: status,
            notes: notes,
          );
      ref.invalidate(maintenanceRequestsProvider);
      ref.invalidate(maintenanceListProvider);
      ref.invalidate(recentMaintenanceProvider);
      ref.invalidate(notificationsProvider);
    } catch (error) {
      _error(context, 'Could not update maintenance request: $error');
    }
  }
}

Future<String?> _reviewNotes(BuildContext context, String status) async {
  final controller = TextEditingController();
  final notes = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title:
          Text(status == 'rejected' ? 'Reason for rejection' : 'Review note'),
      content: TextField(
        controller: controller,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        decoration: const InputDecoration(labelText: 'Note for the employee'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (status == 'rejected' && controller.text.trim().isEmpty) return;
            Navigator.pop(context, controller.text.trim());
          },
          child: const Text('Continue'),
        ),
      ],
    ),
  );
  controller.dispose();
  return notes;
}

void _error(BuildContext context, String message) {
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: AppColors.danger,
    ));
  }
}
