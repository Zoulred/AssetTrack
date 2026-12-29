import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/support_providers.dart';

class SupportTicketsScreen extends ConsumerWidget {
  const SupportTicketsScreen({
    super.key,
    required this.adminMode,
    this.createNew = false,
  });

  final bool adminMode;
  final bool createNew;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tickets = ref.watch(ticketsProvider);
    if (createNew) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showCreateTicket(context, ref);
      });
    }

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(
        title: Text(adminMode ? 'Support Tickets' : 'My Tickets'),
        actions: [
          if (!adminMode)
            IconButton(
              tooltip: 'Report an issue',
              onPressed: () => _showCreateTicket(context, ref),
              icon: const Icon(Icons.add_rounded),
            ),
        ],
      ),
      body: tickets.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Could not load tickets: $error',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ),
        data: (items) => items.isEmpty
            ? Center(
                child: Text(
                  adminMode
                      ? 'No support tickets.'
                      : 'You have no tickets yet.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(ticketsProvider),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final ticket = items[index];
                    final device = ticket['devices'];
                    final deviceLabel = device is Map
                        ? '${device['device_name']} (${device['asset_id']})'
                        : 'No device selected';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.confirmation_num_outlined),
                        ),
                        title: Text(
                          '${ticket['ticket_number'] ?? 'Ticket'} · ${ticket['title']}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${ticket['category']} · ${ticket['status']}\n$deviceLabel',
                        ),
                        isThreeLine: true,
                        trailing: adminMode
                            ? PopupMenuButton<String>(
                                onSelected: (value) => _updateTicket(
                                  context,
                                  ref,
                                  ticket,
                                  value,
                                ),
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'assign',
                                    child: Text('Assign to me'),
                                  ),
                                  PopupMenuItem(
                                    value: 'in_progress',
                                    child: Text('Mark in progress'),
                                  ),
                                  PopupMenuItem(
                                    value: 'waiting_for_employee',
                                    child: Text('Waiting for employee'),
                                  ),
                                  PopupMenuItem(
                                    value: 'resolved',
                                    child: Text('Resolve'),
                                  ),
                                  PopupMenuItem(
                                    value: 'closed',
                                    child: Text('Close'),
                                  ),
                                ],
                              )
                            : null,
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (_) => _TicketDetailsDialog(
                            ticket: ticket,
                            adminMode: adminMode,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }

  Future<void> _updateTicket(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> ticket,
    String action,
  ) async {
    try {
      final service = ref.read(supportServiceProvider);
      if (action == 'assign') {
        await service.updateTicket(
          ticket['id'] as String,
          assignedTechnicianId: SupabaseService.currentUser?.id,
        );
      } else {
        await service.updateTicket(ticket['id'] as String, status: action);
      }
      ref.invalidate(ticketsProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not update ticket: $error'),
          backgroundColor: AppColors.danger,
        ));
      }
    }
  }

  Future<void> _showCreateTicket(BuildContext context, WidgetRef ref) async {
    if (!context.mounted) return;
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => const _NewTicketDialog(),
    );
    if (created == true) {
      ref.invalidate(ticketsProvider);
      if (context.mounted) context.go('/employee/tickets');
    }
  }
}

class _NewTicketDialog extends ConsumerStatefulWidget {
  const _NewTicketDialog();

  @override
  ConsumerState<_NewTicketDialog> createState() => _NewTicketDialogState();
}

