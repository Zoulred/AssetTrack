import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/services/SupabaseService.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../providers/SupportProviders.dart';

class SupportTicketsScreen extends ConsumerStatefulWidget {
  const SupportTicketsScreen({
    super.key,
    required this.adminMode,
    this.createNew = false,
  });

  final bool adminMode;
  final bool createNew;

  @override
  ConsumerState<SupportTicketsScreen> createState() =>
      _SupportTicketsScreenState();
}

class _SupportTicketsScreenState extends ConsumerState<SupportTicketsScreen> {
  bool _createPrompted = false;

  @override
  Widget build(BuildContext context) {
    final tickets = ref.watch(ticketsProvider);
    if (widget.createNew && !_createPrompted) {
      _createPrompted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showCreateTicket(context, ref);
      });
    }

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(
        title: Text(widget.adminMode ? 'Support Tickets' : 'My Tickets'),
        actions: [
          if (!widget.adminMode)
            IconButton(
              tooltip: 'Report an issue',
              onPressed: () => _showCreateTicket(context, ref),
              icon: const Icon(Icons.add_rounded),
            ),
        ],
      ),
      body: tickets.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: Padding(
            padding: EdgeInsets.all(24.r),
            child: const AppErrorState(
              message:
                  'Could not load tickets. Pull down to refresh and retry.',
            ),
          ),
        ),
        data: (items) => items.isEmpty
            ? Center(
                child: Text(
                  widget.adminMode
                      ? 'No support tickets.'
                      : 'You have no tickets yet.',
                  style: AppTextStyles.body
                      .copyWith(color: AppColors.textSecondary),
                ),
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(ticketsProvider),
                child: ListView.builder(
                  padding: EdgeInsets.all(16.r),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final ticket = items[index];
                    final device = ticket['devices'];
                    final deviceLabel = device is Map
                        ? '${device['device_name']} (${device['asset_id']})'
                        : 'No device selected';
                    final employee = ticket['employee'];
                    final requester = employee is Map
                        ? employee['full_name']?.toString() ?? 'Employee'
                        : 'Employee';
                    return Card(
                      margin: EdgeInsets.only(bottom: 10.h),
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.confirmation_num_outlined),
                        ),
                        title: Text(
                          '${ticket['ticket_number'] ?? 'Ticket'} · ${ticket['title']}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.title,
                        ),
                        subtitle: Text(
                          '${widget.adminMode ? '$requester · ' : ''}'
                          '${ticket['category']} · ${ticket['status']}\n$deviceLabel',
                        ),
                        isThreeLine: true,
                        trailing: widget.adminMode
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
                                  PopupMenuItem(
                                    value: 'priority:low',
                                    child: Text('Priority: Low'),
                                  ),
                                  PopupMenuItem(
                                    value: 'priority:normal',
                                    child: Text('Priority: Normal'),
                                  ),
                                  PopupMenuItem(
                                    value: 'priority:high',
                                    child: Text('Priority: High'),
                                  ),
                                  PopupMenuItem(
                                    value: 'priority:urgent',
                                    child: Text('Priority: Urgent'),
                                  ),
                                ],
                              )
                            : null,
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (_) => _TicketDetailsDialog(
                            ticket: ticket,
                            adminMode: widget.adminMode,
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
      } else if (action.startsWith('priority:')) {
        await service.updateTicket(
          ticket['id'] as String,
          priority: action.substring('priority:'.length),
        );
      } else {
        final resolution =
            action == 'resolved' ? await _askResolution(context) : null;
        if (action == 'resolved' && resolution == null) return;
        await service.updateTicket(
          ticket['id'] as String,
          status: action,
          resolutionDetails: resolution,
        );
      }
      ref.invalidate(ticketsProvider);
    } catch (error) {
      AppNotifications.showError(
        context,
        message: 'Could not update the ticket. Please try again.',
        error: error,
      );
    }
  }

  Future<String?> _askResolution(BuildContext context) async {
    return showDialog<String>(
      context: context,
      builder: (_) => const _ResolutionNoteDialog(),
    );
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
  XFile? _attachment;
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
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 440.w),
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
                SizedBox(height: 8.h),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickAttachment,
                  icon: const Icon(Icons.attach_file_rounded),
                  label: Text(_attachment == null
                      ? 'Attach an image (optional)'
                      : 'Change attached image'),
                ),
                if (_attachment != null)
                  Text(
                    _attachment!.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                SizedBox(height: 12.h),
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
                SizedBox(height: 12.h),
                devices.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => const AppErrorState(
                    message: 'Could not load your devices. Please try again.',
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
                SizedBox(height: 12.h),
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
              ? SizedBox(
                  width: 18.w,
                  height: 18.h,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Submit ticket'),
        ),
      ],
    );
  }

  Future<void> _pickAttachment() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 1600,
    );
    if (image != null && mounted) setState(() => _attachment = image);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final service = ref.read(supportServiceProvider);
      final ticketId = await service.createTicket(
        title: _title.text.trim(),
        category: _category,
        description: _description.text.trim(),
        deviceId: _deviceId,
      );
      if (_attachment != null) {
        try {
          final attachmentPath = await service.uploadTicketAttachment(
            ticketId: ticketId,
            employeeId: SupabaseService.currentUser?.id ??
                (throw StateError('Sign in before attaching an image.')),
            filePath: _attachment!.path,
          );
          await service.addTicketUpdate(
            ticketId,
            'Supporting image attached.',
            attachmentUrl: attachmentPath,
          );
        } catch (error) {
          if (mounted) {
            AppNotifications.showError(
              context,
              message:
                  'Ticket submitted, but the image could not be attached. You can try again from the ticket.',
              error: error,
            );
          }
        }
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        AppNotifications.showError(
          context,
          message: 'Could not submit the ticket. Please try again.',
          error: error,
        );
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

class _ResolutionNoteDialog extends StatefulWidget {
  const _ResolutionNoteDialog();

  @override
  State<_ResolutionNoteDialog> createState() => _ResolutionNoteDialogState();
}

class _ResolutionNoteDialogState extends State<_ResolutionNoteDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Resolve ticket'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        decoration: const InputDecoration(labelText: 'Resolution details'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_controller.text.trim().isEmpty) return;
            Navigator.pop(context, _controller.text.trim());
          },
          child: const Text('Resolve'),
        ),
      ],
    );
  }
}

