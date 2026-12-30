import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/SupabaseService.dart';
import '../../../core/theme/AppTheme.dart';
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
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Could not load notifications: $error',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ),
        data: (items) => items.isEmpty
            ? Center(
                child: Text('You have no notifications.',
                    style: TextStyle(color: AppColors.textSecondary)),
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(notificationsProvider),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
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
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        leading: Icon(
                          notification['is_read'] == true
                              ? Icons.notifications_none_rounded
                              : Icons.notifications_active_outlined,
                          color: notification['is_read'] == true
                              ? AppColors.textSecondary
                              : AppColors.accentCyan,
                        ),
                        title: Text(notification['title']?.toString() ?? ''),
                        subtitle: Text(
                          '${notification['message'] ?? ''}\n$date',
                        ),
                        isThreeLine: true,
                        onTap: notification['is_read'] == true
                            ? null
                            : () => _markRead(
                                  notification['id'] as String,
                                ),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }

  Future<void> _markRead(String id) async {
    try {
      await ref.read(supportServiceProvider).markNotificationRead(id);
      ref.invalidate(notificationsProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not update notification: $error'),
          backgroundColor: AppColors.danger,
        ));
      }
    }
  }
}
