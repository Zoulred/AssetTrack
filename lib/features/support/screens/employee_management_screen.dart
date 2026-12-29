import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../authentication/providers/auth_provider.dart';
import '../../dashboard/screens/dashboard_screen.dart';
import '../../devices/screens/device_list_screen.dart';
import '../providers/support_providers.dart';

class EmployeeManagementScreen extends ConsumerStatefulWidget {
  const EmployeeManagementScreen({super.key});

  @override
  ConsumerState<EmployeeManagementScreen> createState() =>
      _EmployeeManagementScreenState();
}

class _EmployeeManagementScreenState
    extends ConsumerState<EmployeeManagementScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final employees = ref.watch(employeesProvider);
    final devices = ref.watch(deviceListProvider);
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(title: const Text('Employees')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (value) => setState(() => _search = value.trim()),
              decoration: const InputDecoration(
                labelText: 'Search name, email, or department',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: employees.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not load employee accounts: $error',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.danger),
                  ),
                ),
              ),
              data: (items) {
                final query = _search.toLowerCase();
                final filtered = items.where((employee) {
                  final searchable = [
                    employee['full_name'],
                    employee['email'],
                    employee['department'],
                  ].join(' ').toLowerCase();
                  return searchable.contains(query);
                }).toList();
                if (filtered.isEmpty) {
                  return Center(
                    child: Text(
                      query.isEmpty ? 'No employee accounts.' : 'No matches.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(employeesProvider);
                    ref.invalidate(deviceListProvider);
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final employee = filtered[index];
                      final id = employee['id'] as String;
                      final fullName =
                          employee['full_name'] as String? ?? 'Unnamed';
                      final assignedCount = devices.asData?.value
                              .where((device) => device.assignedTo == id)
                              .length ??
                          0;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Text(
                              fullName.isEmpty
                                  ? 'U'
                                  : fullName.substring(0, 1).toUpperCase(),
                            ),
                          ),
                          title: Text(fullName),
                          subtitle: Text(
                            '${employee['email'] ?? ''}\n'
                            '${employee['department'] ?? 'No department'} · '
                            '${employee['role']} · '
                            '${employee['is_active'] == true ? 'Active' : 'Deactivated'}\n'
                            '$assignedCount assigned device(s)',
                          ),
                          isThreeLine: true,
                          trailing: PopupMenuButton<String>(
                            onSelected: (action) =>
                                _handleAction(context, employee, action),
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'view',
                                child: Text('View profile'),
                              ),
                              if (id != SupabaseService.currentUser?.id)
                                PopupMenuItem(
                                  value: employee['role'] == 'admin'
                                      ? 'employee'
                                      : 'admin',
                                  child: Text(employee['role'] == 'admin'
                                      ? 'Demote to Employee'
                                      : 'Promote to Admin'),
                                ),
                              if (id != SupabaseService.currentUser?.id ||
                                  employee['is_active'] != true)
                                PopupMenuItem(
                                  value: employee['is_active'] == true
                                      ? 'deactivate'
                                      : 'activate',
                                  child: Text(employee['is_active'] == true
                                      ? 'Deactivate account'
                                      : 'Activate account'),
                                ),
                            ],
                          ),
                          onTap: () => _showEmployeeDetails(
                            context,
                            employee,
                            assignedCount,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleAction(
    BuildContext context,
    Map<String, dynamic> employee,
    String action,
  ) async {
    if (action == 'view') {
      final count = ref
              .read(deviceListProvider)
              .asData
              ?.value
              .where((device) => device.assignedTo == employee['id'])
              .length ??
          0;
      _showEmployeeDetails(context, employee, count);
      return;
    }

    final changingRole = action == 'admin' || action == 'employee';
    final title = changingRole
        ? (action == 'admin' ? 'Promote to Admin?' : 'Demote to Employee?')
        : (action == 'activate' ? 'Activate account?' : 'Deactivate account?');
    final message = changingRole
        ? (action == 'admin'
            ? 'This gives ${employee['full_name']} full administrative access.'
            : 'This removes administrative access from ${employee['full_name']}.')
        : (action == 'activate'
            ? 'Allow ${employee['full_name']} to sign in again?'
            : 'Prevent ${employee['full_name']} from signing in?');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final service = ref.read(supportServiceProvider);
      if (changingRole) {
        await service.setEmployeeRole(employee['id'] as String, action);
      } else {
        await service.setEmployeeActive(
          employee['id'] as String,
          action == 'activate',
        );
      }
      ref.invalidate(employeesProvider);
      ref.invalidate(activityLogsProvider);
      ref.invalidate(currentProfileProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not update account: $error'),
          backgroundColor: AppColors.danger,
        ));
      }
    }
  }

  void _showEmployeeDetails(
    BuildContext context,
    Map<String, dynamic> employee,
    int assignedCount,
  ) {
    final overview = ref
        .read(supportServiceProvider)
        .getEmployeeOverview(employee['id'] as String);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(employee['full_name'] as String? ?? 'Employee'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Email: ${employee['email'] ?? '-'}'),
                Text('Department: ${employee['department'] ?? '-'}'),
                Text('Position: ${employee['position'] ?? '-'}'),
                Text('Role: ${employee['role'] ?? '-'}'),
                Text(
                    'Account: ${employee['is_active'] == true ? 'Active' : 'Deactivated'}'),
                const SizedBox(height: 8),
                Text('Assigned devices: $assignedCount'),
                const SizedBox(height: 12),
                FutureBuilder<Map<String, List<Map<String, dynamic>>>>(
                  future: overview,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Text(
                        'Could not load employee history: ${snapshot.error}',
                        style: TextStyle(color: AppColors.danger),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }
                    final devices = snapshot.data!['devices']!;
                    final tickets = snapshot.data!['tickets']!;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Assigned devices',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        if (devices.isEmpty)
                          const Text('No assigned devices.')
                        else
                          ...devices.map((device) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(device['device_name'].toString()),
                                subtitle: Text(
                                    '${device['asset_id']} · ${device['status']}'),
                              )),
                        const SizedBox(height: 8),
                        const Text('Ticket history',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        if (tickets.isEmpty)
                          const Text('No support tickets.')
                        else
                          ...tickets.map((ticket) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  '${ticket['ticket_number'] ?? 'Ticket'} · '
                                  '${ticket['title']}',
                                ),
                                subtitle: Text(ticket['status'].toString()),
                              )),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
