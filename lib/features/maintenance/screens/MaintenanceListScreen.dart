import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../dashboard/screens/DashboardScreen.dart';

final maintenanceListProvider = FutureProvider((ref) async {
  return ref.watch(maintenanceServiceProvider).getAll();
});

class MaintenanceListScreen extends ConsumerStatefulWidget {
  const MaintenanceListScreen({super.key});
  @override
  ConsumerState<MaintenanceListScreen> createState() =>
      _MaintenanceListScreenState();
}

class _MaintenanceListScreenState extends ConsumerState<MaintenanceListScreen> {
  String _search = '';
  String _status = 'All';
  String _type = 'All';

  final _statuses = ['All', 'Pending', 'In Progress', 'Completed'];
  final _types = [
    'All',
    'Routine Checkup',
    'Cleaning',
    'Hardware Repair',
    'Software Troubleshooting',
    'Upgrade',
    'Replacement',
    'Other'
  ];

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(maintenanceListProvider);
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(
        title: const Text('Maintenance Records'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search records...',
                prefixIcon: const Icon(Icons.search_rounded),
                fillColor: AppColors.cardBg,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none),
              ),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _chip('Status: $_status',
                    () => _pick(_statuses, (v) => setState(() => _status = v))),
                const SizedBox(width: 8),
                _chip('Type: $_type',
                    () => _pick(_types, (v) => setState(() => _type = v))),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(maintenanceListProvider),
              child: async.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => const Center(
                  child: AppErrorState(
                    message:
                        'Could not load maintenance records. Pull down to refresh.',
                  ),
                ),
                data: (records) {
                  final filtered = records.where((r) {
                    final q = _search.toLowerCase();
                    final name =
                        (r['device_name'] ?? '').toString().toLowerCase();
                    final match = q.isEmpty ||
                        name.contains(q) ||
                        (r['issue_description'] ?? '')
                            .toString()
                            .toLowerCase()
                            .contains(q);
                    if (!match) return false;
                    if (_status != 'All' && r['status'] != _status)
                      return false;
                    if (_type != 'All' && r['maintenance_type'] != _type)
                      return false;
                    return true;
                  }).toList();

                  if (records.isEmpty) return _empty();
                  if (filtered.isEmpty) {
                    return Center(
                        child: Text('No matches',
                            style: TextStyle(color: AppColors.textSecondary)));
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) => _card(filtered[i]),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String t, VoidCallback onTap) => ActionChip(
        onPressed: onTap,
        backgroundColor: AppColors.cardBg,
        label: Text(t,
            style: const TextStyle(color: AppColors.accentCyan, fontSize: 12)),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.primaryBlue)),
      );

  Widget _card(Map<String, dynamic> r) {
    final status = r['status'] ?? 'Pending';
    final c = status == 'Completed'
        ? AppColors.success
        : status == 'In Progress'
            ? AppColors.warning
            : AppColors.accentCyan;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(r['device_name'] ?? 'Device',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                      color: c.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8)),
                  child: Text(status,
                      style: TextStyle(
                          color: c, fontSize: 11, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(r['asset_id'] ?? '-',
                style:
                    const TextStyle(color: AppColors.accentCyan, fontSize: 11)),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.build_rounded,
                    size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(r['maintenance_type'] ?? '-',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(width: 16),
                Icon(Icons.calendar_today_rounded,
                    size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(r['maintenance_date'] ?? '-',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
            if ((r['issue_description'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(r['issue_description'],
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
            if ((r['technician_name'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.person_rounded,
                      size: 14, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Text(r['technician_name'],
                      style: TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _empty() => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                    color: AppColors.cardBg, shape: BoxShape.circle),
                child: const Icon(Icons.build_outlined,
                    size: 48, color: AppColors.accentCyan)),
            const SizedBox(height: 16),
            const Text('No maintenance records',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () => context.push('/maintenance/add'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Record'),
            ),
          ],
        ),
      );

  void _pick(List<String> options, ValueChanged<String> cb) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg,
      builder: (_) => ListView(
        shrinkWrap: true,
        children: options
            .map((s) => ListTile(
                  title: Text(s),
                  onTap: () {
                    cb(s);
                    Navigator.pop(context);
                  },
                ))
            .toList(),
      ),
    );
  }
}