class _TicketDetailsDialogState extends ConsumerState<_TicketDetailsDialog> {
  final _message = TextEditingController();
  bool _internal = false;
  bool _sending = false;
  String? _sendError;
  XFile? _attachment;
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
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480.w,
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              widget.ticket['title']?.toString() ?? '',
              style: AppTextStyles.title,
            ),
            SizedBox(height: 8.h),
            Text(
              '${widget.ticket['category']} · ${widget.ticket['priority']} · '
              '${widget.ticket['status']}',
              style:
                  AppTextStyles.body.copyWith(color: AppColors.textSecondary),
            ),
            if (device is Map)
              Text(
                'Device: ${device['device_name']} (${device['asset_id']})',
                style:
                    AppTextStyles.body.copyWith(color: AppColors.textSecondary),
              ),
            SizedBox(height: 12.h),
            Text(widget.ticket['description']?.toString() ?? ''),
            if (widget.ticket['resolution_details'] != null) ...[
              SizedBox(height: 12.h),
              Text(
                'Resolution: ${widget.ticket['resolution_details']}',
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
            SizedBox(height: 18.h),
            Text('Updates', style: AppTextStyles.sectionTitle),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _updates,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const AppErrorState(
                    message: 'Could not load ticket updates.',
                  );
                }
                if (!snapshot.hasData) {
                  return Padding(
                    padding: EdgeInsets.all(12.r),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.data!.isEmpty) {
                  return Text(
                    'No updates yet.',
                    style: AppTextStyles.body
                        .copyWith(color: AppColors.textSecondary),
                  );
                }
                return Column(
                  children: snapshot.data!.map((update) {
                    final attachmentPath = update['attachment_url']?.toString();
                    return Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListTile(
                            title: Text(update['message']?.toString() ?? ''),
                            subtitle: Text(
                              update['is_internal'] == true
                                  ? 'Private technician note'
                                  : 'Response',
                            ),
                          ),
                          if (attachmentPath != null &&
                              attachmentPath.isNotEmpty)
                            FutureBuilder<String>(
                              future: ref
                                  .read(supportServiceProvider)
                                  .getTicketAttachmentUrl(attachmentPath),
                              builder: (context, urlSnapshot) {
                                if (urlSnapshot.hasError) {
                                  return Padding(
                                    padding: EdgeInsets.all(12.r),
                                    child: const AppErrorState(
                                      message:
                                          'Could not load this attachment.',
                                    ),
                                  );
                                }
                                if (!urlSnapshot.hasData) {
                                  return Padding(
                                    padding: EdgeInsets.all(12.r),
                                    child: CircularProgressIndicator(),
                                  );
                                }
                                return Image.network(
                                  urlSnapshot.data!,
                                  height: 180.h,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => Padding(
                                    padding: EdgeInsets.all(12.r),
                                    child: Text('Attachment unavailable'),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            SizedBox(height: 12.h),
            TextField(
              controller: _message,
              minLines: 2,
              maxLines: 4,
              onChanged: (_) {
                if (_sendError != null) setState(() => _sendError = null);
              },
              decoration: const InputDecoration(labelText: 'Add a response'),
            ),
            if (_sendError != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(top: 6.h),
                  child: Text(
                    _sendError!,
                    style: AppTextStyles.body.copyWith(color: AppColors.danger),
                  ),
                ),
              ),
            OutlinedButton.icon(
              onPressed: _sending ? null : _pickAttachment,
              icon: const Icon(Icons.attach_file_rounded),
              label: Text(
                _attachment == null ? 'Attach image' : _attachment!.name,
                overflow: TextOverflow.ellipsis,
              ),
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
              ? SizedBox(
                  width: 18.w,
                  height: 18.h,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.adminMode && _internal
                  ? 'Add private note'
                  : 'Send response'),
        ),
      ],
    );
  }

  Future<void> _pickAttachment() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 1600,
    );
    if (image != null && mounted) setState(() => _attachment = image);
  }

  Future<void> _send() async {
    final message = _message.text.trim();
    if (message.isEmpty && _attachment == null) {
      setState(() => _sendError = 'Enter a response or attach an image.');
      return;
    }
    setState(() => _sending = true);
    try {
      final service = ref.read(supportServiceProvider);
      String? attachmentPath;
      if (_attachment != null) {
        attachmentPath = await service.uploadTicketAttachment(
          ticketId: widget.ticket['id'] as String,
          employeeId: widget.ticket['employee_id'] as String,
          filePath: _attachment!.path,
          internal: _internal,
        );
      }
      await service.addTicketUpdate(
        widget.ticket['id'] as String,
        message.isEmpty ? 'Image attachment' : message,
        internal: _internal,
        attachmentUrl: attachmentPath,
      );
      _message.clear();
      _attachment = null;
      _internal = false;
      _sendError = null;
      _reload();
      if (mounted) setState(() {});
      ref.invalidate(ticketsProvider);
    } catch (error) {
      if (mounted) {
        setState(() => _sendError = null);
        AppNotifications.showError(
          context,
          message: 'Could not send your response. Please try again.',
          error: error,
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}
