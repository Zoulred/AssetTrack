import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../../shared/models/Device.dart';
import '../../dashboard/screens/DashboardScreen.dart';
import 'DeviceListScreen.dart';

final recentlyDeletedProvider = FutureProvider<List<Device>>((ref) async {
  return ref.watch(deviceServiceProvider).getRecentlyDeleted();
});

class RecentlyDeletedScreen extends ConsumerWidget {
  const RecentlyDeletedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deletedAsync = ref.watch(recentlyDeletedProvider);
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(title: const Text('Recently Deleted')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(recentlyDeletedProvider),
        child: deletedAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(
            child: Padding(
              padding: EdgeInsets.all(24.r),
              child: AppErrorState(
                message:
                    'Could not load recently deleted devices. Pull down to retry.',
              ),
            ),
          ),
          data: (devices) => devices.isEmpty
              ? ListView(
                  children: [
                    SizedBox(height: 180.h),
                    Icon(Icons.delete_outline_rounded,
                        size: 56.r, color: AppColors.textSecondary),
                    SizedBox(height: 12.h),
                    Center(
                      child: Text('No recently deleted devices',
                          style: TextStyle(color: AppColors.textSecondary)),
                    ),
                  ],
                )
              : ListView(
                  padding: EdgeInsets.all(16.w),
                  children: [
                    Padding(
                      padding: EdgeInsets.only(bottom: 12.h),
                      child: Text(
                        'Deleted devices are permanently removed after 3 days.',
                        style: AppTextStyles.body
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ),
                    ...devices.map((device) => _deletedDeviceCard(
                          context,
                          ref,
                          device,
                        )),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _deletedDeviceCard(
      BuildContext context, WidgetRef ref, Device device) {
    final deletedAt = device.deletedAt;
    final purgeAt = deletedAt?.add(const Duration(days: 3));
    final remaining = purgeAt?.difference(DateTime.now());
    final remainingText = remaining == null || remaining.isNegative
        ? 'Permanent deletion is pending'
        : remaining.inDays > 0
            ? 'Permanently deleted in ${remaining.inDays} days'
            : remaining.inHours > 0
                ? 'Permanently deleted in ${remaining.inHours} hours'
                : 'Permanently deleted in ${remaining.inMinutes} minutes';

    return Card(
      margin: EdgeInsets.only(bottom: 10.h),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24.r,
              backgroundColor: const Color(0x33FF5252),
              child: Icon(Icons.devices_rounded,
                  color: AppColors.danger, size: 24.r),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(device.deviceName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title),
                  Text(device.assetId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.accentCyan)),
                  Text(
                    'Deleted ${deletedAt == null ? 'recently' : DateFormat.yMMMd().add_jm().format(deletedAt.toLocal())}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary),
                  ),
                  Text(
                    remainingText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            SizedBox(width: 4.w),
            TextButton(
              onPressed: () => _restore(context, ref, device),
              child: const Text('Restore'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _restore(
      BuildContext context, WidgetRef ref, Device device) async {
    try {
      await ref.read(deviceServiceProvider).restore(device.id);
      ref.invalidate(recentlyDeletedProvider);
      ref.invalidate(deviceListProvider);
      ref.invalidate(statsProvider);
      ref.invalidate(recentDevicesProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${device.deviceName}" restored')),
        );
      }
    } catch (error) {
      AppNotifications.showError(
        context,
        message: 'Could not restore the device. Please try again.',
        error: error,
      );
    }
  }
}
