import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../services/ReportService.dart';
import '../services/PdfService.dart';

final reportServiceProvider = Provider((_) => ReportService());

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  DateTime? _from;
  DateTime? _to;
  ReportData? _data;
  bool _loading = true;
  String _preset = 'This Month';

  @override
  void initState() {
    super.initState();
    _setPreset('This Month');
  }

  void _setPreset(String preset) {
    final now = DateTime.now();
    setState(() {
      _preset = preset;
      switch (preset) {
        case 'This Month':
          _from = DateTime(now.year, now.month, 1);
          _to = now;
          break;
        case 'Last Month':
          final last = DateTime(now.year, now.month - 1, 1);
          _from = last;
          _to = DateTime(now.year, now.month, 0);
          break;
        case 'This Year':
          _from = DateTime(now.year, 1, 1);
          _to = now;
          break;
        case 'Custom':
          return;
      }
    });
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data =
          await ref.read(reportServiceProvider).generate(from: _from, to: _to);
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        AppNotifications.showError(
          context,
          message: 'Could not load the report. Please try again.',
          error: e,
        );
      }
    }
  }

  Future<void> _pickCustom() async {
    final from = await showDatePicker(
        context: context,
        initialDate: _from ?? DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100));
    if (from == null) return;
    final to = await showDatePicker(
        context: context,
        initialDate: _to ?? DateTime.now(),
        firstDate: from,
        lastDate: DateTime(2100));
    if (to == null) return;
    setState(() {
      _from = from;
      _to = to;
      _preset = 'Custom';
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.print_rounded),
            onPressed: _data == null ? null : _exportPdf,
            tooltip: 'Print Report',
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_rounded),
            onPressed: _data == null ? null : _exportPdf,
            tooltip: 'Export PDF',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _data == null
              ? const Center(child: Text('No data'))
              : _body(),
    );
  }

  Widget _body() {
    final d = _data!;
    return ListView(
      padding: EdgeInsets.all(16.w),
      children: [
        Wrap(
          spacing: 8.w,
          runSpacing: 4.h,
          children: ['This Month', 'Last Month', 'This Year', 'Custom']
              .map((p) => ChoiceChip(
                    label: Text(p),
                    selected: _preset == p,
                    selectedColor: AppColors.primaryBlue,
                    backgroundColor: AppColors.cardBg,
                    onSelected: (_) {
                      if (p == 'Custom') {
                        _pickCustom();
                      } else {
                        _setPreset(p);
                      }
                    },
                  ))
              .toList(),
        ),
        SizedBox(height: 12.h),
        if (_from != null)
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.date_range_rounded,
                    size: 17, color: AppColors.accentCyan),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    '${DateFormat('MMM dd, yyyy').format(_from!)}'
                    '${_to != null ? ' - ${DateFormat('MMM dd, yyyy').format(_to!)}' : ''}',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        SizedBox(height: 20.h),

        // Summary cards
        _summaryGrid(d),

        SizedBox(height: 24.h),
        Text('Device Status Distribution', style: AppTextStyles.title),
        SizedBox(height: 12.h),
        _statusPie(d),

        SizedBox(height: 24.h),
        Text('Devices by Category', style: AppTextStyles.title),
        SizedBox(height: 12.h),
        _categoryBar(d),

        SizedBox(height: 24.h),
        Text('Maintenance Summary', style: AppTextStyles.title),
        SizedBox(height: 12.h),
        _maintSummary(d),

        SizedBox(height: 24.h),
        Text('Recent Maintenance', style: AppTextStyles.title),
        SizedBox(height: 12.h),
        _maintTable(d),
      ],
    );
  }

  Widget _summaryGrid(ReportData d) {
    final cards = [
      ['Total', d.total, AppColors.primaryBlue, Icons.inventory_2_rounded],
      ['Active', d.active, AppColors.success, Icons.check_circle_rounded],
      ['Maintenance', d.maintenance, AppColors.warning, Icons.build_rounded],
      ['Inactive', d.inactive, AppColors.textSecondary, Icons.pause_rounded],
      ['Disposed', d.disposed, AppColors.danger, Icons.delete_rounded],
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 340.w ? 1 : 2;
        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10.h,
          crossAxisSpacing: 10.w,
          mainAxisExtent: columns == 1 ? 108.h : 112.h,
          children: cards
              .map((c) => Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: AppColors.cardBg,
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Icon(c[3] as IconData,
                            color: c[2] as Color, size: 20.sp),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${c[1]}',
                                style: AppTextStyles.title
                                    .copyWith(fontSize: 20.sp)),
                            Text(c[0] as String,
                                style: AppTextStyles.caption.copyWith(
                                    color: AppColors.textSecondary)),
                          ],
                        ),
                      ],
                    ),
                  ))
              .toList(),
        );
      },
    );
  }

  Widget _statusPie(ReportData d) {
    final total = d.total;
    if (total == 0) return const Center(child: Text('No data'));
    return SizedBox(
      height: 200.h,
      child: PieChart(PieChartData(
        sectionsSpace: 2.r,
        centerSpaceRadius: 40.r,
        sections: [
          PieChartSectionData(
              value: d.active.toDouble(),
              color: AppColors.success,
              title: '${d.active}',
              radius: 55.r,
              titleStyle: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          PieChartSectionData(
              value: d.maintenance.toDouble(),
              color: AppColors.warning,
              title: '${d.maintenance}',
              radius: 55.r,
              titleStyle: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          PieChartSectionData(
              value: d.inactive.toDouble(),
              color: AppColors.textSecondary,
              title: '${d.inactive}',
              radius: 55.r,
              titleStyle: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          PieChartSectionData(
              value: d.disposed.toDouble(),
              color: AppColors.danger,
              title: '${d.disposed}',
              radius: 55.r,
              titleStyle: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
        ],
      )),
    );
  }

  Widget _categoryBar(ReportData d) {
    if (d.categories.isEmpty) return const Center(child: Text('No data'));
    final entries = d.categories.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxY = entries.first.value.toDouble() + 2;
    return SizedBox(
      height: 220.h,
      child: BarChart(BarChartData(
        maxY: maxY,
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: true, reservedSize: 30.w)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
              sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 60.h,
            getTitlesWidget: (value, meta) {
              final idx = value.toInt();
              if (idx >= entries.length) return const SizedBox();
              final label = entries[idx].key;
              return Padding(
                padding: EdgeInsets.only(top: 6.h),
                child: Text(
                    label.length > 8 ? '${label.substring(0, 8)}…' : label,
                    style:
                        TextStyle(
                            fontSize: 9.sp, color: AppColors.textSecondary),
                    textAlign: TextAlign.center),
              );
            },
          )),
        ),
        barGroups: entries
            .asMap()
            .entries
            .map((e) => BarChartGroupData(
                  x: e.key,
                  barRods: [
                    BarChartRodData(
                      toY: e.value.value.toDouble(),
                      color: AppColors.primaryBlue,
                      width: 14.w,
                      borderRadius: BorderRadius.circular(4.r),
                    )
                  ],
                ))
            .toList(),
      )),
    );
  }

  Widget _maintSummary(ReportData d) {
    if (d.maintenanceSummary.isEmpty) {
      return Text('No maintenance records in range',
          style: TextStyle(color: AppColors.textSecondary));
    }
    return Column(
      children: d.maintenanceSummary.entries
          .map((e) => Padding(
                padding: EdgeInsets.only(bottom: 8.h),
                child: Row(
                  children: [
                    Expanded(
                        child:
                            Text(e.key, style: AppTextStyles.body)),
                    Text('${e.value}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.accentCyan)),
                  ],
                ),
              ))
          .toList(),
    );
  }

  Widget _maintTable(ReportData d) {
    if (d.maintenanceRecords.isEmpty) {
      return Text('No records',
          style: TextStyle(color: AppColors.textSecondary));
    }
    return Column(
      children: d.maintenanceRecords
          .take(10)
          .map((r) => Card(
                margin: EdgeInsets.only(bottom: 8.h),
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.build_rounded,
                      color: AppColors.warning, size: 18),
                  title: Text(
                      '${r['device_name'] ?? '-'} • ${r['maintenance_type']}',
                      style: AppTextStyles.body),
                  subtitle: Text('${r['maintenance_date']} • ${r['status']}',
                      style: TextStyle(
                          fontSize: 11.sp,
                          color: AppColors.textSecondary)),
                ),
              ))
          .toList(),
    );
  }

  Future<void> _exportPdf() async {
    final d = _data!;
    await buildAndShowPdf(d, from: _from, to: _to);
  }
}
