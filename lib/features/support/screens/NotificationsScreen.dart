import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/SupabaseService.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../providers/SupportProviders.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  void _subscribe() {
    final userId = SupabaseService.currentUser?.id;
    if (userId == null) return;
    _channel = SupabaseService.client
        .channel('inventra-notifications-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          callback: (_) {
            if (mounted) ref.invalidate(notificationsProvider);
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    final channel = _channel;
    if (channel != null) {
      unawaited(SupabaseService.client.removeChannel(channel));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notifications = ref.watch(notificationsProvider);
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(title: const Text('Notifications')),
      body: notifications.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: Padding(
            padding: EdgeInsets.all(24.r),
            child: const AppErrorState(
              message:
                  'Could not load notifications. Pull down to refresh and retry.',
            ),
          ),
        ),
        data: (items) => items.isEmpty
            ? Center(
                child: Text(
                  'You have no notifications.',
                  style: AppTextStyles.body
                      .copyWith(color: AppColors.textSecondary),
                ),
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(notificationsProvider),
                child: ListView.builder(
                  padding: EdgeInsets.all(16.r),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final notification = items[index];
                    final createdAt = DateTime.tryParse(
                        notification['created_at']?.toString() ?? '');
                    final date = createdAt == null
                        ? ''
                        : DateFormat.yMMMd()
                            .add_jm()
                            .format(createdAt.toLocal());
                    return Card(
                      margin: EdgeInsets.only(bottom: 12.h),
                      child: ListTile(
                        leading: Icon(
                          notification['is_read'] == true
                              ? Icons.notifications_none_rounded
                              : Icons.notifications_active_outlined,
                          color: notification['is_read'] == true
                              ? AppColors.textSecondary
                              : AppColors.accentCyan,
                        ),
                        title: Text(
                          notification['title']?.toString() ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.title,
                        ),
                        subtitle: Text(
                          '${notification['message'] ?? ''}\n$date',
                        ),
                        isThreeLine: true,
                        onTap: () => _openNotification(notification),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }

  Future<void> _openNotification(Map<String, dynamic> notification) async {
    if (notification['is_read'] != true) {
      try {
        await ref
            .read(supportServiceProvider)
            .markNotificationRead(notification['id'] as String);
        ref.invalidate(notificationsProvider);
      } catch (error) {
        AppNotifications.showError(
          context,
          message: 'Could not update the notification. Please try again.',
          error: error,
        );
        return;
      }
    }

    if (!mounted) return;
    final type = notification['type']?.toString();
    final isAdmin = SupabaseService.currentRole == 'admin';
    if (isAdmin &&
        (type == 'maintenance_request_created' ||
            type == 'maintenance_request_status')) {
      context.push('/admin/requests?tab=maintenance');
    } else if (isAdmin &&
        (type == 'device_request_created' || type == 'device_request_status')) {
      context.push('/admin/requests?tab=devices');
    } else if (type == 'ticket_created' ||
        type == 'ticket_status' ||
        type == 'ticket_response') {
      context.push(isAdmin ? '/admin/tickets' : '/employee/tickets');
    } else if (type == 'device_assigned' && !isAdmin) {
      context.push('/employee/devices');
    } else if (!isAdmin &&
        (type == 'device_request_status' ||
            type == 'maintenance_request_status')) {
      context.push('/employee/requests');
    }
  }
}
