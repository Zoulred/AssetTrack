import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:it_assettrack/features/devices/screens/DeviceListScreen.dart';
import '../../../core/services/SupabaseService.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../../shared/models/Device.dart';
import '../../../shared/widgets/DeviceImage.dart';
import '../../dashboard/screens/DashboardScreen.dart';

class AddDeviceScreen extends ConsumerStatefulWidget {
  final String? deviceId;
  const AddDeviceScreen({super.key, this.deviceId});

  @override
  ConsumerState<AddDeviceScreen> createState() => _AddDeviceScreenState();
}

class _AddDeviceScreenState extends ConsumerState<AddDeviceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _assetId = TextEditingController();
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _serial = TextEditingController();
  final _processor = TextEditingController();
  final _ram = TextEditingController();
  final _storage = TextEditingController();
  final _os = TextEditingController();
  final _employee = TextEditingController();
  final _department = TextEditingController();
  final _location = TextEditingController();

  String? _category;
  String _condition = 'Good';
  String _status = 'Active';
  DateTime? _purchaseDate;
  DateTime? _warrantyDate;
  File? _imageFile;
  String? _existingImageUrl;
  bool _loading = false;
  bool _initialized = false;
  bool _accessDenied = false;

  final _categories = [
    'Desktop Computer',
    'Laptop',
    'Monitor',
    'Printer',
    'Router',
    'Switch',
    'Keyboard',
    'Mouse',
    'Other IT Equipment'
  ];
  final _conditions = ['Excellent', 'Good', 'Fair', 'Needs Repair'];
  final _statuses = ['Active', 'Under Maintenance', 'Inactive', 'Disposed'];

  @override
  void initState() {
    super.initState();
    if (widget.deviceId == null) {
      _loadAutoAssetId();
    } else {
      _loadExisting();
    }
  }

  Future<void> _loadAutoAssetId() async {
    final id = await ref.read(deviceServiceProvider).generateAssetId();
    if (mounted) _assetId.text = id;
  }

  Future<void> _loadExisting() async {
    final d = await ref.read(deviceServiceProvider).getById(widget.deviceId!);
    if (!mounted) return;
    if (d == null || SupabaseService.currentRole != 'admin') {
      setState(() => _accessDenied = true);
      return;
    }
    setState(() {
      _name.text = d.deviceName;
      _assetId.text = d.assetId;
      _brand.text = d.brand ?? '';
      _model.text = d.model ?? '';
      _serial.text = d.serialNumber ?? '';
      _processor.text = d.processor ?? '';
      _ram.text = d.ram ?? '';
      _storage.text = d.storage ?? '';
      _os.text = d.operatingSystem ?? '';
      _employee.text = d.assignedEmployee ?? '';
      _department.text = d.department ?? '';
      _location.text = d.location ?? '';
      _category = d.category;
      _condition = d.condition ?? 'Good';
      _status = d.status ?? 'Active';
      _purchaseDate = d.purchaseDate;
      _warrantyDate = d.warrantyExpiration;
      _existingImageUrl = d.imageUrl;
      _initialized = true;
    });
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
        source: ImageSource.gallery, imageQuality: 75, maxWidth: 1200);
    if (picked != null) setState(() => _imageFile = File(picked.path));
  }

  Future<void> _pickDate(bool purchase) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: purchase ? (_purchaseDate ?? now) : (_warrantyDate ?? now),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        if (purchase)
          _purchaseDate = picked;
        else
          _warrantyDate = picked;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_category == null) {
      AppNotifications.showError(
        context,
        message: 'Please select a device category.',
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final svc = ref.read(deviceServiceProvider);
      final exists = await svc.assetIdExists(_assetId.text.trim(),
          excludeId: widget.deviceId);
      if (exists) {
        throw Exception('Asset ID already exists. Please use a unique one.');
      }

      Device saved;
      if (widget.deviceId == null) {
        final device = Device(
          id: '',
          assetId: _assetId.text.trim(),
          deviceName: _name.text.trim(),
          category: _category,
          brand: _brand.text.trim(),
          model: _model.text.trim(),
          serialNumber: _serial.text.trim(),
          processor: _processor.text.trim(),
          ram: _ram.text.trim(),
          storage: _storage.text.trim(),
          operatingSystem: _os.text.trim(),
          assignedEmployee: _employee.text.trim(),
          department: _department.text.trim(),
          location: _location.text.trim(),
          purchaseDate: _purchaseDate,
          warrantyExpiration: _warrantyDate,
          condition: _condition,
          status: _status,
        );
        saved = await svc.create(device);
        if (_imageFile != null) {
          final url = await svc.uploadImage(saved.id, _imageFile!.path);
          await svc.update(saved.id, {'image_url': url});
        }
      } else {
        final fields = {
          'asset_id': _assetId.text.trim(),
          'device_name': _name.text.trim(),
          'category': _category,
          'brand': _brand.text.trim(),
          'model': _model.text.trim(),
          'serial_number': _serial.text.trim(),
          'processor': _processor.text.trim(),
          'ram': _ram.text.trim(),
          'storage': _storage.text.trim(),
          'operating_system': _os.text.trim(),
          'assigned_employee': _employee.text.trim(),
          'department': _department.text.trim(),
          'location': _location.text.trim(),
          'purchase_date': _purchaseDate?.toIso8601String().substring(0, 10),
          'warranty_expiration':
              _warrantyDate?.toIso8601String().substring(0, 10),
          'condition': _condition,
          'status': _status,
        };
        if (_imageFile != null) {
          final url = await svc.uploadImage(widget.deviceId!, _imageFile!.path);
          fields['image_url'] = url;
        }
        await svc.update(widget.deviceId!, fields);
      }

      ref.invalidate(deviceListProvider);
      ref.invalidate(statsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(widget.deviceId == null
                  ? 'Device saved successfully'
                  : 'Device updated')),
        );
        context.go('/devices');
      }
    } catch (e) {
      final message = e.toString().contains('Asset ID already exists')
          ? 'An asset with this ID already exists. Please use a unique ID.'
          : 'Could not save the device. Please try again.';
      AppNotifications.showError(context, message: message, error: e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.deviceId != null;
    if (isEdit && _accessDenied) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Device')),
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24.r),
            child: Text('Only an Admin can edit company devices.'),
          ),
        ),
      );
    }
    if (isEdit && !_initialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Device' : 'Add New Device'),
      ),
      body: Form(
        key: _formKey,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 720.w),
            child: ListView(
              padding: EdgeInsets.all(16.w),
              children: [
                _section('Device Information'),
                _imagePicker(),
                _field(_name, 'Device Name', required: true),
                _field(_assetId, 'Asset ID', required: true),
                _dropdown('Category', _category, _categories,
                    (v) => setState(() => _category = v),
                    required: true),
                _field(_brand, 'Brand'),
                _field(_model, 'Model'),
                _field(_serial, 'Serial Number'),
                _section('Hardware Specifications'),
                _field(_processor, 'Processor'),
                _field(_ram, 'RAM'),
                _field(_storage, 'Storage'),
                _field(_os, 'Operating System'),
                _section('Assignment Information'),
                _field(_employee, 'Assigned Employee'),
                _field(_department, 'Department'),
                _field(_location, 'Office Location'),
                _dateField(
                    'Purchase Date', _purchaseDate, () => _pickDate(true)),
                _dateField('Warranty Expiration', _warrantyDate,
                    () => _pickDate(false)),
                _section('Device Condition & Status'),
                _dropdown('Condition', _condition, _conditions,
                    (v) => setState(() => _condition = v!)),
                _dropdown('Status', _status, _statuses,
                    (v) => setState(() => _status = v!)),
                SizedBox(height: 24.h),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final narrow = constraints.maxWidth < 360.w;
                    final cancel = OutlinedButton(
                      onPressed: _loading ? null : () => context.pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size(double.infinity, 52.h),
                        side: BorderSide(color: AppColors.textSecondary),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r)),
                      ),
                      child: Text('Cancel',
                          style: TextStyle(color: AppColors.textSecondary)),
                    );
                    final save = ElevatedButton(
                      onPressed: _loading ? null : _save,
                      child: _loading
                          ? SizedBox(
                              height: 22.h,
                              width: 22.w,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.r, color: Colors.white))
                          : Text(isEdit ? 'Update Device' : 'Save Device'),
                    );
                    if (narrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          cancel,
                          SizedBox(height: 8.h),
                          save,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: cancel),
                        SizedBox(width: 12.w),
                        Expanded(flex: 2, child: save),
                      ],
                    );
                  },
                ),
                SizedBox(height: 24.h),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: EdgeInsets.only(top: 20.h, bottom: 12.h),
        child: Text(title,
            style: AppTextStyles.title.copyWith(color: AppColors.accentCyan)),
      );

  Widget _field(TextEditingController c, String label,
      {bool required = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: TextFormField(
        controller: c,
        decoration: InputDecoration(labelText: label),
        validator: (v) =>
            required && (v == null || v.trim().isEmpty) ? 'Required' : null,
      ),
    );
  }

  Widget _dropdown(String label, String? value, List<String> options,
      ValueChanged<String?> onChanged,
      {bool required = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        dropdownColor: AppColors.cardBg,
        items: options
            .map((e) => DropdownMenuItem(value: e, child: Text(e)))
            .toList(),
        onChanged: onChanged,
        validator: (v) => required && v == null ? 'Required' : null,
      ),
    );
  }

  Widget _dateField(String label, DateTime? date, VoidCallback onTap) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: InkWell(
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: Icon(Icons.calendar_today_rounded, size: 18.r),
          ),
          child: Text(
              date != null
                  ? DateFormat('MMM dd, yyyy').format(date)
                  : 'Select date',
              style: TextStyle(
                  color: date != null
                      ? AppColors.textPrimary
                      : AppColors.textSecondary)),
        ),
      ),
    );
  }

  Widget _imagePicker() {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: GestureDetector(
        onTap: _pickImage,
        child: Container(
          height: 160.h,
          decoration: BoxDecoration(
            color: AppColors.secondaryBg,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: const Color(0xFF1F3A5F)),
          ),
          clipBehavior: Clip.antiAlias,
          child: _imageFile != null
              ? Image.file(_imageFile!,
                  fit: BoxFit.cover, width: double.infinity)
              : _existingImageUrl != null
                  ? DeviceImage(imagePath: _existingImageUrl!)
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined,
                            size: 40.r, color: AppColors.accentCyan),
                        SizedBox(height: 8.h),
                        Text('Tap to select image',
                            style: TextStyle(color: AppColors.textSecondary)),
                      ],
                    ),
        ),
      ),
    );
  }
}
