import 'package:flutter_test/flutter_test.dart';
import 'package:it_assettrack/features/devices/services/device_qr_code.dart';

void main() {
  group('DeviceQrCode', () {
    test('extracts the code from a scanned URL path', () {
      expect(
        DeviceQrCode.lookupValue('HTTP://SCN.BY/9T9AB0HTW8J2'),
        '9T9AB0HTW8J2',
      );
    });

    test('prefers a device code in a URL query parameter', () {
      expect(
        DeviceQrCode.lookupValue('https://example.test/scan?code=IT-2026-0001'),
        'IT-2026-0001',
      );
    });

    test('preserves plain asset IDs and recognizes only UUIDs as IDs', () {
      expect(DeviceQrCode.lookupValue(' IT-2026-0001 '), 'IT-2026-0001');
      expect(DeviceQrCode.isUuid('IT-2026-0001'), isFalse);
      expect(
        DeviceQrCode.isUuid('123e4567-e89b-12d3-a456-426614174000'),
        isTrue,
      );
    });
  });
}
