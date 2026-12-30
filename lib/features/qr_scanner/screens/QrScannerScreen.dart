import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../core/theme/AppTheme.dart';
import '../../../core/widgets/AppNotifications.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  bool _handled = false;
  Timer? _cooldown;
  String? _cameraError;

  @override
  void dispose() {
    _cooldown?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;

    for (final b in capture.barcodes) {
      final code = b.rawValue;
      if (code == null || code.trim().isEmpty) continue;

      _handled = true;
      _controller.stop();

      // Guard: if navigation fails, reset so user can try again.
      try {
        if (!mounted) return;
        context.push(
          '/scan-result?code=${Uri.encodeComponent(code.trim())}',
        );
      } catch (error) {
        _resetScanner();
        AppNotifications.showError(
          context,
          message: 'Could not open the scan result. Please try again.',
          error: error,
        );
        return;
      }

      // Safety cooldown — ensures scanner re-enables if user returns.
      _cooldown?.cancel();
      _cooldown = Timer(const Duration(seconds: 3), () {
        if (mounted) _resetScanner();
      });
      return;
    }
  }

  void _resetScanner() {
    if (!mounted) return;
    _handled = false;
    _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Scan QR Code'),
        actions: [
          ValueListenableBuilder(
            valueListenable: _controller,
            builder: (_, state, __) {
              final isOn = state.torchState == TorchState.on;
              final available = state.torchState != TorchState.unavailable;
              return IconButton(
                tooltip: isOn ? 'Turn off flash' : 'Turn on flash',
                icon: Icon(
                  isOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                  color: available ? AppColors.accentCyan : Colors.white24,
                ),
                onPressed: available ? () => _controller.toggleTorch() : null,
              );
            },
          ),
          ValueListenableBuilder(
            valueListenable: _controller,
            builder: (_, state, __) => IconButton(
              tooltip: 'Switch camera',
              icon: const Icon(Icons.cameraswitch_rounded,
                  color: AppColors.accentCyan),
              onPressed: () => _controller.switchCamera(),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final frameSize = math.min(
            250.w,
            math.min(
              constraints.maxWidth * 0.78,
              constraints.maxHeight * 0.32,
            ),
          );
          final hintBottom = constraints.maxHeight < 420.h ? 12.h : 56.h;
          return Stack(
            fit: StackFit.expand,
            children: [
              // Camera preview
              MobileScanner(
                controller: _controller,
                onDetect: _onDetect,
                errorBuilder: (context, error, child) {
                  _cameraError ??= _describeError(error);
                  return _permissionOrErrorView(error);
                },
              ),

              // Dim overlay with cutout frame
              IgnorePointer(
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    Colors.black.withOpacity(0.55),
                    BlendMode.srcOut,
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
                        decoration: const BoxDecoration(
                          color: Colors.black,
                          backgroundBlendMode: BlendMode.dstOut,
                        ),
                      ),
                      Center(
                        child: Container(
                          width: frameSize,
                          height: frameSize,
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Accent frame
              Center(
                child: Container(
                  width: frameSize,
                  height: frameSize,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: AppColors.accentCyan,
                      width: 3.w,
                    ),
                    borderRadius: BorderRadius.circular(16.r),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.accentCyan.withOpacity(0.25),
                        blurRadius: 16.r,
                        spreadRadius: 1.r,
                      ),
                    ],
                  ),
                ),
              ),

              // Corner brackets
              Center(
                child: SizedBox(
                  width: frameSize,
                  height: frameSize,
                  child: CustomPaint(
                    painter: _CornerBracketPainter(
                      color: AppColors.accentCyan,
                    ),
                  ),
                ),
              ),

              // Hint
              Positioned(
                bottom: hintBottom,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    Icon(
                      Icons.qr_code_scanner_rounded,
                      color: AppColors.accentCyan,
                      size: 40.sp,
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      'Align QR code within the frame',
                      style: TextStyle(color: Colors.white, fontSize: 14.sp),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      'It scans automatically — no need to press anything',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 12.sp,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _permissionOrErrorView(MobileScannerException error) {
    final isPermission =
        error.errorCode == MobileScannerErrorCode.permissionDenied;

    return Container(
      color: Colors.black,
      padding: EdgeInsets.all(24.w),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isPermission
                    ? Icons.camera_alt_outlined
                    : Icons.error_outline_rounded,
                color: AppColors.accentCyan,
                size: 72.sp,
              ),
              SizedBox(height: 16.h),
              Text(
                isPermission ? 'Camera permission required' : 'Camera error',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                isPermission
                    ? 'Please allow camera access in your device settings to scan QR codes.'
                    : _describeError(error),
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13.sp),
              ),
              SizedBox(height: 24.h),
              ElevatedButton.icon(
                onPressed: () async {
                  if (isPermission) {
                    // Opens app settings on most platforms.
                    await _controller.start();
                  }
                  setState(() => _cameraError = null);
                },
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try Again'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _describeError(MobileScannerException e) {
    switch (e.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return 'Camera permission was denied.';
      case MobileScannerErrorCode.controllerUninitialized:
        return 'Camera not ready. Please restart the scanner.';
      case MobileScannerErrorCode.unsupported:
        return 'Camera scanning is not supported on this device.';
      default:
        return e.errorDetails?.message ?? 'Unknown camera error.';
    }
  }
}

class _CornerBracketPainter extends CustomPainter {
  final Color color;
  _CornerBracketPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 4.r
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final len = 26.r;
    final w = size.width;
    final h = size.height;

    // Top-left
    canvas.drawLine(Offset(0, len), Offset.zero, p);
    canvas.drawLine(Offset.zero, Offset(len, 0), p);

    // Top-right
    canvas.drawLine(Offset(w - len, 0), Offset(w, 0), p);
    canvas.drawLine(Offset(w, 0), Offset(w, len), p);

    // Bottom-left
    canvas.drawLine(Offset(0, h - len), Offset(0, h), p);
    canvas.drawLine(Offset(0, h), Offset(len, h), p);

    // Bottom-right
    canvas.drawLine(Offset(w - len, h), Offset(w, h), p);
    canvas.drawLine(Offset(w, h), Offset(w, h - len), p);
  }

  @override
  bool shouldRepaint(covariant _CornerBracketPainter old) => old.color != color;
}
