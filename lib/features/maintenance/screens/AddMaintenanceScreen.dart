import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../../shared/models/Device.dart';
import '../../dashboard/screens/DashboardScreen.dart';
import 'MaintenanceListScreen.dart' show maintenanceListProvider;

final deviceDropdownProvider = FutureProvider<List<Device>>((ref) async {
  return ref.watch(deviceServiceProvider).getAll();
});

class AddMaintenanceScreen extends ConsumerStatefulWidget {
  final String? preselectDeviceId;
  const AddMaintenanceScreen({super.key, this.preselectDeviceId});

  @override
  ConsumerState<AddMaintenanceScreen> createState() =>
      _AddMaintenanceScreenState();
}

class _AddMaintenanceScreenState extends ConsumerState<AddMaintenanceScreen> {
  final _formKey = GlobalKey<FormState>();
  String? _deviceId;
  DateTime _date = DateTime.now();
  String _type = 'Routine Checkup';
  String _status = 'Pending';
  final _issue = TextEditingController();
  final _diagnosis = TextEditingController();
  final _action = TextEditingController();
  final _parts = TextEditingController();
  final _technician = TextEditingController();
  final _cost = TextEditingController();
  final _remarks = TextEditingController();
  bool _loading = false;

  final _types = [
    'Routine Checkup',
    'Cleaning',
    'Hardware Repair',
    'Software Troubleshooting',
    'Upgrade',
    'Replacement',
    'Other'
  ];
  final _statuses = ['Pending', 'In Progress', 'Completed'];

  @override
  void initState() {
    super.initState();
    _deviceId = widget.preselectDeviceId;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_deviceId == null) {
      AppNotifications.showError(
        context,
        message: 'Please select a device.',
      );
      return;
    }
    setState(() => _loading = true);
    try {
      await ref.read(maintenanceServiceProvider).create({
        'device_id': _deviceId,
        'maintenance_date': _date.toIso8601String().substring(0, 10),
        'maintenance_type': _type,
        'issue_description': _issue.text.trim(),
        'diagnosis': _diagnosis.text.trim(),
        'action_taken': _action.text.trim(),
        'replacement_parts': _parts.text.trim(),
        'technician_name': _technician.text.trim(),
        'maintenance_cost': double.tryParse(_cost.text.trim()) ?? 0,
        'status': _status,
        'remarks': _remarks.text.trim(),
      });

      // Update device status if appropriate
      if (_status == 'In Progress' || _status == 'Pending') {
        await ref
            .read(deviceServiceProvider)
            .update(_deviceId!, {'status': 'Under Maintenance'});
      } else if (_status == 'Completed') {
        // set back to active only if it was under maintenance
        final d = await ref.read(deviceServiceProvider).getById(_deviceId!);
        if (d?.status == 'Under Maintenance') {
          await ref
              .read(deviceServiceProvider)
              .update(_deviceId!, {'status': 'Active'});
        }
      }

      ref.invalidate(maintenanceListProvider);
      ref.invalidate(statsProvider);
      ref.invalidate(recentMaintenanceProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Maintenance record saved')),
        );
        context.go('/maintenance');
      }
    } catch (e) {
      AppNotifications.showError(
        context,
        message: 'Could not save the maintenance record. Please try again.',
        error: e,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final devicesAsync = ref.watch(deviceDropdownProvider);
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(title: const Text('Add Repair Record')),
      body: Form(
        key: _formKey,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720.w),
            child: ListView(
              padding: EdgeInsets.all(16.w),
              children: [
                devicesAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => const AppErrorState(
                    message: 'Could not load available devices.',
                  ),
                  data: (devices) => devices.isEmpty
                      ? const Text('No devices available. Add a device first.',
                          style: TextStyle(color: AppColors.danger))
                      : Padding(
                          padding: EdgeInsets.only(bottom: 12.h),
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: _deviceId,
                            decoration: const InputDecoration(
                                labelText: 'Select Device'),
                            dropdownColor: AppColors.cardBg,
                            items: devices
                                .map((d) => DropdownMenuItem(
                                    value: d.id,
                                    child: Text(
                                        '${d.deviceName} (${d.assetId})',
                                        overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (v) => setState(() => _deviceId = v),
                            validator: (v) => v == null ? 'Required' : null,
                          ),
                        ),
                ),
                InkWell(
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Maintenance Date',
                      suffixIcon:
                          Icon(Icons.calendar_today_rounded, size: 18.r),
                    ),
                    child: Text(DateFormat('MMM dd, yyyy').format(_date)),
                  ),
                ),
                SizedBox(height: 12.h),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  isExpanded: true,
                  value: _type,
                  decoration:
                      const InputDecoration(labelText: 'Maintenance Type'),
                  dropdownColor: AppColors.cardBg,
                  items: _types
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setState(() => _type = v!),
                ),
                SizedBox(height: 12.h),
                _field(_issue, 'Issue Description',
                    required: true, maxLines: 3),
                _field(_diagnosis, 'Diagnosis', maxLines: 2),
                _field(_action, 'Action Taken', maxLines: 2),
                _field(_parts, 'Replacement Parts'),
                _field(_technician, 'Technician Name'),
                _field(_cost, 'Maintenance Cost',
                    keyboard: TextInputType.number),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: _status,
                  decoration:
                      const InputDecoration(labelText: 'Maintenance Status'),
                  dropdownColor: AppColors.cardBg,
                  items: _statuses
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setState(() => _status = v!),
                ),
                SizedBox(height: 12.h),
                _field(_remarks, 'Remarks', maxLines: 2),
                SizedBox(height: 24.h),
                ElevatedButton(
                  onPressed: _loading ? null : _save,
                  child: _loading
                      ? const SizedBox(
                          height: 22.h,
                          width: 22.w,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.r, color: Colors.white))
                      : const Text('Save Record'),
                ),
                SizedBox(height: 40.h),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String label,
      {bool required = false,
      int maxLines = 1,
      TextInputType keyboard = TextInputType.text}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: TextFormField(
        controller: c,
        maxLines: maxLines,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label),
        validator: (v) =>
            required && (v == null || v.trim().isEmpty) ? 'Required' : null,
      ),
    );
  }
}
