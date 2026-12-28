import '../../../core/services/supabase_service.dart';

class MaintenanceService {
  final _db = SupabaseService.client;

  Future<List<Map<String, dynamic>>> getAll() async {
    final data = await _db
        .from('maintenance_records')
        .select('*, devices(device_name, asset_id)')
        .order('maintenance_date', ascending: false);
    return (data as List).map((e) {
      final m = Map<String, dynamic>.from(e);
      if (m['devices'] != null) {
        m['device_name'] = m['devices']['device_name'];
        m['asset_id'] = m['devices']['asset_id'];
      }
      return m;
    }).toList();
  }

  Future<List<Map<String, dynamic>>> getByDevice(String deviceId) async {
    final data = await _db
        .from('maintenance_records')
        .select()
        .eq('device_id', deviceId)
        .order('maintenance_date', ascending: false);
    return (data as List).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<List<Map<String, dynamic>>> getRecent({int limit = 5}) async {
    final data = await _db
        .from('maintenance_records')
        .select('*, devices(device_name)')
        .order('created_at', ascending: false)
        .limit(limit);
    return (data as List).map((e) {
      final m = Map<String, dynamic>.from(e);
      if (m['devices'] != null) m['device_name'] = m['devices']['device_name'];
      return m;
    }).toList();
  }

  Future<void> create(Map<String, dynamic> data) async {
    await _db.from('maintenance_records').insert({
      ...data,
      'created_by': SupabaseService.currentUser?.id,
    });
  }

  Future<Map<String, int>> getSummary({DateTime? from, DateTime? to}) async {
    var q = _db.from('maintenance_records').select('status, maintenance_type');
    if (from != null)
      q = q.gte('maintenance_date', from.toIso8601String().substring(0, 10));
    if (to != null)
      q = q.lte('maintenance_date', to.toIso8601String().substring(0, 10));
    final data = await q;
    final result = <String, int>{};
    for (final r in (data as List)) {
      final t = r['maintenance_type'] ?? 'Other';
      result[t] = (result[t] ?? 0) + 1;
    }
    return result;
  }
}
