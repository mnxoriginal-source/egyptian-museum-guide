import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/localization/app_strings.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/models/artifact.dart';
import '../../../favorites/application/favorites_controller.dart';

/// Artifact image from the network (cached for offline) or the bundled asset.
class ArtifactImage extends StatelessWidget {
  const ArtifactImage({super.key, required this.artifact, this.fit = BoxFit.cover, this.showIllustrativeLabel = false, this.heroTag});

  final Artifact artifact;
  final BoxFit fit;
  final bool showIllustrativeLabel;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final semantic = artifact.imageIsIllustrative ? '${artifact.name(s)} · ${s.illustrativeImage}' : artifact.name(s);
    Widget placeholder() => Container(
          color: context.colors.surfaceContainerHighest,
          alignment: Alignment.center,
          child: Icon(Icons.account_balance_rounded, size: 40, color: context.palette.gold.withValues(alpha: 0.6)),
        );
    Widget image;
    if (artifact.imageUrl != null) {
      image = CachedNetworkImage(
        imageUrl: artifact.imageUrl!,
        fit: fit,
        placeholder: (_, _) => placeholder(),
        errorWidget: (_, _, _) => artifact.assetImage != null ? Image.asset(artifact.assetImage!, fit: fit) : placeholder(),
      );
    } else if (artifact.assetImage != null) {
      image = Image.asset(artifact.assetImage!, fit: fit, errorBuilder: (_, _, _) => placeholder());
    } else {
      image = placeholder();
    }
    image = Semantics(image: true, label: semantic, child: ExcludeSemantics(child: image));
    if (heroTag != null) image = Hero(tag: heroTag!, child: image);
    if (!showIllustrativeLabel || !artifact.imageIsIllustrative) return image;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        image,
        PositionedDirectional(
          bottom: 10,
          start: 10,
          end: 10,
          child: Align(
            alignment: AlignmentDirectional.bottomStart,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.62), borderRadius: BorderRadius.circular(999)),
              child: ExcludeSemantics(
                child: Text(s.illustrativeImage, style: context.text.labelSmall?.copyWith(color: Colors.white)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class VerificationBadge extends StatelessWidget {
  const VerificationBadge({super.key, required this.status, this.compact = false});

  final VerificationStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final p = context.palette;
    final (label, icon, color, explain) = switch (status) {
      VerificationStatus.verified => (s.verified, Icons.verified_rounded, p.verified, s.verifiedExplain),
      VerificationStatus.unverified => (s.unverified, Icons.help_outline_rounded, p.unverified, s.unverifiedExplain),
      VerificationStatus.illustrative => (s.illustrative, Icons.brush_rounded, p.illustrative, s.illustrativeExplain),
    };
    final chip = Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: compact ? 4 : 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 14 : 16, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (compact ? context.text.labelSmall : context.text.labelMedium)?.copyWith(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      label: '$label. $explain',
      excludeSemantics: true,
      child: compact ? chip : Tooltip(message: explain, child: chip),
    );
  }
}

class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.artifactId, this.onImage = false});

  final String artifactId;
  final bool onImage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final saved = ref.watch(favoritesProvider.select((f) => f.contains(artifactId)));
    final button = IconButton(
      tooltip: saved ? s.removeFavorite : s.addFavorite,
      onPressed: () => ref.read(favoritesProvider.notifier).toggle(artifactId),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
        child: Icon(
          saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          key: ValueKey(saved),
          color: saved ? MuseumColors.terracotta : (onImage ? Colors.white : context.colors.onSurfaceVariant),
        ),
      ),
      style: onImage ? IconButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: 0.35)) : null,
    );
    return Semantics(toggled: saved, child: button);
  }
}

/// Large card used in featured carousels and grids.
class ArtifactCard extends StatelessWidget {
  const ArtifactCard({super.key, required this.artifact, this.width, this.categoryName});

  final Artifact artifact;
  final double? width;
  final String? categoryName;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return SizedBox(
      width: width,
      child: Card(
        child: InkWell(
          onTap: () => context.push('/artifact/${artifact.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cards always live in height-bounded slots (carousels, grids);
              // the image absorbs the remaining space so large text never overflows.
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ArtifactImage(artifact: artifact),
                    PositionedDirectional(top: 6, end: 6, child: FavoriteButton(artifactId: artifact.id, onImage: true)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (categoryName != null)
                      Text(categoryName!.toUpperCase(), style: context.text.labelSmall?.copyWith(color: context.palette.gold, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(artifact.name(s), style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text(artifact.period(s), style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 10),
                    VerificationBadge(status: artifact.verification, compact: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact row used in lists (search, favorites, map, journey).
class ArtifactTile extends StatelessWidget {
  const ArtifactTile({super.key, required this.artifact, this.subtitle, this.trailing, this.onTap, this.leadingBadge});

  final Artifact artifact;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Widget? leadingBadge;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Card(
      child: InkWell(
        onTap: onTap ?? () => context.push('/artifact/${artifact.id}'),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(width: 76, height: 76, child: ArtifactImage(artifact: artifact)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (leadingBadge != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: leadingBadge!),
                    Text(artifact.name(s), style: context.text.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text(subtitle ?? artifact.period(s), style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              trailing ?? FavoriteButton(artifactId: artifact.id),
            ],
          ),
        ),
      ),
    );
  }
}
