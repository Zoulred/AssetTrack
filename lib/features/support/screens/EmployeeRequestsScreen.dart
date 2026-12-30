import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../../core/theme/AppTheme.dart';
import '../providers/SupportProviders.dart';

class EmployeeRequestsScreen extends ConsumerStatefulWidget {
  const EmployeeRequestsScreen({
    super.key,
    this.initialRequestType,
    this.initialDeviceId,
  });

  final String? initialRequestType;
  final String? initialDeviceId;

  @override
  ConsumerState<EmployeeRequestsScreen> createState() =>
      _EmployeeRequestsScreenState();
}

class _EmployeeRequestsScreenState
    extends ConsumerState<EmployeeRequestsScreen> {
  bool _initialDialogShown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialDialogShown &&
        (widget.initialRequestType == 'device' ||
            widget.initialRequestType == 'maintenance')) {
      _initialDialogShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showForm(
            widget.initialRequestType!,
            initialDeviceId: widget.initialDeviceId,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final deviceRequests = ref.watch(deviceRequestsProvider);
    final maintenanceRequests = ref.watch(maintenanceRequestsProvider);
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(
        title: const Text('My Requests'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'New request',
            icon: const Icon(Icons.add_rounded),
            onSelected: _showForm,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'device', child: Text('Request a device')),
              PopupMenuItem(
                  value: 'maintenance', child: Text('Request maintenance')),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(deviceRequestsProvider);
          ref.invalidate(maintenanceRequestsProvider);
        },
        child: ListView(
          padding: EdgeInsets.all(16.r),
          children: [
            Text(
              'Device requests',
              style: AppTextStyles.sectionTitle,
            ),
            SizedBox(height: 8.h),
            deviceRequests.when(
              loading: () => Center(
                child: Padding(
                  padding: EdgeInsets.all(12.r),
                  child: const CircularProgressIndicator(),
                ),
              ),
              error: (_, __) => const AppErrorState(
                message: 'Could not load device requests. Pull down to retry.',
              ),
              data: (items) {
                final mine = items;
                return mine.isEmpty
                    ? _empty('No device requests yet.')
                    : Column(
                        children: mine
                            .map((request) => _requestCard(
                                  title: request['device_type']?.toString() ??
                                      'Device request',
                                  subtitle:
                                      '${request['requested_category']} · ${request['status']}\n${request['reason']}',
                                  status: request['status']?.toString() ??
                                      'pending',
                                  reviewNotes:
                                      request['review_notes']?.toString(),
                                  onCancel: request['status'] == 'pending'
                                      ? () => _cancelDevice(
                                            request['id'] as String,
                                          )
                                      : null,
                                ))
                            .toList(),
                      );
              },
            ),
            SizedBox(height: 24.h),
            Text(
              'Maintenance requests',
              style: AppTextStyles.sectionTitle,
            ),
            SizedBox(height: 8.h),
            maintenanceRequests.when(
              loading: () => Center(
                child: Padding(
                  padding: EdgeInsets.all(12.r),
                  child: const CircularProgressIndicator(),
                ),
              ),
              error: (_, __) => const AppErrorState(
                message:
                    'Could not load maintenance requests. Pull down to retry.',
              ),
              data: (items) => items.isEmpty
                  ? _empty('No maintenance requests yet.')
                  : Column(
                      children: items.map((request) {
                        final device = request['devices'];
                        final deviceLabel = device is Map
                            ? '${device['asset_id']} · ${device['device_name']}'
                            : 'Assigned device';
                        return _requestCard(
                          title:
                              '${request['maintenance_type']} · $deviceLabel',
                          subtitle: '${request['status']}'
                              '${request['scheduled_date'] == null ? '' : '\nScheduled: ${request['scheduled_date']}'}'
                              '\n${request['description']}',
                          status: request['status']?.toString() ?? 'pending',
                          reviewNotes: request['review_notes']?.toString(),
                          onCancel: request['status'] == 'pending'
                              ? () => _cancelMaintenance(
                                    request['id'] as String,
                                  )
                              : null,
                        );
                      }).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(String message) => Padding(
        padding: EdgeInsets.symmetric(vertical: 8.h),
        child: Text(
          message,
          style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
        ),
      );

  Widget _requestCard({
    required String title,
    required String subtitle,
    required String status,
    String? reviewNotes,
    VoidCallback? onCancel,
  }) {
    return Card(
      margin: EdgeInsets.only(bottom: 12.h),
      child: ListTile(
        title: Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.title,
        ),
        subtitle: Text(
          '$subtitle${reviewNotes == null || reviewNotes.isEmpty ? '' : '\nReview: $reviewNotes'}',
        ),
        isThreeLine: true,
        trailing: onCancel == null
            ? Chip(label: Text(status))
            : PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'cancel') onCancel();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'cancel', child: Text('Cancel request')),
                ],
              ),
      ),
    );
  }

  Future<void> _showForm(String type, {String? initialDeviceId}) async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _RequestFormDialog(
        type: type,
        initialDeviceId: initialDeviceId,
      ),
    );
    if (created == true) {
      ref.invalidate(deviceRequestsProvider);
      ref.invalidate(maintenanceRequestsProvider);
    }
  }

  Future<void> _cancelDevice(String id) async {
    try {
      await ref.read(supportServiceProvider).cancelDeviceRequest(id);
      ref.invalidate(deviceRequestsProvider);
    } catch (error) {
      _showError('Could not cancel the request. Please try again.',
          error: error);
    }
  }

  Future<void> _cancelMaintenance(String id) async {
    try {
      await ref.read(supportServiceProvider).cancelMaintenanceRequest(id);
      ref.invalidate(maintenanceRequestsProvider);
    } catch (error) {
      _showError('Could not cancel the request. Please try again.',
          error: error);
    }
  }

  void _showError(String message, {Object? error}) {
    AppNotifications.showError(context, message: message, error: error);
  }
}

