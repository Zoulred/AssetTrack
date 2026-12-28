class DeviceQrCode {
  static String lookupValue(String input) {
    final value = input.trim();
    final uri = Uri.tryParse(value);
    if (uri != null && (uri.hasScheme || uri.hasAuthority)) {
      for (final key in ['asset_id', 'assetId', 'code', 'id']) {
        final queryValue = uri.queryParameters[key]?.trim();
        if (queryValue != null && queryValue.isNotEmpty) return queryValue;
      }
      final segments = uri.pathSegments.where((segment) => segment.isNotEmpty);
      if (segments.isNotEmpty) return segments.last.trim();
    }
    return value;
  }

  static bool isUuid(String value) => RegExp(
        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
      ).hasMatch(value);
}
