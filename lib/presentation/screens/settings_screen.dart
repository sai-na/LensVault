import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/presentation/providers/settings_provider.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.read(settingsServiceProvider);

    final themeMode = ref.watch(themeModeProvider);
    final vibrationEnabled = ref.watch(vibrationEnabledProvider);
    final pdfMargin = ref.watch(pdfMarginProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        children: [
          // --- Appearance ---
          _SectionHeader(title: 'Appearance', theme: theme),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Theme'),
            subtitle: Text(_themeModeLabel(themeMode)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showThemePicker(context, ref, settings, themeMode),
          ),

          const Divider(),

          // --- Scanner ---
          _SectionHeader(title: 'Scanner', theme: theme),
          SwitchListTile(
            secondary: const Icon(Icons.vibration),
            title: const Text('Vibration feedback'),
            subtitle: const Text('Vibrate on scan complete'),
            value: vibrationEnabled,
            onChanged: (v) {
              ref.read(vibrationEnabledProvider.notifier).state = v;
              settings.setVibrationEnabled(v);
            },
          ),

          const Divider(),

          // --- Export ---
          _SectionHeader(title: 'Export', theme: theme),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: const Text('PDF margin'),
            subtitle: Text(_pdfMarginLabel(pdfMargin)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showPdfMarginPicker(context, ref, settings, pdfMargin),
          ),

          const Divider(),

          // --- About & Support ---
          _SectionHeader(title: 'About & Support', theme: theme),
          ListTile(
            leading: const Icon(Icons.star_outline),
            title: const Text('Rate app'),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => _launchUrl(
              'https://play.google.com/store/apps/details?id=com.lensvault.lens_vault',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.bug_report_outlined),
            title: const Text('Report bug'),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => _launchUrl(
              'mailto:lensvault.app@gmail.com?subject=Bug%20Report',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.mail_outline),
            title: const Text('Contact'),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => _launchUrl('mailto:lensvault.app@gmail.com'),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Privacy policy'),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => _launchUrl(
              'https://lensvault.app/privacy',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About'),
            onTap: () => _showAboutInfo(context),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  String _themeModeLabel(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
      _ => 'System default',
    };
  }

  String _pdfMarginLabel(int margin) {
    return switch (margin) {
      12 => 'Small',
      40 => 'Large',
      _ => 'Normal',
    };
  }

  void _showThemePicker(
    BuildContext context,
    WidgetRef ref,
    dynamic settings,
    ThemeMode current,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Theme'),
        children: [
          RadioGroup<ThemeMode>(
            groupValue: current,
            onChanged: (ThemeMode? v) {
              if (v == null) return;
              ref.read(themeModeProvider.notifier).state = v;
              settings.setThemeMode(v);
              Navigator.pop(ctx);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final mode in ThemeMode.values)
                  RadioListTile<ThemeMode>(
                    title: Text(_themeModeLabel(mode)),
                    value: mode,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showPdfMarginPicker(
    BuildContext context,
    WidgetRef ref,
    dynamic settings,
    int current,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('PDF Margin'),
        children: [
          RadioGroup<int>(
            groupValue: current,
            onChanged: (int? v) {
              if (v == null) return;
              ref.read(pdfMarginProvider.notifier).state = v;
              settings.setPdfMargin(v);
              Navigator.pop(ctx);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final entry in {0: 'None', 12: 'Small', 24: 'Normal', 40: 'Large'}.entries)
                  RadioListTile<int>(
                    title: Text(entry.value),
                    value: entry.key,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _showAboutInfo(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'LensVault',
      applicationVersion: '1.0.0',
      applicationIcon: Icon(
        Icons.document_scanner_outlined,
        size: 48,
        color: Theme.of(context).colorScheme.primary,
      ),
      children: [
        const Text('Privacy-first document scanner.'),
        const SizedBox(height: 8),
        Text(
          'All data stays on your device.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final ThemeData theme;

  const _SectionHeader({required this.title, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}
