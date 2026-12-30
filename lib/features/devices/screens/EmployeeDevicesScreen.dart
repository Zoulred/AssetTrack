import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';
import '../../support/providers/SupportProviders.dart';

class EmployeeDevicesScreen extends ConsumerWidget {
  const EmployeeDevicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devices = ref.watch(assignedDevicesProvider);
    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(
        title: const Text('My Devices'),
        actions: [
          IconButton(
            tooltip: 'Scan a device QR code',
            onPressed: () => context.push('/scan'),
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
        ],
      ),
      body: devices.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: Padding(
            padding: EdgeInsets.all(24.r),
            child: AppErrorState(
              message:
                  'Could not load your assigned devices. Pull down to refresh.',
            ),
          ),
        ),
        data: (items) => items.isEmpty
            ? Center(
                child: Padding(
                  padding: EdgeInsets.all(24.r),
                  child: Text(
                    'No devices are assigned to your account.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ),
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(assignedDevicesProvider),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 900.w),
                    child: ListView.builder(
                      padding: EdgeInsets.all(16.w),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final device = items[index];
                        return Card(
                          margin: EdgeInsets.only(bottom: 10.h),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16.r),
                            onTap: () => context.push('/device/${device.id}'),
                            child: Padding(
                              padding: EdgeInsets.all(14.r),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 24.r,
                                    child:
                                        Icon(Icons.devices_rounded, size: 24.r),
                                  ),
                                  SizedBox(width: 12.w),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(device.deviceName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.title),
                                        Text(device.assetId,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.caption
                                                .copyWith(
                                                    color:
                                                        AppColors.accentCyan)),
                                        Text(
                                          '${device.brand ?? ''} ${device.model ?? ''}'
                                              .trim(),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.caption.copyWith(
                                              color: AppColors.textSecondary),
                                        ),
                                        Text(
                                          '${device.condition ?? 'Condition not recorded'} · '
                                          '${device.status ?? 'Status not recorded'}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.caption.copyWith(
                                              color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 4.w),
                                  Icon(Icons.chevron_right_rounded, size: 24.r),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
