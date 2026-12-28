import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/device.dart';
import '../../dashboard/screens/dashboard_screen.dart';

/// Looks up a device by QR / asset code. Never throws — returns null on failure.
final scanLookupProvider =
    FutureProvider.family<Device?, String>((ref, code) async {
  try {
    return await ref.watch(deviceServiceProvider).getByAssetOrQr(code);
  } catch (_) {
    return null;
  }
});

class ScanResultScreen extends ConsumerWidget {
  final String code;
  const ScanResultScreen({super.key, required this.code});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(scanLookupProvider(code));

    return Scaffold(
      backgroundColor: AppColors.primaryBg,
      appBar: AppBar(
        title: const Text('Scan Result'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: async.when(
        loading: () => const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(
                'Checking device records...',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        error: (_, __) => _QrContentView(code: code),
        data: (device) => device == null
            ? _QrContentView(code: code)
            : _DeviceFoundView(device: device),
      ),
    );
  }
}

// ============================================================
// DEVICE FOUND VIEW
// ============================================================

class _DeviceFoundView extends StatelessWidget {
  final Device device;
  const _DeviceFoundView({required this.device});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 20),
        const Center(
          child: Icon(
            Icons.check_circle_rounded,
            color: AppColors.success,
            size: 80,
          ),
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text(
            'Device Found',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Container(
          height: 160,
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: device.imageUrl != null
              ? Image.network(
                  device.imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.devices_rounded,
                    size: 64,
                    color: AppColors.accentCyan,
                  ),
                )
              : const Icon(
                  Icons.devices_rounded,
                  size: 64,
                  color: AppColors.accentCyan,
                ),
        ),
        const SizedBox(height: 16),
        Text(
          device.deviceName,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          device.assetId,
          style: const TextStyle(
            color: AppColors.accentCyan,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 20),
        _DetailRow(label: 'Category', value: device.category),
        _DetailRow(label: 'Brand', value: device.brand),
        _DetailRow(label: 'Model', value: device.model),
        _DetailRow(label: 'Status', value: device.status),
        _DetailRow(label: 'Location', value: device.location),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: () => context.pushReplacement('/device/${device.id}'),
          icon: const Icon(Icons.info_rounded),
          label: const Text('View Device Details'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => context.pushReplacement('/scan'),
          icon: const Icon(Icons.qr_code_scanner_rounded),
          label: const Text('Scan Again'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
            side: const BorderSide(color: AppColors.accentCyan),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            foregroundColor: AppColors.accentCyan,
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String? value;
  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              (value == null || value!.isEmpty) ? '-' : value!,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// QR CONTENT VIEW — OFFLINE PARSER
// ============================================================

class _QrContentView extends StatelessWidget {
  final String code;
  const _QrContentView({required this.code});

  @override
  Widget build(BuildContext context) {
    final parsed = QrContent.parse(code);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 12),
        Center(
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.accentCyan),
            ),
            child: Icon(
              parsed.icon,
              color: AppColors.accentCyan,
              size: 44,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            parsed.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            parsed.subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(height: 24),
        ...parsed.buildDetails(context),
        const SizedBox(height: 24),
        _RawContentCard(code: code),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: () => context.pushReplacement('/scan'),
          icon: const Icon(Icons.qr_code_scanner_rounded),
          label: const Text('Scan Again'),
        ),
      ],
    );
  }
}

class _RawContentCard extends StatelessWidget {
  final String code;
  const _RawContentCard({required this.code});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'RAW CONTENT',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: code));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Copied to clipboard'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(6),
                child: const Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.copy_rounded,
                        size: 14,
                        color: AppColors.accentCyan,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Copy',
                        style: TextStyle(
                          color: AppColors.accentCyan,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            code,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontFamily: 'monospace',
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// QR CONTENT PARSER — supports URL, WiFi, vCard, email, phone, SMS, geo, text
// ============================================================

class QrContent {
  final QrContentType type;
  final String raw;
  final Map<String, String> fields;

  QrContent._(this.type, this.raw, this.fields);

  factory QrContent.parse(String raw) {
    final trimmed = raw.trim();
    final lower = trimmed.toLowerCase();

    // --- URL ---
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return QrContent._(
        QrContentType.url,
        trimmed,
        {'url': trimmed},
      );
    }

    // --- WiFi ---
    if (trimmed.toUpperCase().startsWith('WIFI:')) {
      return QrContent._(
        QrContentType.wifi,
        trimmed,
        _parseWifi(trimmed),
      );
    }

    // --- vCard ---
    if (trimmed.toUpperCase().startsWith('BEGIN:VCARD')) {
      return QrContent._(
        QrContentType.vcard,
        trimmed,
        _parseVCard(trimmed),
      );
    }

    // --- Email (mailto:) ---
    if (lower.startsWith('mailto:')) {
      return QrContent._(
        QrContentType.email,
        trimmed,
        {'email': trimmed.substring(7)},
      );
    }

    // --- Phone (tel:) ---
    if (lower.startsWith('tel:')) {
      return QrContent._(
        QrContentType.phone,
        trimmed,
        {'phone': trimmed.substring(4)},
      );
    }

    // --- SMS (smsto: or SMSTO:) ---
    if (lower.startsWith('smsto:') || lower.startsWith('sms:')) {
      final body = trimmed.substring(trimmed.indexOf(':') + 1);
      final parts = body.split(':');
      return QrContent._(
        QrContentType.sms,
        trimmed,
        {
          'phone': parts.isNotEmpty ? parts[0] : '',
          'message': parts.length > 1 ? parts.sublist(1).join(':') : '',
        },
      );
    }

    // --- Geo (geo:lat,lng) ---
    if (lower.startsWith('geo:')) {
      final body = trimmed.substring(4);
      final parts = body.split(',');
      return QrContent._(
        QrContentType.geo,
        trimmed,
        {
          'lat': parts.isNotEmpty ? parts[0] : '',
          'lng': parts.length > 1 ? parts[1].split('?').first : '',
        },
      );
    }

    // --- MECARD ---
    if (trimmed.toUpperCase().startsWith('MECARD:')) {
      return QrContent._(
        QrContentType.vcard,
        trimmed,
        _parseMeCard(trimmed),
      );
    }

    // --- Plain text ---
    return QrContent._(
      QrContentType.text,
      trimmed,
      {'text': trimmed},
    );
  }

  static Map<String, String> _parseWifi(String s) {
    final body = s.substring(5);
    final map = <String, String>{};
    for (final part in body.split(';')) {
      final idx = part.indexOf(':');
      if (idx <= 0) continue;
      final key = part.substring(0, idx).trim();
      final value = part.substring(idx + 1).trim();
      map[key.toUpperCase()] = value;
    }
    return map;
  }

  static Map<String, String> _parseVCard(String s) {
    final map = <String, String>{};
    for (final line in s.split(RegExp(r'\r?\n'))) {
      final idx = line.indexOf(':');
      if (idx <= 0) continue;
      final key = line.substring(0, idx).trim().toUpperCase();
      final value = line.substring(idx + 1).trim();

      if (key.startsWith('FN')) {
        map['name'] = value;
      } else if (key.startsWith('N') && !map.containsKey('name')) {
        map['name'] = value.replaceAll(';', ' ').trim();
      } else if (key.startsWith('TEL')) {
        map['phone'] = value;
      } else if (key.startsWith('EMAIL')) {
        map['email'] = value;
      } else if (key.startsWith('ORG')) {
        map['org'] = value;
      } else if (key.startsWith('TITLE')) {
        map['title'] = value;
      } else if (key.startsWith('URL')) {
        map['url'] = value;
      } else if (key.startsWith('ADR')) {
        map['address'] = value.replaceAll(';', ' ').trim();
      }
    }
    return map;
  }

  static Map<String, String> _parseMeCard(String s) {
    final body = s.substring(7);
    final map = <String, String>{};
    for (final part in body.split(';')) {
      final idx = part.indexOf(':');
      if (idx <= 0) continue;
      final key = part.substring(0, idx).trim().toUpperCase();
      final value = part.substring(idx + 1).trim();
      switch (key) {
        case 'N':
          map['name'] = value;
          break;
        case 'TEL':
          map['phone'] = value;
          break;
        case 'EMAIL':
          map['email'] = value;
          break;
        case 'URL':
          map['url'] = value;
          break;
        case 'ADR':
          map['address'] = value;
          break;
      }
    }
    return map;
  }

  // --- Presentation helpers ---

  QrContentType get _t => type;

  IconData get icon {
    switch (_t) {
      case QrContentType.url:
        return Icons.link_rounded;
      case QrContentType.wifi:
        return Icons.wifi_rounded;
      case QrContentType.vcard:
        return Icons.contact_page_rounded;
      case QrContentType.email:
        return Icons.email_rounded;
      case QrContentType.phone:
        return Icons.phone_rounded;
      case QrContentType.sms:
        return Icons.sms_rounded;
      case QrContentType.geo:
        return Icons.location_on_rounded;
      case QrContentType.text:
        return Icons.notes_rounded;
    }
  }

  String get title {
    switch (_t) {
      case QrContentType.url:
        return 'Website Link';
      case QrContentType.wifi:
        return 'WiFi Network';
      case QrContentType.vcard:
        return 'Contact Card';
      case QrContentType.email:
        return 'Email Address';
      case QrContentType.phone:
        return 'Phone Number';
      case QrContentType.sms:
        return 'Text Message';
      case QrContentType.geo:
        return 'Location';
      case QrContentType.text:
        return 'Plain Text';
    }
  }

  String get subtitle {
    switch (_t) {
      case QrContentType.url:
        return 'Scan this QR to open a website.';
      case QrContentType.wifi:
        return 'Join this network using the credentials below.';
      case QrContentType.vcard:
        return 'Contact information was found.';
      case QrContentType.email:
        return 'Send an email to this address.';
      case QrContentType.phone:
        return 'Call this number.';
      case QrContentType.sms:
        return 'Send an SMS to this number.';
      case QrContentType.geo:
        return 'This QR points to a geographic location.';
      case QrContentType.text:
        return 'This QR contains plain text.';
    }
  }

  List<Widget> buildDetails(BuildContext context) {
    final widgets = <Widget>[];

    void addCard(String label, String value, {bool copyable = true}) {
      widgets.add(
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      value,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (copyable)
                IconButton(
                  tooltip: 'Copy',
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: AppColors.accentCyan,
                  ),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: value));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Copied'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      );
    }

    switch (_t) {
      case QrContentType.url:
        addCard('Link', fields['url'] ?? raw);
        widgets.add(
          ElevatedButton.icon(
            onPressed: () => _launchUrl(context, fields['url'] ?? raw),
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('Open Link'),
          ),
        );
        break;

      case QrContentType.wifi:
        if (fields['S'] != null) addCard('Network (SSID)', fields['S']!);
        if (fields['P'] != null) addCard('Password', fields['P']!);
        if (fields['T'] != null) addCard('Security', fields['T']!);
        if (fields['H'] != null) addCard('Hidden', fields['H']!);
        break;

      case QrContentType.vcard:
        if (fields['name'] != null) addCard('Name', fields['name']!);
        if (fields['org'] != null) addCard('Organization', fields['org']!);
        if (fields['title'] != null) addCard('Title', fields['title']!);
        if (fields['phone'] != null) addCard('Phone', fields['phone']!);
        if (fields['email'] != null) addCard('Email', fields['email']!);
        if (fields['address'] != null) addCard('Address', fields['address']!);
        if (fields['url'] != null) addCard('Website', fields['url']!);
        break;

      case QrContentType.email:
        addCard('Email', fields['email'] ?? '');
        break;

      case QrContentType.phone:
        addCard('Phone', fields['phone'] ?? '');
        break;

      case QrContentType.sms:
        addCard('Phone', fields['phone'] ?? '');
        addCard('Message', fields['message'] ?? '');
        break;

      case QrContentType.geo:
        addCard('Latitude', fields['lat'] ?? '');
        addCard('Longitude', fields['lng'] ?? '');
        break;

      case QrContentType.text:
        addCard('Text', fields['text'] ?? raw);
        break;
    }

    return widgets;
  }

  Future<void> _launchUrl(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid link')),
      );
      return;
    }
    try {
      final ok = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open link')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open link')),
        );
      }
    }
  }
}

enum QrContentType { url, wifi, vcard, email, phone, sms, geo, text }
