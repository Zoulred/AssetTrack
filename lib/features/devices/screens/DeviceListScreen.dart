import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../../core/services/SupabaseService.dart';
import '../../../shared/models/Device.dart';
import '../../../shared/widgets/DeviceImage.dart';
import '../../dashboard/screens/DashboardScreen.dart';

final deviceListProvider = FutureProvider<List<Device>>((ref) async {
  return ref.watch(deviceServiceProvider).getAll();
});

class DeviceListScreen extends ConsumerStatefulWidget {
  const DeviceListScreen({super.key});
  @override
  ConsumerState<DeviceListScreen> createState() => _DeviceListScreenState();
}

class _DeviceListScreenState extends ConsumerState<DeviceListScreen> {
  String _search = '';
  String _category = 'All';
  String _status = 'All';
  String _sort = 'Newest';

  final _categories = [
    'All',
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
  final _statuses = [
    'All',
    'Active',
    'Under Maintenance',
    'Inactive',
    'Disposed'
  ];

  List<Device> _apply(List<Device> list) {
    var r = list.where((d) {
      final q = _search.toLowerCase();
      final match = q.isEmpty ||
          d.deviceName.toLowerCase().contains(q) ||
          d.assetId.toLowerCase().contains(q) ||
          (d.brand?.toLowerCase().contains(q) ?? false) ||
          (d.serialNumber?.toLowerCase().contains(q) ?? false);
      return match;
    }).toList();

    if (_category != 'All')
      r = r.where((d) => d.category == _category).toList();
    if (_status != 'All') r = r.where((d) => d.status == _status).toList();

    switch (_sort) {
      case 'Oldest':
        r.sort((a, b) => (a.createdAt ?? DateTime.now())
            .compareTo(b.createdAt ?? DateTime.now()));
        break;
      case 'Name':
        r.sort((a, b) => a.deviceName.compareTo(b.deviceName));
        break;
      default:
        r.sort((a, b) => (b.createdAt ?? DateTime.now())
            .compareTo(a.createdAt ?? DateTime.now()));
    }
    return r;
  }

  @override
  Widget build(BuildContext context) {
    final devicesAsync = ref.watch(deviceListProvider);
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(
        title: const Text('Device Inventory'),
        actions: [
          if (SupabaseService.currentRole == 'admin')
            IconButton(
              tooltip: 'Recently deleted',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => context.push('/devices/recently-deleted'),
            ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner_rounded),
            onPressed: () => context.push('/scan'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 8.h),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search devices...',
                prefixIcon: const Icon(Icons.search_rounded),
                fillColor: AppColors.cardBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.r),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 44.h,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              children: [
                _chip('Status: $_status', () => _showStatusPicker()),
                SizedBox(width: 8.w),
                _chip('Category: $_category', () => _showCategoryPicker()),
                SizedBox(width: 8.w),
                _chip('Sort: $_sort', () => _showSortPicker()),
              ],
            ),
          ),
          SizedBox(height: 8.h),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(deviceListProvider),
              child: devicesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => const Center(
                  child: AppErrorState(
                    message: 'Could not load devices. Pull down to refresh.',
                  ),
                ),
                data: (devices) {
                  final filtered = _apply(devices);
                  if (devices.isEmpty) return _emptyState();
                  if (filtered.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.search_off_rounded,
                              size: 64.r, color: AppColors.textSecondary),
                          SizedBox(height: 16.h),
                          Text('No devices match your filters',
                              style: TextStyle(color: AppColors.textSecondary)),
                        ],
                      ),
                    );
                  }
                  return Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 900.w),
                      child: ListView.builder(
                        padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 100.h),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) => _deviceCard(filtered[i]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, VoidCallback onTap) {
    return ActionChip(
      onPressed: onTap,
      backgroundColor: AppColors.cardBg,
      label: Text(label,
          style: AppTextStyles.caption.copyWith(color: AppColors.accentCyan)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20.r),
        side: const BorderSide(color: AppColors.primaryBlue),
      ),
    );
  }

  Widget _deviceCard(Device d) {
    return Card(
      margin: EdgeInsets.only(bottom: 12.h),
      child: InkWell(
        onTap: () => context.push('/device/${d.id}'),
        borderRadius: BorderRadius.circular(16.r),
        child: Padding(
          padding: EdgeInsets.all(12.r),
          child: Row(
            children: [
              Container(
                width: 70.w,
                height: 70.h,
                decoration: BoxDecoration(
                  color: AppColors.secondaryBg,
                  borderRadius: BorderRadius.circular(12.r),
                ),
                clipBehavior: Clip.antiAlias,
                child: d.imageUrl != null
                    ? DeviceImage(imagePath: d.imageUrl!, fallbackSize: 32)
                    : const Icon(Icons.devices_rounded,
                        size: 32.r, color: AppColors.accentCyan),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.deviceName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.title),
                    SizedBox(height: 4.h),
                    Text('${d.brand ?? ''} ${d.model ?? ''}'.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12.sp)),
                    SizedBox(height: 4.h),
                    Text(d.assetId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppColors.accentCyan, fontSize: 11)),
                    SizedBox(height: 6.h),
                    Wrap(
                      spacing: 6.w,
                      runSpacing: 4.h,
                      children: [
                        _badge(d.status ?? 'Unknown', _statusColor(d.status)),
                        _badge(d.category ?? '-', AppColors.textSecondary),
                      ],
                    ),
                  ],
                ),
              ),
              if (SupabaseService.currentRole == 'admin')
                PopupMenuButton<String>(
                  color: AppColors.cardBg,
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: (v) {
                    if (v == 'edit') context.push('/edit-device/${d.id}');
                    if (v == 'delete') _confirmDelete(d);
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete',
                            style: TextStyle(color: AppColors.danger))),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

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

  Widget _badge(String text, Color? color) {
    final c = color ?? AppColors.textSecondary;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: c.withOpacity(0.2),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Text(text,
          style: TextStyle(
              color: c, fontSize: 10.sp, fontWeight: FontWeight.w600)),
    );
  }

  Future<void> _confirmDelete(Device d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.cardBg,
        title: const Text('Delete Device'),
        content: Text(
            'Move "${d.deviceName}" to Recently Deleted? It will be permanently deleted after 3 days.'),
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
        await ref.read(deviceServiceProvider).delete(d.id);
        ref.invalidate(deviceListProvider);
        ref.invalidate(statsProvider);
        ref.invalidate(recentDevicesProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Device moved to Recently Deleted')),
          );
        }
      } catch (e) {
        AppNotifications.showError(
          context,
          message:
              'Could not move the device to Recently Deleted. Please try again.',
          error: e,
        );
      }
    }
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: EdgeInsets.all(28.r),
            decoration:
                BoxDecoration(color: AppColors.cardBg, shape: BoxShape.circle),
            child: const Icon(Icons.inventory_2_outlined,
                size: 56.r, color: AppColors.accentCyan),
          ),
          SizedBox(height: 20.h),
          Text('No devices yet', style: AppTextStyles.sectionTitle),
          SizedBox(height: 8.h),
          Text('Tap + to add your first device',
              style: TextStyle(color: AppColors.textSecondary)),
          SizedBox(height: 24.h),
          ElevatedButton.icon(
            onPressed: () => context.go('/add-device'),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Device'),
          ),
        ],
      ),
    );
  }

  void _showStatusPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg,
      builder: (_) => ListView(
        shrinkWrap: true,
        children: _statuses
            .map((s) => ListTile(
                  title: Text(s),
                  trailing: _status == s
                      ? const Icon(Icons.check, color: AppColors.accentCyan)
                      : null,
                  onTap: () {
                    setState(() => _status = s);
                    Navigator.pop(context);
                  },
                ))
            .toList(),
      ),
    );
  }

  void _showCategoryPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg,
      builder: (_) => ListView(
        shrinkWrap: true,
        children: _categories
            .map((s) => ListTile(
                  title: Text(s),
                  trailing: _category == s
                      ? const Icon(Icons.check, color: AppColors.accentCyan)
                      : null,
                  onTap: () {
                    setState(() => _category = s);
                    Navigator.pop(context);
                  },
                ))
            .toList(),
      ),
    );
  }

  void _showSortPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg,
      builder: (_) => ListView(
        shrinkWrap: true,
        children: ['Newest', 'Oldest', 'Name']
            .map((s) => ListTile(
                  title: Text(s),
                  trailing: _sort == s
                      ? const Icon(Icons.check, color: AppColors.accentCyan)
                      : null,
                  onTap: () {
                    setState(() => _sort = s);
                    Navigator.pop(context);
                  },
                ))
            .toList(),
      ),
    );
  }
}
