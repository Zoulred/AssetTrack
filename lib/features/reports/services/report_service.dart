import '../../../core/services/supabase_service.dart';
import '../../../shared/models/device.dart';
import '../../devices/services/device_service.dart';
import '../../maintenance/services/maintenance_service.dart';

class ReportService {
  final _device = DeviceService();
  final _maint = MaintenanceService();

  Future<ReportData> generate({DateTime? from, DateTime? to}) async {
    final devices = await _device.getAll();
    final filtered = devices.where((d) {
      if (from == null || d.createdAt == null) return true;
      final c = d.createdAt!;
      if (c.isBefore(from)) return false;
      if (to != null && c.isAfter(to.add(const Duration(days: 1))))
        return false;
      return true;
    }).toList();

    final stats = await _device.getStats();
    final categories = <String, int>{};
    for (final d in filtered) {
      final c = d.category ?? 'Other';
      categories[c] = (categories[c] ?? 0) + 1;
    }
    final maintSummary = await _maint.getSummary(from: from, to: to);
    final _db = SupabaseService.client;
    final maintList = await _db
        .from('maintenance_records')
        .select('*, devices(device_name)')
        .order('maintenance_date', ascending: false)
        .limit(20);
    return ReportData(
      total: stats['total'] ?? 0,
      active: stats['active'] ?? 0,
      maintenance: stats['maintenance'] ?? 0,
      inactive: stats['inactive'] ?? 0,
      disposed: stats['disposed'] ?? 0,
      devices: filtered,
      categories: categories,
      maintenanceSummary: maintSummary,
      maintenanceRecords: (maintList as List).map((e) {
        final m = Map<String, dynamic>.from(e);
        if (m['devices'] != null)
          m['device_name'] = m['devices']['device_name'];
        return m;
      }).toList(),
    );
  }
}

class ReportData {
  final int total, active, maintenance, inactive, disposed;
  final List<Device> devices;
  final Map<String, int> categories;
  final Map<String, int> maintenanceSummary;
  final List<Map<String, dynamic>> maintenanceRecords;

  ReportData({
    required this.total,
    required this.active,
    required this.maintenance,
    required this.inactive,
    required this.disposed,
    required this.devices,
    required this.categories,
    required this.maintenanceSummary,
    required this.maintenanceRecords,
  });
}
