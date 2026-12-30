import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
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
            padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 8.h),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: 'Search records...',
                prefixIcon: const Icon(Icons.search_rounded),
                fillColor: AppColors.cardBg,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: BorderSide.none),
              ),
            ),
          ),
          SizedBox(
            height: 40.h,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              children: [
                _chip('Status: $_status',
                    () => _pick(_statuses, (v) => setState(() => _status = v))),
                SizedBox(width: 8.w),
                _chip('Type: $_type',
                    () => _pick(_types, (v) => setState(() => _type = v))),
              ],
            ),
          ),
          SizedBox(height: 8.h),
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
                  return Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 900.w),
                      child: ListView.builder(
                        padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 100.h),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) => _card(filtered[i]),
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

  Widget _chip(String t, VoidCallback onTap) => ActionChip(
        onPressed: onTap,
        backgroundColor: AppColors.cardBg,
        label: Text(t,
            style: AppTextStyles.caption.copyWith(color: AppColors.accentCyan)),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20.r),
            side: const BorderSide(color: AppColors.primaryBlue)),
      );

  void _showDetail(Map<String, dynamic> r) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardBg,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 32.h),
          children: [
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                margin: EdgeInsets.only(bottom: 16.h),
                decoration: BoxDecoration(
                  color: AppColors.textSecondary.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
            ),
            Text(r['device_name'] ?? 'Device', style: AppTextStyles.pageTitle),
            SizedBox(height: 4.h),
            Text(r['asset_id'] ?? '-',
                style: AppTextStyles.body.copyWith(color: AppColors.accentCyan)),
            SizedBox(height: 16.h),
            _detailRow('Type', r['maintenance_type']),
            _detailRow('Date', r['maintenance_date']),
            _detailRow('Status', r['status']),
            _detailRow('Technician', r['technician_name']),
            _detailRow('Cost', r['maintenance_cost']?.toString()),
            _detailRow('Issue', r['issue_description']),
            _detailRow('Diagnosis', r['diagnosis']),
            _detailRow('Action Taken', r['action_taken']),
            _detailRow('Replacement Parts', r['replacement_parts']),
            _detailRow('Remarks', r['remarks']),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String? value) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130.w,
            child: Text(label,
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary)),
          ),
          Expanded(
            child: Text(value,
                style:
                    AppTextStyles.caption.copyWith(fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final status = r['status'] ?? 'Pending';
    final c = status == 'Completed'
        ? AppColors.success
        : status == 'In Progress'
            ? AppColors.warning
            : AppColors.accentCyan;
    return Card(
      margin: EdgeInsets.only(bottom: 12.h),
      child: InkWell(
        borderRadius: BorderRadius.circular(16.r),
        onTap: () => _showDetail(r),
        child: Padding(
        padding: EdgeInsets.all(14.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(r['device_name'] ?? 'Device',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                  decoration: BoxDecoration(
                      color: c.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8.r)),
                  child: Text(status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                          color: c,
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            SizedBox(height: 4.h),
            Text(r['asset_id'] ?? '-',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.accentCyan)),
            SizedBox(height: 8.h),
            Wrap(
              spacing: 16.w,
              runSpacing: 6.h,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.build_rounded,
                        size: 14.r, color: AppColors.textSecondary),
                    SizedBox(width: 6.w),
                    Text(r['maintenance_type'] ?? '-',
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.textSecondary)),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.calendar_today_rounded,
                        size: 14.r, color: AppColors.textSecondary),
                    SizedBox(width: 6.w),
                    Text(r['maintenance_date'] ?? '-',
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ],
            ),
            if ((r['issue_description'] ?? '').toString().isNotEmpty) ...[
              SizedBox(height: 8.h),
              Text(r['issue_description'],
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textSecondary)),
            ],
            if ((r['technician_name'] ?? '').toString().isNotEmpty) ...[
              SizedBox(height: 6.h),
              Row(
                children: [
                  Icon(Icons.person_rounded,
                      size: 14.r, color: AppColors.textSecondary),
                  SizedBox(width: 6.w),
                  Expanded(
                    child: Text(r['technician_name'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.textSecondary)),
                  ),
                ],
              ),
            ],
          ],
        ),
        ),
      ),
    );
  }

  Widget _empty() => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
                padding: EdgeInsets.all(24.r),
                decoration: BoxDecoration(
                    color: AppColors.cardBg, shape: BoxShape.circle),
                child: Icon(Icons.build_outlined,
                    size: 48.r, color: AppColors.accentCyan)),
            SizedBox(height: 16.h),
            Text('No maintenance records', style: AppTextStyles.title),
            SizedBox(height: 8.h),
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
