import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../features/devices/services/device_service.dart';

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
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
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
        size: fallbackSize,
        color: AppColors.accentCyan,
      );
}
