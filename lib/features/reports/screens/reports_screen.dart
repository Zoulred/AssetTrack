import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_bottom_navigation.dart';
import '../services/report_service.dart';
import '../services/pdf_service.dart';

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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error: $e'), backgroundColor: AppColors.danger));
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
      bottomNavigationBar: const AppBottomNavigation(location: '/reports'),
    );
  }

  Widget _body() {
    final d = _data!;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Preset chips
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: ['This Month', 'Last Month', 'This Year', 'Custom']
                .map((p) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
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
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (_from != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.date_range_rounded,
                    size: 17, color: AppColors.accentCyan),
                const SizedBox(width: 8),
                Text(
                  '${DateFormat('MMM dd, yyyy').format(_from!)}'
                  '${_to != null ? ' - ${DateFormat('MMM dd, yyyy').format(_to!)}' : ''}',
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
        const SizedBox(height: 20),

        // Summary cards
        _summaryGrid(d),

        const SizedBox(height: 24),
        const Text('Device Status Distribution',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        _statusPie(d),

        const SizedBox(height: 24),
        const Text('Devices by Category',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        _categoryBar(d),

        const SizedBox(height: 24),
        const Text('Maintenance Summary',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        _maintSummary(d),

        const SizedBox(height: 24),
        const Text('Recent Maintenance',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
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
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.55,
      children: cards
          .map((c) => Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.cardBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(c[3] as IconData, color: c[2] as Color, size: 20),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${c[1]}',
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold)),
                        Text(c[0] as String,
                            style: const TextStyle(
                                fontSize: 11, color: AppColors.textSecondary)),
                      ],
                    ),
                  ],
                ),
              ))
          .toList(),
    );
  }

  Widget _statusPie(ReportData d) {
    final total = d.total;
    if (total == 0) return const Center(child: Text('No data'));
    return SizedBox(
      height: 200,
      child: PieChart(PieChartData(
        sectionsSpace: 2,
        centerSpaceRadius: 40,
        sections: [
          PieChartSectionData(
              value: d.active.toDouble(),
              color: AppColors.success,
              title: '${d.active}',
              radius: 55,
              titleStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          PieChartSectionData(
              value: d.maintenance.toDouble(),
              color: AppColors.warning,
              title: '${d.maintenance}',
              radius: 55,
              titleStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          PieChartSectionData(
              value: d.inactive.toDouble(),
              color: AppColors.textSecondary,
              title: '${d.inactive}',
              radius: 55,
              titleStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          PieChartSectionData(
              value: d.disposed.toDouble(),
              color: AppColors.danger,
              title: '${d.disposed}',
              radius: 55,
              titleStyle: const TextStyle(
                  fontSize: 12,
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
      height: 220,
      child: BarChart(BarChartData(
        maxY: maxY,
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: true, reservedSize: 30)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
              sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 60,
            getTitlesWidget: (value, meta) {
              final idx = value.toInt();
              if (idx >= entries.length) return const SizedBox();
              final label = entries[idx].key;
              return Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                    label.length > 8 ? '${label.substring(0, 8)}…' : label,
                    style: const TextStyle(
                        fontSize: 9, color: AppColors.textSecondary),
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
                      width: 14,
                      borderRadius: BorderRadius.circular(4),
                    )
                  ],
                ))
            .toList(),
      )),
    );
  }

  Widget _maintSummary(ReportData d) {
    if (d.maintenanceSummary.isEmpty) {
      return const Text('No maintenance records in range',
          style: TextStyle(color: AppColors.textSecondary));
    }
    return Column(
      children: d.maintenanceSummary.entries
          .map((e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                        child:
                            Text(e.key, style: const TextStyle(fontSize: 13))),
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
      return const Text('No records',
          style: TextStyle(color: AppColors.textSecondary));
    }
    return Column(
      children: d.maintenanceRecords
          .take(10)
          .map((r) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.build_rounded,
                      color: AppColors.warning, size: 18),
                  title: Text(
                      '${r['device_name'] ?? '-'} • ${r['maintenance_type']}',
                      style: const TextStyle(fontSize: 13)),
                  subtitle: Text('${r['maintenance_date']} • ${r['status']}',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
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
