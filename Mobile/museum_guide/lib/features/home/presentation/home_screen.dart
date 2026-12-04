import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ornaments.dart';
import '../../../shared/models/artifact.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../artifacts/domain/catalog.dart';
import '../../artifacts/presentation/widgets/artifact_widgets.dart';
import '../../journey/application/progress_controller.dart';
import '../../settings/application/preferences_controller.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final catalogState = ref.watch(catalogControllerProvider);
    final catalog = catalogState.snapshot;
    final progress = ref.watch(progressProvider);
    final recent = [for (final id in progress.recent) ?catalog.byId(id)];
    final recommended = recommendFor(catalog, progress.visited);
    final wide = MediaQuery.sizeOf(context).width >= 720;

    return RefreshIndicator(
      onRefresh: () => ref.read(catalogControllerProvider.notifier).refresh(),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _Hero(onSearch: () => context.push('/search'))),
          if (catalogState.lastError != null && catalog.source != CatalogSource.remote)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: NoticeBanner(
                  message: catalog.source == CatalogSource.cache ? s.catalogFromCache : s.catalogBundled,
                  icon: Icons.cloud_off_rounded,
                  tone: NoticeTone.warning,
                ),
              ),
            ),
          SliverToBoxAdapter(child: _QuickActions()),
          SliverToBoxAdapter(child: SectionHeader(title: s.featured, action: s.seeAll, onAction: () => context.push('/search'))),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 330,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: catalog.featured.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (_, i) {
                  final a = catalog.featured[i];
                  return ArtifactCard(artifact: a, width: 250, categoryName: catalog.category(a.categoryId)?.name(s));
                },
              ),
            ),
          ),
          SliverToBoxAdapter(child: SectionHeader(title: s.collections)),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverGrid.count(
              crossAxisCount: wide ? 4 : 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.05,
              children: [
                for (final c in catalog.categories) _CategoryTile(category: c, count: catalog.inCategory(c.id).length, cover: catalog.inCategory(c.id).firstOrNull),
              ],
            ),
          ),
          if (recent.isNotEmpty) ...[
            SliverToBoxAdapter(child: SectionHeader(title: s.recentlyViewed)),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 120,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: recent.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => SizedBox(width: 300, child: ArtifactTile(artifact: recent[i])),
                ),
              ),
            ),
          ],
          if (recommended.isNotEmpty) ...[
            SliverToBoxAdapter(child: SectionHeader(title: s.recommended)),
            SliverList.separated(
              itemCount: recommended.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ArtifactTile(artifact: recommended[i], subtitle: recommended[i].summary(s)),
              ),
            ),
          ],
          SliverToBoxAdapter(child: SectionHeader(title: s.historicalPeriods)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in catalog.periods)
                    ActionChip(
                      avatar: Icon(Icons.hourglass_bottom_rounded, size: 18, color: context.palette.gold),
                      label: Text('${s.pick(p.en, p.ar)} · ${p.artifacts.length}'),
                      onPressed: () => context.push('/search?q=${Uri.encodeQueryComponent(s.pick(p.en, p.ar))}'),
                    ),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }
}

/// Recommends unvisited artifacts, favouring collections the visitor already explored.
List<Artifact> recommendFor(CatalogSnapshot catalog, Set<String> visited, {int limit = 3}) {
  final liked = <String, int>{};
  for (final id in visited) {
    final a = catalog.byId(id);
    if (a != null) liked.update(a.categoryId, (v) => v + 1, ifAbsent: () => 1);
  }
  final pool = catalog.artifacts.where((a) => !visited.contains(a.id)).toList()
    ..sort((a, b) => (liked[b.categoryId] ?? 0).compareTo(liked[a.categoryId] ?? 0));
  return pool.take(limit).toList();
}

class _Hero extends ConsumerWidget {
  const _Hero({required this.onSearch});
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: context.palette.heroGradient),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(child: FriezePattern(opacity: 0.07)),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const MuseumEmblem(size: 40, color: MuseumColors.goldBright),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(s.appName, style: context.text.titleMedium?.copyWith(color: MuseumColors.ivory)),
                      ),
                      IconButton(
                        tooltip: s.notifications,
                        onPressed: () => context.push('/notifications'),
                        icon: const Icon(Icons.notifications_none_rounded, color: MuseumColors.ivory),
                      ),
                      IconButton(
                        tooltip: s.languageToggleLabel,
                        onPressed: () => ref.read(preferencesProvider.notifier).toggleLocale(),
                        icon: const Icon(Icons.translate_rounded, color: MuseumColors.ivory),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(s.welcomeVisitor, style: context.text.headlineLarge?.copyWith(color: MuseumColors.ivory)),
                  const SizedBox(height: 6),
                  Text(s.tagline, style: context.text.bodyLarge?.copyWith(color: MuseumColors.goldBright)),
                  const SizedBox(height: 22),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Material(
                      color: MuseumColors.papyrus,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: onSearch,
                        child: Semantics(
                          button: true,
                          label: s.search,
                          excludeSemantics: true,
                          child: SizedBox(
                            height: 56,
                            child: Row(
                              children: [
                                const SizedBox(width: 16),
                                const Icon(Icons.search_rounded, color: MuseumColors.goldDeep),
                                const SizedBox(width: 10),
                                Expanded(child: Text(s.searchHint, style: context.text.bodyMedium?.copyWith(color: MuseumColors.inkMuted), overflow: TextOverflow.ellipsis)),
                                IconButton(
                                  tooltip: s.scanArtifact,
                                  onPressed: () => context.push('/scan'),
                                  icon: const Icon(Icons.qr_code_scanner_rounded, color: MuseumColors.goldDeep),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final actions = [
      (Icons.qr_code_scanner_rounded, s.scanArtifact, '/scan'),
      (Icons.auto_awesome_rounded, s.companion, '/companion'),
      (Icons.route_rounded, s.planJourney, '/journey'),
      (Icons.volunteer_activism_rounded, s.donate, '/donate'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Row(
        children: [
          for (final (icon, label, path) in actions)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => path == '/journey' ? context.go(path) : context.push(path),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: context.colors.primaryContainer.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: context.palette.hairline),
                          ),
                          child: Icon(icon, color: context.palette.gold),
                        ),
                        const SizedBox(height: 8),
                        Text(label, textAlign: TextAlign.center, maxLines: 2, style: context.text.labelMedium),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.count, this.cover});

  final ArtifactCategory category;
  final int count;
  final Artifact? cover;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Card(
      child: InkWell(
        onTap: () => context.push('/category/${category.id}'),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cover != null) ArtifactImage(artifact: cover!),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black.withValues(alpha: 0.05), Colors.black.withValues(alpha: 0.78)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(category.name(s), style: context.text.titleLarge?.copyWith(color: Colors.white)),
                  const SizedBox(height: 2),
                  Text(s.artifactCount(count), style: context.text.labelMedium?.copyWith(color: MuseumColors.goldBright)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
