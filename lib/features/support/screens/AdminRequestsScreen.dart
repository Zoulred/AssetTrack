import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../dashboard/screens/DashboardScreen.dart';
import '../../devices/screens/DeviceListScreen.dart';
import '../../maintenance/screens/MaintenanceListScreen.dart';
import '../providers/SupportProviders.dart';

class AdminRequestsScreen extends ConsumerWidget {
  const AdminRequestsScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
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
      error: (_, __) => Center(
        child: Padding(
          padding: EdgeInsets.all(24.r),
          child: const AppErrorState(
            message:
                'Could not load device requests. Pull down to refresh and retry.',
          ),
        ),
      ),
      data: (items) => items.isEmpty
          ? Center(
              child: Text('No device requests.',
                  style: AppTextStyles.body
                      .copyWith(color: AppColors.textSecondary)),
            )
          : RefreshIndicator(
              onRefresh: () async => ref.invalidate(deviceRequestsProvider),
              child: ListView.builder(
                padding: EdgeInsets.all(16.r),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final request = items[index];
                  final employee = request['employee'];
                  final employeeName =
                      employee is Map ? employee['full_name'] : 'Employee';
                  final status = request['status']?.toString() ?? 'pending';
                  return Card(
                    margin: EdgeInsets.only(bottom: 14.h),
                    child: Padding(
                      padding: EdgeInsets.all(12.r),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${request['device_type']} · ${request['requested_category']}',
                            style: AppTextStyles.title,
                          ),
                          SizedBox(height: 4.h),
                          Text('$employeeName · $status'),
                          SizedBox(height: 8.h),
                          Text(request['reason']?.toString() ?? ''),
                          if (request['review_notes'] != null) ...[
                            SizedBox(height: 6.h),
                            Text(
                              'Review: ${request['review_notes']}',
                              style: AppTextStyles.body
                                  .copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                          if (status == 'pending') ...[
                            SizedBox(height: 10.h),
                            Wrap(
                              spacing: 8.w,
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
                            SizedBox(height: 10.h),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () =>
                                    _fulfill(context, ref, request),
                                icon: const Icon(Icons.assignment_ind_outlined),
                                label: const Text(
                                  'Assign an available device',
                                  textAlign: TextAlign.center,
                                ),
                              ),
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
      _error(context, 'Could not review the request. Please try again.',
          error: error);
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
      _error(
        context,
        'Could not assign a device to this request. Please try again.',
        error: error,
      );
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
      error: (_, __) => Center(
        child: Padding(
          padding: EdgeInsets.all(24.r),
          child: const AppErrorState(
            message:
                'Could not load maintenance requests. Pull down to refresh and retry.',
          ),
        ),
      ),
      data: (items) => items.isEmpty
          ? Center(
              child: Text('No maintenance requests.',
                  style: AppTextStyles.body
                      .copyWith(color: AppColors.textSecondary)),
            )
          : RefreshIndicator(
              onRefresh: () async =>
                  ref.invalidate(maintenanceRequestsProvider),
              child: ListView.builder(
                padding: EdgeInsets.all(16.r),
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
                  final scheduledDate = DateTime.tryParse(
                      request['scheduled_date']?.toString() ?? '');
                  return Card(
                    margin: EdgeInsets.only(bottom: 14.h),
                    child: Padding(
                      padding: EdgeInsets.all(12.r),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${request['maintenance_type']} · $deviceName',
                            style: AppTextStyles.title,
                          ),
                          SizedBox(height: 4.h),
                          Text('$employeeName · $status'),
                          if (scheduledDate != null) ...[
                            SizedBox(height: 4.h),
                            Text(
                                'Scheduled: ${DateFormat.yMMMd().format(scheduledDate)}'),
                          ],
                          SizedBox(height: 8.h),
                          Text(request['description']?.toString() ?? ''),
                          if (request['review_notes'] != null) ...[
                            SizedBox(height: 6.h),
                            Text('Review: ${request['review_notes']}'),
                          ],
                          if (status == 'pending') ...[
                            SizedBox(height: 10.h),
                            Wrap(
                              spacing: 8.w,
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
                              spacing: 8.w,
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
    final review =
        status == 'approved' ? await _askMaintenanceSchedule(context) : null;
    if (status == 'approved' && review == null) return;
    final notes = status == 'approved'
        ? review!.notes
        : await _reviewNotes(context, status);
    if (notes == null) return;
    try {
      await ref.read(supportServiceProvider).reviewMaintenanceRequest(
            request['id'] as String,
            status: status,
            notes: notes,
            scheduledDate: review?.scheduledDate,
          );
      ref.invalidate(maintenanceRequestsProvider);
      ref.invalidate(maintenanceListProvider);
      ref.invalidate(recentMaintenanceProvider);
      ref.invalidate(notificationsProvider);
    } catch (error) {
      _error(
        context,
        'Could not update the maintenance request. Please try again.',
        error: error,
      );
    }
  }
}

class _MaintenanceReview {
  const _MaintenanceReview({
    required this.notes,
    required this.scheduledDate,
  });

  final String notes;
  final DateTime scheduledDate;
}

Future<_MaintenanceReview?> _askMaintenanceSchedule(
    BuildContext context) async {
  return showDialog<_MaintenanceReview>(
    context: context,
    builder: (_) => const _MaintenanceScheduleDialog(),
  );
}

Future<String?> _reviewNotes(BuildContext context, String status) async {
  return showDialog<String>(
    context: context,
    builder: (_) => _ReviewNoteDialog(status: status),
  );
}

void _error(BuildContext context, String message, {Object? error}) {
  AppNotifications.showError(context, message: message, error: error);
}

class _MaintenanceScheduleDialog extends StatefulWidget {
  const _MaintenanceScheduleDialog();

  @override
  State<_MaintenanceScheduleDialog> createState() =>
      _MaintenanceScheduleDialogState();
}

class _MaintenanceScheduleDialogState
    extends State<_MaintenanceScheduleDialog> {
  final _controller = TextEditingController();
  DateTime _scheduledDate = DateUtils.dateOnly(DateTime.now());

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Approve & schedule maintenance'),
      insetPadding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 24.h),
      content: SizedBox(
        width: 440.w,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: _scheduledDate,
                    firstDate: DateUtils.dateOnly(DateTime.now()),
                    lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
                  );
                  if (selected != null && mounted) {
                    setState(() => _scheduledDate = selected);
                  }
                },
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(DateFormat.yMMMd().format(_scheduledDate)),
              ),
              SizedBox(height: 12.h),
              TextField(
                controller: _controller,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Note for the employee',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(
            context,
            _MaintenanceReview(
              notes: _controller.text.trim(),
              scheduledDate: _scheduledDate,
            ),
          ),
          child: const Text('Approve'),
        ),
      ],
    );
  }
}

class _ReviewNoteDialog extends StatefulWidget {
  const _ReviewNoteDialog({required this.status});

  final String status;

  @override
  State<_ReviewNoteDialog> createState() => _ReviewNoteDialogState();
}

class _ReviewNoteDialogState extends State<_ReviewNoteDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.status == 'rejected' ? 'Reason for rejection' : 'Review note',
      ),
      insetPadding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 24.h),
      content: SizedBox(
        width: 440.w,
        child: SingleChildScrollView(
          child: TextField(
            controller: _controller,
            autofocus: true,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Note for the employee',
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (widget.status == 'rejected' &&
                _controller.text.trim().isEmpty) {
              return;
            }
            Navigator.pop(context, _controller.text.trim());
          },
          child: const Text('Continue'),
        ),
      ],
    );
  }
}