class _RequestFormDialog extends ConsumerStatefulWidget {
  const _RequestFormDialog({
    required this.type,
    this.initialDeviceId,
  });

  final String type;
  final String? initialDeviceId;

  @override
  ConsumerState<_RequestFormDialog> createState() => _RequestFormDialogState();
}

class _RequestFormDialogState extends ConsumerState<_RequestFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _typeController = TextEditingController();
  final _reasonController = TextEditingController();
  final _descriptionController = TextEditingController();
  String _category = 'Laptop';
  String _maintenanceType = 'Repair';
  String? _deviceId;
  bool _saving = false;

  bool get _isDeviceRequest => widget.type == 'device';

  @override
  void initState() {
    super.initState();
    _deviceId = widget.initialDeviceId;
  }

  @override
  void dispose() {
    _typeController.dispose();
    _reasonController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final devices = ref.watch(assignedDevicesProvider);
    return AlertDialog(
      title:
          Text(_isDeviceRequest ? 'Request a device' : 'Request maintenance'),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 440.w),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: _isDeviceRequest
                  ? [
                      DropdownButtonFormField<String>(
                        initialValue: _category,
                        decoration:
                            const InputDecoration(labelText: 'Device category'),
                        items: const [
                          'Laptop',
                          'Desktop Computer',
                          'Monitor',
                          'Phone',
                          'Other',
                        ]
                            .map((item) => DropdownMenuItem(
                                value: item, child: Text(item)))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _category = value);
                          }
                        },
                      ),
                      TextFormField(
                        controller: _typeController,
                        decoration:
                            const InputDecoration(labelText: 'Device type'),
                        validator: _required,
                      ),
                      TextFormField(
                        controller: _reasonController,
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(labelText: 'Reason'),
                        validator: _required,
                      ),
                    ]
                  : [
                      devices.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (_, __) => const AppErrorState(
                          message:
                              'Could not load your assigned devices. Please try again.',
                        ),
                        data: (items) => items.isEmpty
                            ? Text(
                                'No device is assigned to your account yet. '
                                'Ask an Admin to assign a device before requesting maintenance.',
                                style:
                                    AppTextStyles.body.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                              )
                            : DropdownButtonFormField<String>(
                                initialValue: items
                                        .any((device) => device.id == _deviceId)
                                    ? _deviceId
                                    : null,
                                decoration: const InputDecoration(
                                    labelText: 'My device'),
                                items: items
                                    .map((device) => DropdownMenuItem(
                                          value: device.id,
                                          child: Text(
                                            '${device.assetId} · ${device.deviceName}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ))
                                    .toList(),
                                onChanged: (value) =>
                                    setState(() => _deviceId = value),
                                validator: (value) => value == null
                                    ? 'Select an assigned device'
                                    : null,
                              ),
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: _maintenanceType,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const ['Repair', 'Inspection', 'Other']
                            .map((item) => DropdownMenuItem(
                                value: item, child: Text(item)))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _maintenanceType = value);
                          }
                        },
                      ),
                      TextFormField(
                        controller: _descriptionController,
                        minLines: 3,
                        maxLines: 5,
                        decoration: const InputDecoration(
                            labelText: 'Describe the issue'),
                        validator: _required,
                      ),
                    ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saving ||
                  (!_isDeviceRequest &&
                      devices.asData?.value.isNotEmpty != true)
              ? null
              : _submit,
          child: _saving
              ? SizedBox(
                  width: 18.w,
                  height: 18.h,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Submit'),
        ),
      ],
    );
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final service = ref.read(supportServiceProvider);
      if (_isDeviceRequest) {
        await service.createDeviceRequest(
          category: _category,
          deviceType: _typeController.text.trim(),
          reason: _reasonController.text.trim(),
        );
      } else {
        await service.createMaintenanceRequest(
          deviceId: _deviceId!,
          type: _maintenanceType,
          description: _descriptionController.text.trim(),
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        AppNotifications.showError(
          context,
          message: 'Could not submit your request. Please try again.',
          error: error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
