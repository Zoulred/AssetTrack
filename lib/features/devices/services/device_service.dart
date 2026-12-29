import 'dart:io';
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../core/services/supabase_service.dart';
import '../../../shared/models/device.dart';
import 'device_qr_code.dart';

class DeviceService {
  final _db = SupabaseService.client;

  Future<List<Device>> getAll() async {
    final data = await _db
        .from('devices')
        .select()
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);
    return (data as List).map((e) => Device.fromJson(e)).toList();
  }

  Future<List<Device>> getAssignedToMe() async {
    final userId = SupabaseService.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in to view your assigned devices.');
    }
    final data = await _db
        .from('devices')
        .select()
        .eq('assigned_to', userId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);
    return (data as List).map((e) => Device.fromJson(e)).toList();
  }

  Future<List<Device>> getUnassignedDevices() async {
    final data = await _db
        .from('devices')
        .select()
        .isFilter('assigned_to', null)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);
    return (data as List).map((e) => Device.fromJson(e)).toList();
  }

  Future<Device?> getById(String id) async {
    final data = await _db
        .from('devices')
        .select()
        .eq('id', id)
        .isFilter('deleted_at', null)
        .maybeSingle();
    return data == null ? null : Device.fromJson(data);
  }

  Future<Device?> getByAssetOrQr(String code) async {
    final lookupCode = DeviceQrCode.lookupValue(code);
    if (lookupCode.isEmpty) return null;

    final byAssetId = await _db
        .from('devices')
        .select()
        .eq('asset_id', lookupCode)
        .isFilter('deleted_at', null)
        .maybeSingle();
    if (byAssetId != null) return Device.fromJson(byAssetId);

    if (!DeviceQrCode.isUuid(lookupCode)) return null;
    final byId = await _db
        .from('devices')
        .select()
        .eq('id', lookupCode)
        .isFilter('deleted_at', null)
        .maybeSingle();
    return byId == null ? null : Device.fromJson(byId);
  }

  Future<String> generateAssetId() async {
    final year = DateTime.now().year;
    final data = await _db.from('devices').select('asset_id');
    final count = (data as List).length + 1;
    return 'IT-$year-${count.toString().padLeft(4, '0')}';
  }

  Future<bool> assetIdExists(String assetId, {String? excludeId}) async {
    final data = await _db.from('devices').select('id').eq('asset_id', assetId);
    if (excludeId != null) {
      return (data as List).any((e) => e['id'] != excludeId);
    }
    return (data as List).isNotEmpty;
  }

  Future<String?> uploadImage(String deviceId, String filePath) async {
    final file = File(filePath);
    final bytes = await file.readAsBytes();
    final ext = filePath.split('.').last;
    final path = '$deviceId-${const Uuid().v4()}.$ext';
    await _db.storage.from('device-images').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(upsert: true),
        );
    return path;
  }

  Future<Uint8List?> downloadImage(String imageUrl) async {
    final uri = Uri.tryParse(imageUrl);
    final segments = uri?.pathSegments ?? const <String>[];
    final bucketIndex = segments.indexOf('device-images');
    final path = bucketIndex >= 0 && bucketIndex < segments.length - 1
        ? segments.skip(bucketIndex + 1).join('/')
        : imageUrl;
    if (path.isEmpty) return null;
    return _db.storage.from('device-images').download(path);
  }

  Future<Device> create(Device device) async {
    final userId = SupabaseService.currentUser?.id;
    final row = await _db
        .from('devices')
        .insert({
          ...device.toMap(),
          'created_by': userId,
        })
        .select()
        .single();
    return Device.fromJson(row);
  }

  Future<Device> update(String id, Map<String, dynamic> fields) async {
    final userId = SupabaseService.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in before editing a device.');
    }
    final row = await _db
        .from('devices')
        .update(fields)
        .eq('id', id)
        .isFilter('deleted_at', null)
        .select()
        .single();
    return Device.fromJson(row);
  }

  Future<void> delete(String id) async {
    final userId = SupabaseService.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in before deleting a device.');
    }
    await _db
        .from('devices')
        .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id)
        .isFilter('deleted_at', null)
        .select('id')
        .single();
  }

  Future<List<Device>> getRecentlyDeleted() async {
    final userId = SupabaseService.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in to view recently deleted devices.');
    }
    final data = await _db
        .from('devices')
        .select()
        .not('deleted_at', 'is', null)
        .order('deleted_at', ascending: false);
    return (data as List).map((e) => Device.fromJson(e)).toList();
  }

  Future<void> restore(String id) async {
    final userId = SupabaseService.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in before restoring a device.');
    }
    await _db
        .from('devices')
        .update({'deleted_at': null})
        .eq('id', id)
        .not('deleted_at', 'is', null)
        .select('id')
        .single();
  }

  Future<Map<String, int>> getStats() async {
    final data = await _db
        .from('devices')
        .select('status, assigned_to')
        .isFilter('deleted_at', null);
    int total = 0,
        active = 0,
        maintenance = 0,
        inactive = 0,
        disposed = 0,
        assigned = 0;
    for (final r in (data as List)) {
      total++;
      if (r['assigned_to'] != null) assigned++;
      switch (r['status']) {
        case 'Active':
          active++;
          break;
        case 'Under Maintenance':
          maintenance++;
          break;
        case 'Inactive':
          inactive++;
          break;
        case 'Disposed':
          disposed++;
          break;
      }
    }
    return {
      'total': total,
      'active': active,
      'maintenance': maintenance,
      'inactive': inactive,
      'disposed': disposed,
      'assigned': assigned,
      'available': total - assigned,
    };
  }

  Future<List<Device>> recentlyAdded({int limit = 5}) async {
    final data = await _db
        .from('devices')
        .select()
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false)
        .limit(limit);
    return (data as List).map((e) => Device.fromJson(e)).toList();
  }

  Future<List<Map<String, dynamic>>> getAssignmentHistory(
      String deviceId) async {
    final data = await _db
        .from('device_assignments')
        .select(
            '*, employee:profiles!device_assignments_employee_id_fkey(full_name, email)')
        .eq('device_id', deviceId)
        .order('assigned_at', ascending: false);
    return (data as List).map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> assignToEmployee(
    String deviceId,
    String employeeId, {
    String? notes,
  }) async {
    await _db.rpc(
      'inventra_admin_assign_device',
      params: {
        'p_device_id': deviceId,
        'p_employee_id': employeeId,
        'p_notes': notes,
      },
    );
  }

  Future<void> unassign(String deviceId) async {
    await _db.rpc(
      'inventra_admin_unassign_device',
      params: {'p_device_id': deviceId},
    );
  }
}