class _NewTicketDialogState extends ConsumerState<_NewTicketDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  String _category = 'Hardware';
  String? _deviceId;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final devices = ref.watch(assignedDevicesProvider);
    return AlertDialog(
      title: const Text('Report an issue'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Issue title'),
                  validator: (value) =>
                      value == null || value.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    'Hardware',
                    'Software',
                    'Network',
                    'Access',
                    'Other',
                  ]
                      .map((item) =>
                          DropdownMenuItem(value: item, child: Text(item)))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _category = value);
                  },
                ),
                const SizedBox(height: 12),
                devices.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (error, _) => Text(
                    'Could not load your devices: $error',
                    style: TextStyle(color: AppColors.danger),
                  ),
                  data: (items) => DropdownButtonFormField<String?>(
                    initialValue: _deviceId,
                    decoration: const InputDecoration(
                      labelText: 'Related device (optional)',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('No device'),
                      ),
                      ...items.map((device) => DropdownMenuItem<String?>(
                            value: device.id,
                            child: Text(
                              '${device.assetId} · ${device.deviceName}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          )),
                    ],
                    onChanged: (value) => setState(() => _deviceId = value),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _description,
                  minLines: 3,
                  maxLines: 5,
                  decoration:
                      const InputDecoration(labelText: 'Describe the issue'),
                  validator: (value) =>
                      value == null || value.trim().isEmpty ? 'Required' : null,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Submit ticket'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(supportServiceProvider).createTicket(
            title: _title.text.trim(),
            category: _category,
            description: _description.text.trim(),
            deviceId: _deviceId,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not submit ticket: $error'),
          backgroundColor: AppColors.danger,
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _TicketDetailsDialog extends ConsumerStatefulWidget {
  const _TicketDetailsDialog({
    required this.ticket,
    required this.adminMode,
  });

  final Map<String, dynamic> ticket;
  final bool adminMode;

  @override
  ConsumerState<_TicketDetailsDialog> createState() =>
      _TicketDetailsDialogState();
}

class _TicketDetailsDialogState extends ConsumerState<_TicketDetailsDialog> {
  final _message = TextEditingController();
  bool _internal = false;
  bool _sending = false;
  late Future<List<Map<String, dynamic>>> _updates;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  void _reload() {
    _updates = ref
        .read(supportServiceProvider)
        .getTicketUpdates(widget.ticket['id'] as String);
  }

  @override
  Widget build(BuildContext context) {
    final device = widget.ticket['devices'];
    return AlertDialog(
      title: Text(widget.ticket['ticket_number']?.toString() ?? 'Ticket'),
      content: SizedBox(
        width: 480,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              widget.ticket['title']?.toString() ?? '',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              '${widget.ticket['category']} · ${widget.ticket['priority']} · '
              '${widget.ticket['status']}',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            if (device is Map)
              Text(
                'Device: ${device['device_name']} (${device['asset_id']})',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            const SizedBox(height: 12),
            Text(widget.ticket['description']?.toString() ?? ''),
            if (widget.ticket['resolution_details'] != null) ...[
              const SizedBox(height: 12),
              Text(
                'Resolution: ${widget.ticket['resolution_details']}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 18),
            const Text('Updates',
                style: TextStyle(fontWeight: FontWeight.bold)),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _updates,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text('Could not load updates: ${snapshot.error}');
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.data!.isEmpty) {
                  return Text(
                    'No updates yet.',
                    style: TextStyle(color: AppColors.textSecondary),
                  );
                }
                return Column(
                  children: snapshot.data!
                      .map((update) => Card(
                            child: ListTile(
                              title: Text(update['message']?.toString() ?? ''),
                              subtitle: Text(
                                update['is_internal'] == true
                                    ? 'Private technician note'
                                    : 'Response',
                              ),
                            ),
                          ))
                      .toList(),
                );
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _message,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Add a response'),
            ),
            if (widget.adminMode)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Private internal note'),
                value: _internal,
                onChanged: (value) =>
                    setState(() => _internal = value ?? false),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        ElevatedButton(
          onPressed: _sending ? null : _send,
          child: _sending
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Send'),
        ),
      ],
    );
  }

  Future<void> _send() async {
    final message = _message.text.trim();
    if (message.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref.read(supportServiceProvider).addTicketUpdate(
            widget.ticket['id'] as String,
            message,
            internal: _internal,
          );
      _message.clear();
      _internal = false;
      _reload();
      if (mounted) setState(() {});
      ref.invalidate(ticketsProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not send update: $error'),
          backgroundColor: AppColors.danger,
        ));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}
