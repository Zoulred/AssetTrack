import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../providers/support_providers.dart';

class ActivityLogsScreen extends ConsumerWidget {
  const ActivityLogsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(activityLogsProvider);
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(title: const Text('Activity Logs')),
      body: logs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Could not load activity logs: $error',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ),
        data: (items) => items.isEmpty
            ? Center(
                child: Text('No activity has been recorded.',
                    style: TextStyle(color: AppColors.textSecondary)),
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(activityLogsProvider),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final log = items[index];
                    final createdAt =
                        DateTime.tryParse(log['created_at']?.toString() ?? '');
                    final date = createdAt == null
                        ? ''
                        : DateFormat.yMMMd()
                            .add_jm()
                            .format(createdAt.toLocal());
                    final profile = log['profile'];
                    final actor = profile is Map
                        ? profile['full_name']?.toString() ?? 'Former user'
                        : 'System';
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.history_rounded),
                        title: Text(log['description']?.toString() ?? ''),
                        subtitle: Text(
                          '$actor · ${log['entity_type']} · ${log['action']}\n$date',
                        ),
                        isThreeLine: true,
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
