import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ornaments.dart';
import '../../../shared/models/artifact.dart';
import '../../audio_guide/presentation/audio_guide_panel.dart';
import '../../journey/application/progress_controller.dart';
import '../../museum_map/application/map_controller.dart';
import '../application/catalog_controller.dart';
import 'widgets/artifact_widgets.dart';

class ArtifactDetailScreen extends ConsumerStatefulWidget {
  const ArtifactDetailScreen({super.key, required this.artifactId});
  final String artifactId;

  @override
  ConsumerState<ArtifactDetailScreen> createState() => _ArtifactDetailScreenState();
}

class _ArtifactDetailScreenState extends ConsumerState<ArtifactDetailScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (ref.read(catalogProvider).byId(widget.artifactId) != null) {
        ref.read(progressProvider.notifier).markVisited(widget.artifactId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final catalog = ref.watch(catalogProvider);
    final artifact = catalog.byId(widget.artifactId);
    if (artifact == null) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.search_off_rounded,
          title: s.artifactNotFound,
          action: s.home,
          onAction: () => context.go('/'),
        ),
      );
    }
    final related = catalog.relatedTo(artifact);
    final category = catalog.category(artifact.categoryId);
    final wide = MediaQuery.sizeOf(context).width >= 900;

    final details = <Widget>[
      if (category != null)
        Text(category.name(s).toUpperCase(), style: context.text.labelMedium?.copyWith(color: context.palette.gold, letterSpacing: s.isAr ? 0 : 1.5, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      Semantics(header: true, child: Text(artifact.name(s), style: context.text.headlineLarge)),
      const SizedBox(height: 4),
      Directionality(
        textDirection: s.isAr ? TextDirection.ltr : TextDirection.rtl,
        child: Text(artifact.otherName(s), style: context.text.titleMedium?.copyWith(color: context.colors.onSurfaceVariant)),
      ),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 8, children: [
        VerificationBadge(status: artifact.verification),
        if (artifact.has3dModel) Chip(avatar: const Icon(Icons.view_in_ar_rounded, size: 18), label: Text(s.view3d)),
      ]),
      const SizedBox(height: 20),
      const LotusDivider(),
      const SizedBox(height: 16),
      Text(s.about, style: context.text.titleLarge),
      const SizedBox(height: 8),
      Text(artifact.description(s), style: context.text.bodyLarge),
      const SizedBox(height: 20),
      _InfoCard(artifact: artifact),
      const SizedBox(height: 16),
      AudioGuidePanel(artifact: artifact),
      const SizedBox(height: 16),
      _Actions(artifact: artifact),
      if (artifact.sourceUrl != null) ...[
        const SizedBox(height: 16),
        _ReferenceCard(url: artifact.sourceUrl!),
      ],
      const SizedBox(height: 16),
      _DonateCard(),
    ];

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: wide ? 420 : 360,
            pinned: true,
            stretch: true,
            backgroundColor: context.colors.surface,
            actions: [FavoriteButton(artifactId: artifact.id), const SizedBox(width: 8)],
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground],
              background: ArtifactImage(artifact: artifact, showIllustrativeLabel: true),
            ),
          ),
          SliverToBoxAdapter(
            child: ReadableWidth(
              maxWidth: 820,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: details),
              ),
            ),
          ),
          if (related.isNotEmpty) ...[
            SliverToBoxAdapter(child: ReadableWidth(maxWidth: 820, child: SectionHeader(title: s.relatedArtifacts))),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 330,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: related.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (_, i) => ArtifactCard(artifact: related[i], width: 240),
                ),
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }
}

class _InfoCard extends ConsumerWidget {
  const _InfoCard({required this.artifact});
  final Artifact artifact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final map = ref.watch(mapControllerProvider).data;
    final hall = map.hall(artifact.hallId);
    final floor = hall == null ? null : map.floors.where((f) => f.id == hall.floorId).firstOrNull;

    final String locationText;
    final bool locationVerified;
    if (hall != null) {
      locationText = [hall.name(s), if (floor != null) floor.name(s)].join(' · ');
      locationVerified = artifact.locationVerified && hall.verified;
    } else {
      locationText = artifact.location(s).isEmpty ? s.noLocationRecorded : artifact.location(s);
      locationVerified = false;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          children: [
            _InfoRow(icon: Icons.hourglass_bottom_rounded, title: s.period, value: artifact.period(s)),
            const Divider(),
            _InfoRow(icon: Icons.travel_explore_rounded, title: s.discovery, value: artifact.discovery(s)),
            const Divider(),
            _InfoRow(
              icon: Icons.place_outlined,
              title: s.museumLocation,
              value: locationText,
              trailing: locationVerified
                  ? Icon(Icons.verified_rounded, color: context.palette.verified, semanticLabel: s.verified)
                  : Tooltip(message: s.locationNotVerified, child: Icon(Icons.help_outline_rounded, color: context.palette.unverified, semanticLabel: s.locationNotVerified)),
            ),
            const Divider(),
            _InfoRow(
              icon: Icons.qr_code_2_rounded,
              title: s.qrIdentifier,
              value: artifact.qrCode ?? s.noQrAssigned,
              ltrValue: artifact.qrCode != null,
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, required this.value, this.trailing, this.ltrValue = false});

  final IconData icon;
  final String title;
  final String value;
  final Widget? trailing;
  final bool ltrValue;

  @override
  Widget build(BuildContext context) {
    final text = Text(value, style: context.text.bodyMedium);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: context.palette.gold, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant)),
                const SizedBox(height: 2),
                ltrValue ? Directionality(textDirection: TextDirection.ltr, child: text) : text,
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.artifact});
  final Artifact artifact;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        OutlinedButton.icon(
          onPressed: () => context.push('/artifact/${artifact.id}/3d'),
          icon: const Icon(Icons.view_in_ar_rounded),
          label: Text(artifact.has3dModel ? s.view3d : s.no3dModel),
        ),
        OutlinedButton.icon(
          onPressed: () => context.go('/map?artifact=${artifact.id}'),
          icon: const Icon(Icons.map_outlined),
          label: Text(s.showOnMap),
        ),
        OutlinedButton.icon(
          onPressed: () => context.push('/companion?artifact=${artifact.id}'),
          icon: const Icon(Icons.auto_awesome_rounded),
          label: Text(s.askCompanion),
        ),
      ],
    );
  }
}

class _ReferenceCard extends StatelessWidget {
  const _ReferenceCard({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final uri = Uri.tryParse(url);
    return Card(
      child: ListTile(
        leading: Icon(Icons.menu_book_rounded, color: context.palette.gold),
        title: Text(s.references),
        subtitle: Text(uri?.host ?? url, textDirection: TextDirection.ltr),
        trailing: const Icon(Icons.open_in_new_rounded),
        onTap: uri == null || uri.scheme != 'https' ? null : () => launchUrl(uri, mode: LaunchMode.externalApplication),
      ),
    );
  }
}

class _DonateCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(colors: context.palette.heroGradient),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Icon(Icons.volunteer_activism_rounded, color: MuseumColors.goldBright, size: 32),
            const SizedBox(width: 14),
            Expanded(child: Text(s.donationSubtitle, style: context.text.bodyMedium?.copyWith(color: MuseumColors.ivory))),
          ]),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: MuseumColors.goldBright, foregroundColor: MuseumColors.charcoal),
            onPressed: () => context.push('/donate'),
            child: Text(s.donate),
          ),
        ],
      ),
    );
  }
}
