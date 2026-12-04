import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models/visit_models.dart';
import '../../achievements/domain/achievements.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../artifacts/presentation/widgets/artifact_widgets.dart';
import '../application/progress_controller.dart';
import '../domain/journey_planner.dart';

class JourneyScreen extends ConsumerStatefulWidget {
  const JourneyScreen({super.key});

  @override
  ConsumerState<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends ConsumerState<JourneyScreen> {
  int _minutes = 60;
  final Set<String> _interests = {};

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final progress = ref.watch(progressProvider);
    final catalog = ref.watch(catalogProvider);
    final total = catalog.artifacts.length;
    final seen = progress.visited.where((id) => catalog.byId(id) != null).length;
    final unlocked = evaluateAchievements(visitedIds: progress.visited, catalog: catalog.artifacts, journeysCompleted: progress.journeysCompleted);
    final journey = progress.journey;
    final preview = ref.read(progressProvider.notifier).suggest(minutes: _minutes, interests: _interests);

    return Scaffold(
      appBar: AppBar(title: Text(s.journey)),
      body: ReadableWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _ProgressCard(seen: seen, total: total),
            if (journey != null) ...[
              SectionHeader(title: s.currentJourney, padding: const EdgeInsetsDirectional.fromSTEB(4, 24, 0, 12)),
              _ActiveJourney(journey: journey),
            ],
            SectionHeader(title: s.planJourney, padding: const EdgeInsetsDirectional.fromSTEB(4, 24, 0, 8)),
            Text(s.journeySubtitle, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
            const SizedBox(height: 16),
            Text(s.availableTime, style: context.text.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: [for (final m in journeyPresets) ButtonSegment(value: m, label: Text(s.minutes(m)), icon: const Icon(Icons.schedule_rounded))],
              selected: {_minutes},
              onSelectionChanged: (v) => setState(() => _minutes = v.first),
            ),
            const SizedBox(height: 16),
            Text(s.yourInterests, style: context.text.titleSmall),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in catalog.categories)
                FilterChip(
                  label: Text(c.name(s)),
                  selected: _interests.contains(c.id),
                  onSelected: (v) => setState(() => v ? _interests.add(c.id) : _interests.remove(c.id)),
                ),
            ]),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(s.suggestedOrder, style: context.text.titleMedium),
                    const SizedBox(height: 4),
                    Text(preview.routed ? s.journeyRoutedNote : s.journeyNotVerifiedNote, style: context.text.bodySmall?.copyWith(color: context.palette.turquoise)),
                    const SizedBox(height: 10),
                    for (final (i, id) in preview.artifactIds.indexed)
                      if (catalog.byId(id) case final a?)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(radius: 16, backgroundColor: context.colors.secondaryContainer, child: Text('${i + 1}', style: context.text.labelMedium)),
                          title: Text(a.name(s)),
                          subtitle: Text(a.period(s), maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: progress.visited.contains(id) ? Icon(Icons.check_circle_rounded, color: context.palette.verified, semanticLabel: s.unlocked) : null,
                          onTap: () => context.push('/artifact/$id'),
                        ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: preview.artifactIds.isEmpty ? null : () => _start(preview),
                      icon: const Icon(Icons.flag_rounded),
                      label: Text(journey == null ? s.startJourney : s.startJourney),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(onPressed: _buildCustom, icon: const Icon(Icons.edit_note_rounded), label: Text(s.customJourney)),
                  ],
                ),
              ),
            ),
            SectionHeader(title: s.achievements, padding: const EdgeInsetsDirectional.fromSTEB(4, 24, 0, 12)),
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth > 560 ? 3 : 2;
              return GridView.count(
                crossAxisCount: cols,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.15,
                children: [for (final d in achievementDefinitions) _AchievementTile(def: d, unlocked: unlocked.contains(d.id))],
              );
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _start(Journey journey) async {
    await ref.read(progressProvider.notifier).startJourney(journey);
    final first = journey.artifactIds.firstOrNull;
    if (first != null && mounted) context.push('/artifact/$first');
  }

  Future<void> _buildCustom() async {
    final s = AppStrings.of(context);
    final catalog = ref.read(catalogProvider);
    final picked = <String>{};
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.75,
            child: Column(children: [
              Padding(padding: const EdgeInsets.all(12), child: Text(s.customJourney, style: ctx.text.titleLarge)),
              Expanded(
                child: ListView(children: [
                  for (final a in catalog.artifacts)
                    CheckboxListTile(
                      value: picked.contains(a.id),
                      onChanged: (v) => setSheet(() => v == true ? picked.add(a.id) : picked.remove(a.id)),
                      title: Text(a.name(s)),
                      subtitle: Text(catalog.category(a.categoryId)?.name(s) ?? ''),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(
                  onPressed: () => picked.isEmpty ? showMessage(ctx, s.selectAtLeastOne, error: true) : Navigator.pop(ctx, [
                    for (final a in catalog.artifacts)
                      if (picked.contains(a.id)) a.id,
                  ]),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  child: Text(s.startJourney),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
    if (result == null || result.isEmpty) return;
    await _start(ref.read(progressProvider.notifier).custom(result));
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.seen, required this.total});
  final int seen;
  final int total;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final pct = total == 0 ? 0.0 : seen / total;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: LinearGradient(colors: context.palette.heroGradient)),
      child: Row(children: [
        SizedBox(
          width: 84,
          height: 84,
          child: Stack(fit: StackFit.expand, children: [
            CircularProgressIndicator(value: pct, strokeWidth: 7, color: MuseumColors.goldBright, backgroundColor: Colors.white12),
            Center(child: Text('${(pct * 100).round()}%', style: context.text.titleLarge?.copyWith(color: MuseumColors.ivory))),
          ]),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.explorationProgress, style: context.text.titleMedium?.copyWith(color: MuseumColors.ivory)),
            const SizedBox(height: 4),
            Text(s.exploredOf(seen, total), style: context.text.bodyMedium?.copyWith(color: MuseumColors.goldBright)),
          ]),
        ),
      ]),
    );
  }
}

