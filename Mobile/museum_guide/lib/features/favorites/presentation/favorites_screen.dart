import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../artifacts/presentation/widgets/artifact_widgets.dart';
import '../application/favorites_controller.dart';

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final favorites = ref.watch(favoritesProvider);
    final catalog = ref.watch(catalogProvider);
    final items = catalog.artifacts.where((a) => favorites.contains(a.id)).toList();

    final (icon, label) = favorites.pending > 0
        ? (Icons.cloud_upload_outlined, s.favoritesPending)
        : (favorites.synced ? (Icons.cloud_done_outlined, s.favoritesSynced) : (Icons.phone_iphone_rounded, s.favoritesLocal));

    return Scaffold(
      appBar: AppBar(
        title: Text(s.favorites),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Semantics(
              label: label,
              child: Row(children: [
                if (favorites.syncing)
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  Icon(icon, size: 18, color: context.colors.onSurfaceVariant),
                const SizedBox(width: 6),
                ExcludeSemantics(child: Text(label, style: context.text.labelSmall)),
              ]),
            ),
          ),
        ],
      ),
      body: items.isEmpty
          ? EmptyState(
              icon: Icons.favorite_border_rounded,
              title: s.noFavorites,
              body: s.noFavoritesHint,
              action: s.exploreArtifacts,
              onAction: () => context.push('/search'),
            )
          : RefreshIndicator(
              onRefresh: () => ref.read(favoritesProvider.notifier).sync(),
              child: ReadableWidth(
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => ArtifactTile(artifact: items[i]),
                ),
              ),
            ),
    );
  }
}
