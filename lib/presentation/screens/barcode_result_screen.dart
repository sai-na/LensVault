import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:lens_vault/services/barcode_service.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class BarcodeResultScreen extends StatefulWidget {
  final BarcodeResult result;

  const BarcodeResultScreen({super.key, required this.result});

  @override
  State<BarcodeResultScreen> createState() => _BarcodeResultScreenState();
}

class _BarcodeResultScreenState extends State<BarcodeResultScreen> {
  BarcodeResult get result => widget.result;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoOpenLink());
  }

  Future<void> _autoOpenLink() async {
    final uri = _getLaunchableUri();
    if (uri != null) {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        // App not installed or scheme not supported — user can still see result
      }
    }
  }

  Uri? _getLaunchableUri() {
    switch (result.type) {
      case BarcodeType.url:
        return Uri.tryParse(result.url ?? result.rawValue);
      case BarcodeType.phone:
        return Uri.tryParse('tel:${result.phone ?? result.rawValue}');
      case BarcodeType.email:
        final uri = StringBuffer('mailto:${result.email ?? result.rawValue}');
        if (result.emailSubject != null) {
          uri.write('?subject=${Uri.encodeComponent(result.emailSubject!)}');
        }
        return Uri.tryParse(uri.toString());
      case BarcodeType.sms:
        return Uri.tryParse('sms:${result.phone ?? result.rawValue}');
      default:
        // Check if rawValue itself is a launchable URI (e.g., upi://pay)
        final raw = result.rawValue;
        if (raw.contains('://')) {
          return Uri.tryParse(raw);
        }
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Result'),
        actions: [
          IconButton(
            key: const ValueKey('copy_barcode'),
            icon: const Icon(Icons.copy),
            tooltip: 'Copy',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: result.rawValue));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Copied to clipboard'),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          ),
          IconButton(
            key: const ValueKey('share_barcode'),
            icon: const Icon(Icons.share),
            tooltip: 'Share',
            onPressed: () {
              SharePlus.instance.share(
                ShareParams(text: result.rawValue),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Type badge
            Card(
              elevation: 0,
              color: theme.colorScheme.primaryContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      _iconForType(result.type),
                      size: 48,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      result.typeName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      result.formatName,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer
                            .withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Content card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Content',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.primary,
                        )),
                    const SizedBox(height: 12),
                    SelectableText(
                      result.rawValue,
                      style: theme.textTheme.bodyLarge,
                    ),
                    if (_hasExtraInfo()) ...[
                      const Divider(height: 24),
                      ..._buildExtraInfo(theme),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Action buttons
            ..._buildActions(context, theme),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  bool _hasExtraInfo() {
    return result.wifiSsid != null ||
        result.emailSubject != null ||
        result.smsMessage != null;
  }

  List<Widget> _buildExtraInfo(ThemeData theme) {
    final widgets = <Widget>[];
    if (result.wifiSsid != null) {
      widgets.add(_infoRow(theme, 'Network', result.wifiSsid!));
      if (result.wifiPassword != null) {
        widgets.add(_infoRow(theme, 'Password', result.wifiPassword!));
      }
      if (result.wifiEncryption != null) {
        widgets.add(_infoRow(theme, 'Security', result.wifiEncryption!));
      }
    }
    if (result.emailSubject != null) {
      widgets.add(_infoRow(theme, 'Subject', result.emailSubject!));
    }
    if (result.emailBody != null) {
      widgets.add(_infoRow(theme, 'Body', result.emailBody!));
    }
    if (result.smsMessage != null) {
      widgets.add(_infoRow(theme, 'Message', result.smsMessage!));
    }
    return widgets;
  }

  Widget _infoRow(ThemeData theme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                )),
          ),
          Expanded(
            child: SelectableText(value, style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildActions(BuildContext context, ThemeData theme) {
    final actions = <Widget>[];

    switch (result.type) {
      case BarcodeType.url:
        actions.add(_actionButton(
          context,
          icon: Icons.open_in_browser,
          label: 'Open URL',
          onPressed: () => _launchUrl(context, result.url ?? result.rawValue),
        ));
      case BarcodeType.phone:
        actions.add(_actionButton(
          context,
          icon: Icons.phone,
          label: 'Call ${result.phone ?? result.rawValue}',
          onPressed: () =>
              _launchUrl(context, 'tel:${result.phone ?? result.rawValue}'),
        ));
      case BarcodeType.email:
        final uri = StringBuffer('mailto:${result.email ?? result.rawValue}');
        if (result.emailSubject != null) {
          uri.write('?subject=${Uri.encodeComponent(result.emailSubject!)}');
        }
        actions.add(_actionButton(
          context,
          icon: Icons.email,
          label: 'Send Email',
          onPressed: () => _launchUrl(context, uri.toString()),
        ));
      case BarcodeType.sms:
        actions.add(_actionButton(
          context,
          icon: Icons.sms,
          label: 'Send SMS',
          onPressed: () =>
              _launchUrl(context, 'sms:${result.phone ?? result.rawValue}'),
        ));
      case BarcodeType.wifi:
        actions.add(_actionButton(
          context,
          icon: Icons.wifi,
          label: 'Copy Wi-Fi Password',
          onPressed: () async {
            if (result.wifiPassword != null) {
              await Clipboard.setData(ClipboardData(text: result.wifiPassword!));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Copied to clipboard'),
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          },
        ));
      default:
        break;
    }

    // Always show copy action
    actions.add(_actionButton(
      context,
      icon: Icons.copy,
      label: 'Copy to Clipboard',
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: result.rawValue));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Copied to clipboard'),
            duration: const Duration(seconds: 2),
          ),
        );
      },
    ));

    return actions;
  }

  Widget _actionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label),
        ),
      ),
    );
  }

  Future<void> _launchUrl(BuildContext context, String urlString) async {
    final uri = Uri.tryParse(urlString);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open link')),
        );
      }
    }
  }

  IconData _iconForType(BarcodeType type) {
    switch (type) {
      case BarcodeType.url:
        return Icons.link;
      case BarcodeType.phone:
        return Icons.phone;
      case BarcodeType.email:
        return Icons.email;
      case BarcodeType.sms:
        return Icons.sms;
      case BarcodeType.wifi:
        return Icons.wifi;
      case BarcodeType.contactInfo:
        return Icons.contact_page;
      case BarcodeType.calendarEvent:
        return Icons.event;
      case BarcodeType.geoCoordinates:
        return Icons.location_on;
      case BarcodeType.product:
        return Icons.shopping_cart;
      case BarcodeType.isbn:
        return Icons.book;
      default:
        return Icons.qr_code;
    }
  }
}