class _ActiveJourney extends ConsumerWidget {
  const _ActiveJourney({required this.journey});
  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final catalog = ref.watch(catalogProvider);
    final nextId = journey.nextArtifactId;
    final next = nextId == null ? null : catalog.byId(nextId);
    final done = journey.completedIds.where(journey.artifactIds.contains).length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(value: journey.progress, minHeight: 6, borderRadius: BorderRadius.circular(99)),
            const SizedBox(height: 6),
            Text(s.stopOf(done, journey.artifactIds.length), style: context.text.labelMedium),
            const SizedBox(height: 4),
            Text(journey.routed ? s.journeyRoutedNote : s.journeyNotVerifiedNote, style: context.text.bodySmall),
            const SizedBox(height: 12),
            if (next != null) ...[
              Text(s.nextStop, style: context.text.titleSmall?.copyWith(color: context.palette.gold)),
              const SizedBox(height: 6),
              ArtifactTile(
                artifact: next,
                trailing: IconButton(
                  tooltip: s.markVisited,
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  onPressed: () => ref.read(progressProvider.notifier).markVisited(next.id),
                ),
              ),
            ] else
              NoticeBanner(message: s.journeyComplete, tone: NoticeTone.success, icon: Icons.emoji_events_rounded),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: FilledButton(
                  onPressed: next == null ? () => ref.read(progressProvider.notifier).completeJourney() : () => context.push('/artifact/${next.id}'),
                  child: Text(next == null ? s.finishJourney : s.resumeJourney),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(onPressed: () => ref.read(progressProvider.notifier).cancelJourney(), child: Text(s.abandonJourney)),
            ]),
          ],
        ),
      ),
    );
  }
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.def, required this.unlocked});
  final AchievementDef def;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final color = unlocked ? context.palette.gold : context.colors.outline;
    return Semantics(
      label: '${def.name(s)}. ${def.description(s)}. ${unlocked ? s.unlocked : s.keepExploring}',
      excludeSemantics: true,
      child: Opacity(
        opacity: unlocked ? 1 : 0.6,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(unlocked ? Icons.emoji_events_rounded : Icons.lock_outline_rounded, color: color, size: 28),
              const Spacer(),
              Text(def.name(s), style: context.text.titleSmall, maxLines: 2),
              const SizedBox(height: 2),
              Text(unlocked ? s.unlocked : def.description(s), style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ),
      ),
    );
  }
}
