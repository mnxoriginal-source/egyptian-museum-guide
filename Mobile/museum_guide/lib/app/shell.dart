import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/access/application/access_controller.dart';
import '../features/journey/application/progress_controller.dart';
import '../features/achievements/domain/achievements.dart';
import 'localization/app_strings.dart';
import 'providers.dart';
import 'theme/app_theme.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final online = ref.watch(connectivityProvider).value ?? true;
    final devPreview = ref.watch(accessControllerProvider.select((a) => a.session?.isDevPreview ?? false));

    // Celebrate newly unlocked achievements wherever the visitor is.
    ref.listen(progressProvider.select((p) => p.newlyUnlocked), (_, unlocked) {
      for (final id in unlocked) {
        final def = achievementDefinitions.where((d) => d.id == id).firstOrNull;
        if (def == null) continue;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Row(children: [
            Icon(Icons.emoji_events_rounded, color: context.palette.gold),
            const SizedBox(width: 12),
            Expanded(child: Text(s.achievementUnlocked(def.name(s)))),
          ]),
        ));
      }
    });

    final destinations = [
      (Icons.account_balance_outlined, Icons.account_balance_rounded, s.home),
      (Icons.favorite_border_rounded, Icons.favorite_rounded, s.favorites),
      (Icons.map_outlined, Icons.map_rounded, s.map),
      (Icons.explore_outlined, Icons.explore_rounded, s.journey),
      (Icons.tune_outlined, Icons.tune_rounded, s.settings),
    ];

    return Scaffold(
      body: Column(
        children: [
          if (devPreview) _Banner(text: s.devPreviewBanner, color: MuseumColors.lapis),
          if (!online) _Banner(text: s.offlineBanner, color: context.palette.turquoise),
          Expanded(child: shell),
        ],
      ),
      bottomNavigationBar: Semantics(
        label: s.mainNavigation,
        container: true,
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: [
            for (final (icon, selected, label) in destinations)
              NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: label),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        child: SafeArea(
          bottom: false,
          child: Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(text, textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: Colors.white)),
            ),
          ),
        ),
      );
}
