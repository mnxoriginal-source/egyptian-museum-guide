import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../access/application/access_controller.dart';
import '../../admin/application/staff_controller.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../application/preferences_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final prefs = ref.watch(preferencesProvider);
    final ctrl = ref.read(preferencesProvider.notifier);
    final staff = ref.watch(staffProvider);
    final catalog = ref.watch(catalogControllerProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: ReadableWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _Group(title: s.language, children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: SegmentedButton<AppLocale>(
                  segments: const [
                    ButtonSegment(value: AppLocale.ar, label: Text('العربية')),
                    ButtonSegment(value: AppLocale.en, label: Text('English')),
                  ],
                  selected: {prefs.locale},
                  onSelectionChanged: (v) => ctrl.update((p) => p.copyWith(locale: v.first)),
                ),
              ),
            ]),
            _Group(title: s.appearance, children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(value: ThemeMode.system, label: Text(s.themeSystem), icon: const Icon(Icons.brightness_auto_rounded)),
                    ButtonSegment(value: ThemeMode.light, label: Text(s.themeLight), icon: const Icon(Icons.light_mode_rounded)),
                    ButtonSegment(value: ThemeMode.dark, label: Text(s.themeDark), icon: const Icon(Icons.dark_mode_rounded)),
                  ],
                  selected: {prefs.themeMode},
                  onSelectionChanged: (v) => ctrl.update((p) => p.copyWith(themeMode: v.first)),
                ),
              ),
            ]),
            _Group(title: s.accessibility, children: [
              ListTile(
                leading: const Icon(Icons.format_size_rounded),
                title: Text(s.textSize),
                subtitle: Slider(
                  min: Preferences.minTextScale,
                  max: Preferences.maxTextScale,
                  divisions: 15,
                  value: prefs.textScale,
                  label: '${(prefs.textScale * 100).round()}%',
                  semanticFormatterCallback: (v) => '${(v * 100).round()}%',
                  onChanged: (v) => ctrl.update((p) => p.copyWith(textScale: v)),
                ),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.contrast_rounded),
                title: Text(s.highContrast),
                subtitle: Text(s.highContrastHint),
                value: prefs.highContrast,
                onChanged: (v) => ctrl.update((p) => p.copyWith(highContrast: v)),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.motion_photos_off_outlined),
                title: Text(s.reduceMotion),
                value: prefs.reduceMotion,
                onChanged: (v) => ctrl.update((p) => p.copyWith(reduceMotion: v)),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.record_voice_over_outlined),
                title: Text(s.narrationEnabled),
                value: prefs.narrationEnabled,
                onChanged: (v) => ctrl.update((p) => p.copyWith(narrationEnabled: v)),
              ),
            ]),
            _Group(title: s.offlineContent, children: [
              ListTile(
                leading: catalog.refreshing
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.sync_rounded),
                title: Text(s.refreshCatalog),
                subtitle: Text(s.artifactCount(catalog.snapshot.artifacts.length)),
                onTap: catalog.refreshing
                    ? null
                    : () async {
                        final ok = await ref.read(catalogControllerProvider.notifier).refresh();
                        if (context.mounted) showMessage(context, ok ? s.catalogUpdated : s.catalogFromCache, error: !ok);
                      },
              ),
            ]),
            _Group(title: s.visit, children: [
              ListTile(leading: const Icon(Icons.badge_outlined), title: Text(s.profile), trailing: const Icon(Icons.chevron_right_rounded), onTap: () => context.push('/profile')),
              ListTile(leading: const Icon(Icons.volunteer_activism_outlined), title: Text(s.donationHistory), trailing: const Icon(Icons.chevron_right_rounded), onTap: () => context.push('/donate/history')),
              if (staff.isStaff)
                ListTile(leading: const Icon(Icons.admin_panel_settings_outlined), title: Text(s.adminArea), trailing: const Icon(Icons.chevron_right_rounded), onTap: () => context.push('/admin')),
              ListTile(
                leading: Icon(Icons.logout_rounded, color: context.colors.error),
                title: Text(s.endVisit, style: TextStyle(color: context.colors.error)),
                onTap: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(s.endVisit),
                      content: Text(s.endVisitConfirm),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.confirm)),
                      ],
                    ),
                  );
                  if (ok == true) await ref.read(accessControllerProvider.notifier).endVisit();
                },
              ),
            ]),
            _Group(title: s.help, children: [
              Padding(padding: const EdgeInsets.all(16), child: Text(s.aboutContent, style: context.text.bodyMedium)),
            ]),
          ],
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
            child: Semantics(header: true, child: Text(title, style: context.text.titleSmall?.copyWith(color: context.palette.gold))),
          ),
          Card(child: Column(children: children)),
        ]),
      );
}
