import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../devices/services/device_service.dart';
import '../services/support_service.dart';

final supportServiceProvider = Provider((ref) => SupportService());
final assignedDevicesProvider = FutureProvider((ref) {
  return DeviceService().getAssignedToMe();
});
final ticketsProvider = FutureProvider((ref) {
  return ref.watch(supportServiceProvider).getTickets();
});
final deviceRequestsProvider = FutureProvider((ref) {
  return ref.watch(supportServiceProvider).getDeviceRequests();
});
final maintenanceRequestsProvider = FutureProvider((ref) {
  return ref.watch(supportServiceProvider).getMaintenanceRequests();
});
final notificationsProvider = FutureProvider((ref) {
  return ref.watch(supportServiceProvider).getNotifications();
});
final employeesProvider = FutureProvider((ref) {
  return ref.watch(supportServiceProvider).getEmployees();
});
final activityLogsProvider = FutureProvider((ref) {
  return ref.watch(supportServiceProvider).getActivityLogs();
});
