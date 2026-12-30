import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search devices...',
                prefixIcon: const Icon(Icons.search_rounded),
                fillColor: AppColors.cardBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _chip('Status: $_status', () => _showStatusPicker()),
                const SizedBox(width: 8),
                _chip('Category: $_category', () => _showCategoryPicker()),
                const SizedBox(width: 8),
                _chip('Sort: $_sort', () => _showSortPicker()),
              ],
            ),
          ),
          const SizedBox(height: 8),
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
                              size: 64, color: AppColors.textSecondary),
                          SizedBox(height: 16),
                          Text('No devices match your filters',
                              style: TextStyle(color: AppColors.textSecondary)),
                        ],
                      ),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) => _deviceCard(filtered[i]),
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
          style: const TextStyle(color: AppColors.accentCyan, fontSize: 12)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.primaryBlue),
      ),
    );
  }

  Widget _deviceCard(Device d) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => context.push('/device/${d.id}'),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: AppColors.secondaryBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.antiAlias,
                child: d.imageUrl != null
                    ? DeviceImage(imagePath: d.imageUrl!, fallbackSize: 32)
                    : const Icon(Icons.devices_rounded,
                        size: 32, color: AppColors.accentCyan),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.deviceName,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 4),
                    Text('${d.brand ?? ''} ${d.model ?? ''}'.trim(),
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12)),
                    const SizedBox(height: 4),
                    Text(d.assetId,
                        style: const TextStyle(
                            color: AppColors.accentCyan, fontSize: 11)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _badge(d.status ?? 'Unknown', _statusColor(d.status)),
                        const SizedBox(width: 6),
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withOpacity(0.2),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text,
          style:
              TextStyle(color: c, fontSize: 10, fontWeight: FontWeight.w600)),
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
            padding: const EdgeInsets.all(28),
            decoration:
                BoxDecoration(color: AppColors.cardBg, shape: BoxShape.circle),
            child: const Icon(Icons.inventory_2_outlined,
                size: 56, color: AppColors.accentCyan),
          ),
          const SizedBox(height: 20),
          const Text('No devices yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Tap + to add your first device',
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 24),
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
