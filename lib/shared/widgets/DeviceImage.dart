import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../core/theme/AppTheme.dart';
import '../../features/devices/services/DeviceService.dart';

final deviceImageProvider =
    FutureProvider.family<Uint8List?, String>((ref, imagePath) {
  return DeviceService().downloadImage(imagePath);
});

class DeviceImage extends ConsumerWidget {
  const DeviceImage({
    super.key,
    required this.imagePath,
    this.fit = BoxFit.cover,
    this.fallbackSize = 32,
  });

  final String imagePath;
  final BoxFit fit;
  final double fallbackSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final image = ref.watch(deviceImageProvider(imagePath));
    return image.when(
      loading: () => const Center(
        child: SizedBox(
          width: 20.w,
          height: 20.h,
          child: CircularProgressIndicator(strokeWidth: 2.r),
        ),
      ),
      error: (_, __) => _fallback(),
      data: (bytes) => bytes == null
          ? _fallback()
          : Image.memory(bytes,
              fit: fit, errorBuilder: (_, __, ___) => _fallback()),
    );
  }

  Widget _fallback() => Icon(
        Icons.devices_rounded,
        size: fallbackSize.r,
        color: AppColors.accentCyan,
      );
}
