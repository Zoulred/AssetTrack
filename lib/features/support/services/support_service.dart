import 'dart:io';

import '../../../core/services/supabase_service.dart';
import '../../devices/services/device_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class SupportService {
  final _db = SupabaseService.client;

  String get _userId {
    final id = SupabaseService.currentUser?.id;
    if (id == null) throw StateError('Sign in to use support features.');
    return id;
  }

  Future<List<Map<String, dynamic>>> getTickets() async {
    final rows = await _db
        .from('support_tickets')
        .select(
            '*, devices(device_name, asset_id), employee:profiles!support_tickets_employee_id_fkey(full_name, email)')
        .order('created_at', ascending: false);
    return (rows as List).map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> getTicketUpdates(String ticketId) async {
    final rows = await _db
        .from('ticket_updates')
        .select()
        .eq('ticket_id', ticketId)
        .order('created_at');
    return (rows as List).map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<String> createTicket({
    required String title,
    required String category,
    required String description,
    String? deviceId,
  }) async {
    final row = await _db
        .from('support_tickets')
        .insert({
          'employee_id': _userId,
          'title': title,
          'category': category,
          'description': description,
          if (deviceId != null) 'device_id': deviceId,
        })
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<String> uploadTicketAttachment({
    required String ticketId,
    required String employeeId,
    required String filePath,
    bool internal = false,
  }) async {
    final file = File(filePath);
    final bytes = await file.readAsBytes();
    if (bytes.length > 10 * 1024 * 1024) {
      throw StateError('Attachment must be smaller than 10 MB.');
    }
    final uploaderId = _userId;
    final extension = filePath.split('.').last.toLowerCase();
    final ownerFolder = internal ? uploaderId : employeeId;
    final path =
        '$ownerFolder/$ticketId/$uploaderId-${const Uuid().v4()}.$extension';
    await _db.storage.from('support-attachments').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: 'image/${extension == 'jpg' ? 'jpeg' : extension}',
            upsert: false,
          ),
        );
    return path;
  }

  Future<String> getTicketAttachmentUrl(String path) {
    return _db.storage.from('support-attachments').createSignedUrl(
          path,
          60 * 60,
        );
  }

  Future<void> updateTicket(
    String ticketId, {
    String? status,
    String? priority,
    String? resolutionDetails,
    String? assignedTechnicianId,
  }) async {
    final fields = <String, dynamic>{};
    if (status != null) {
      fields['status'] = status;
      fields['resolved_at'] = status == 'resolved' || status == 'closed'
          ? DateTime.now().toUtc().toIso8601String()
          : null;
    }
    if (priority != null) fields['priority'] = priority;
    if (resolutionDetails != null) {
      fields['resolution_details'] = resolutionDetails;
    }
    if (assignedTechnicianId != null) {
      fields['assigned_technician_id'] = assignedTechnicianId;
    }
    if (fields.isEmpty) return;
    await _db.from('support_tickets').update(fields).eq('id', ticketId);
  }

  Future<void> addTicketUpdate(
    String ticketId,
    String message, {
    bool internal = false,
    String? attachmentUrl,
  }) async {
    await _db.from('ticket_updates').insert({
      'ticket_id': ticketId,
      'user_id': _userId,
      'message': message,
      'is_internal': internal,
      if (attachmentUrl != null) 'attachment_url': attachmentUrl,
    });
  }

  Future<List<Map<String, dynamic>>> getDeviceRequests() async {
    final rows = await _db
        .from('device_requests')
        .select(
            '*, employee:profiles!device_requests_employee_id_fkey(full_name, email)')
        .order('created_at', ascending: false);
    return (rows as List).map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> createDeviceRequest({
    required String category,
    required String deviceType,
    required String reason,
  }) async {
    await _db.from('device_requests').insert({
      'employee_id': _userId,
      'requested_category': category,
      'device_type': deviceType,
      'reason': reason,
    });
  }

  Future<void> reviewDeviceRequest(
    String requestId, {
    required String status,
    String? notes,
  }) async {
    await _db.from('device_requests').update({
      'status': status,
      'reviewed_by': _userId,
      'review_notes': notes,
    }).eq('id', requestId);
  }

  Future<void> fulfillDeviceRequest(
    String requestId,
    String deviceId,
  ) async {
    await _db.rpc(
      'inventra_admin_fulfill_device_request',
      params: {
        'p_request_id': requestId,
        'p_device_id': deviceId,
      },
    );
  }

  Future<List<Map<String, dynamic>>> getAvailableDevices() async {
    final devices = await DeviceService().getUnassignedDevices();
    return devices
        .map((device) => {
              'id': device.id,
              'asset_id': device.assetId,
              'device_name': device.deviceName,
            })
        .toList();
  }

  Future<void> cancelDeviceRequest(String requestId) async {
    await _db
        .from('device_requests')
        .update({'status': 'cancelled'})
        .eq('id', requestId)
        .eq('employee_id', _userId);
  }

  Future<List<Map<String, dynamic>>> getMaintenanceRequests() async {
    final rows = await _db
        .from('maintenance_requests')
        .select(
            '*, devices(device_name, asset_id), employee:profiles!maintenance_requests_employee_id_fkey(full_name, email)')
        .order('created_at', ascending: false);
    return (rows as List).map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> createMaintenanceRequest({
    required String deviceId,
    required String type,
    required String description,
  }) async {
    await _db.from('maintenance_requests').insert({
      'employee_id': _userId,
      'device_id': deviceId,
      'maintenance_type': type,
      'description': description,
    });
  }

  Future<void> reviewMaintenanceRequest(
    String requestId, {
    required String status,
    String? notes,
    DateTime? scheduledDate,
  }) async {
    await _db.rpc(
      'inventra_admin_review_maintenance_request',
      params: {
        'p_request_id': requestId,
        'p_status': status,
        'p_notes': notes,
        'p_scheduled_date': scheduledDate?.toIso8601String().substring(0, 10),
      },
    );
  }

  Future<void> cancelMaintenanceRequest(String requestId) async {
    await _db
        .from('maintenance_requests')
        .update({'status': 'cancelled'})
        .eq('id', requestId)
        .eq('employee_id', _userId);
  }

  Future<List<Map<String, dynamic>>> getEmployees() async {
    final rows = await _db
        .from('profiles')
        .select(
            'id, full_name, email, role, department, position, is_active, created_at')
        .order('full_name');
    return (rows as List).map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, List<Map<String, dynamic>>>> getEmployeeOverview(
      String employeeId) async {
    final results = await Future.wait([
      _db
          .from('devices')
          .select('id, asset_id, device_name, status')
          .eq('assigned_to', employeeId)
          .isFilter('deleted_at', null)
          .order('device_name'),
      _db
          .from('support_tickets')
          .select('id, ticket_number, title, status, created_at')
          .eq('employee_id', employeeId)
          .order('created_at', ascending: false)
          .limit(50),
    ]);
    return {
      'devices': (results[0] as List)
          .map((row) => Map<String, dynamic>.from(row))
          .toList(),
      'tickets': (results[1] as List)
          .map((row) => Map<String, dynamic>.from(row))
          .toList(),
    };
  }

  Future<Map<String, int>> getAdminMetrics() async {
    final results = await Future.wait([
      _db
          .from('profiles')
          .select('id')
          .eq('role', 'employee')
          .eq('is_active', true),
      _db.from('support_tickets').select('status'),
      _db.from('device_requests').select('status'),
      _db.from('maintenance_requests').select('status'),
    ]);
    final employees = results[0] as List;
    final tickets = results[1] as List;
    final deviceRequests = results[2] as List;
    final maintenanceRequests = results[3] as List;
    return {
      'employees': employees.length,
      'open_tickets': tickets
          .where((ticket) => [
                'open',
                'in_progress',
                'waiting_for_employee',
              ].contains(ticket['status']))
          .length,
      'pending_device_requests': deviceRequests
          .where((request) => request['status'] == 'pending')
          .length,
      'maintenance_scheduled': maintenanceRequests
          .where((request) => [
                'approved',
                'in_progress',
              ].contains(request['status']))
          .length,
    };
  }

  Future<void> setEmployeeRole(String userId, String role) async {
    await _db.rpc(
      'inventra_admin_set_role',
      params: {'p_user_id': userId, 'p_role': role},
    );
  }

  Future<void> setEmployeeActive(String userId, bool isActive) async {
    await _db.rpc(
      'inventra_admin_set_active',
      params: {'p_user_id': userId, 'p_is_active': isActive},
    );
  }

  Future<List<Map<String, dynamic>>> getNotifications() async {
    final rows = await _db
        .from('notifications')
        .select()
        .order('created_at', ascending: false)
        .limit(50);
    return (rows as List).map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> markNotificationRead(String id) async {
    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('id', id)
        .eq('user_id', _userId);
  }

  Future<List<Map<String, dynamic>>> getActivityLogs() async {
    final rows = await _db
        .from('activity_logs')
        .select('*, profile:profiles!activity_logs_user_id_fkey(full_name)')
        .order('created_at', ascending: false)
        .limit(200);
    return (rows as List).map((row) => Map<String, dynamic>.from(row)).toList();
  }
}
