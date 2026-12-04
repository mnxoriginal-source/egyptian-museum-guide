import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models/artifact.dart';
import '../../../shared/models/museum_map.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../artifacts/domain/catalog.dart';
import '../../artifacts/presentation/widgets/artifact_widgets.dart';
import '../application/map_controller.dart';
import '../domain/route_planner.dart';

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key, this.focusArtifactId});
  final String? focusArtifactId;

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  String? _floorId;
  String? _selectedHallId;
  String _query = '';
  bool _stepFree = false;

  @override
  void didUpdateWidget(covariant MapScreen old) {
    super.didUpdateWidget(old);
    if (old.focusArtifactId != widget.focusArtifactId) _selectedHallId = null;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final mapState = ref.watch(mapControllerProvider);
    final data = mapState.data;
    final catalog = ref.watch(catalogProvider);
    final focus = widget.focusArtifactId == null ? null : catalog.byId(widget.focusArtifactId!);
    final focusHall = data.hall(focus?.hallId);
    final selectedHall = data.hall(_selectedHallId) ?? focusHall;
    final floors = [...data.floors]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final floorId = _floorId ?? selectedHall?.floorId ?? floors.firstOrNull?.id;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.museumMap),
        actions: [
          IconButton(tooltip: s.confirmLocationQr, onPressed: () => context.push('/scan'), icon: const Icon(Icons.qr_code_scanner_rounded)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(mapControllerProvider.notifier).refresh(),
        child: ReadableWidth(
          maxWidth: 900,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (focus != null) ...[
                ArtifactTile(artifact: focus, subtitle: focusHall?.name(s) ?? focus.location(s)),
                const SizedBox(height: 12),
              ],
              if (mapState.loading && data.isEmpty) const CenteredLoader()
              else if (data.isEmpty) ...[
                NoticeBanner(title: s.mapNoOfficialPlan, message: s.mapNoOfficialPlanBody, icon: Icons.map_outlined, tone: NoticeTone.warning),
                const SizedBox(height: 16),
                _LocationList(catalog: catalog, query: _query, onQuery: (q) => setState(() => _query = q)),
              ] else ...[
                if (floors.length > 1)
                  SegmentedButton<String>(
                    segments: [for (final f in floors) ButtonSegment(value: f.id, label: Text(f.name(s)))],
                    selected: {?floorId},
                    onSelectionChanged: (v) => setState(() {
                      _floorId = v.first;
                      _selectedHallId = null;
                    }),
                  ),
                const SizedBox(height: 12),
                if (floorId != null)
                  _FloorPlan(
                    data: data,
                    floorId: floorId,
                    selectedHallId: selectedHall?.id,
                    currentHallId: mapState.currentHallId,
                    onHall: (id) => setState(() => _selectedHallId = id),
                  ),
                const SizedBox(height: 12),
                _RouteCard(
                  data: data,
                  from: mapState.currentHallId,
                  to: selectedHall?.id,
                  stepFree: _stepFree,
                  onStepFree: (v) => setState(() => _stepFree = v),
                  onPickStart: (id) => ref.read(mapControllerProvider.notifier).confirmHall(id),
                ),
                const SizedBox(height: 12),
                TextField(
                  decoration: InputDecoration(hintText: s.searchInHalls, prefixIcon: const Icon(Icons.search_rounded)),
                  onChanged: (q) => setState(() => _query = q),
                ),
                const SizedBox(height: 12),
                for (final hall in _filteredHalls(data, floorId, catalog, s))
                  _HallCard(hall: hall, artifacts: catalog.artifacts.where((a) => a.hallId == hall.id).toList(), selected: hall.id == selectedHall?.id, onTap: () => setState(() => _selectedHallId = hall.id)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<MuseumHall> _filteredHalls(MuseumMapData data, String? floorId, CatalogSnapshot catalog, AppStrings s) {
    final q = normalizeForSearch(_query.trim());
    return data.halls.where((h) {
      if (floorId != null && h.floorId != floorId && q.isEmpty) return false;
      if (q.isEmpty) return true;
      final names = normalizeForSearch('${h.nameEn} ${h.nameAr}');
      final artifactsMatch = catalog.artifacts.any((a) => a.hallId == h.id && normalizeForSearch(a.searchText).contains(q));
      return names.contains(q) || artifactsMatch;
    }).toList();
  }
}

class _LocationList extends StatelessWidget {
  const _LocationList({required this.catalog, required this.query, required this.onQuery});
  final CatalogSnapshot catalog;
  final String query;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final items = searchArtifacts(catalog.artifacts, query);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(decoration: InputDecoration(hintText: s.searchInHalls, prefixIcon: const Icon(Icons.search_rounded)), onChanged: onQuery),
        const SizedBox(height: 12),
        for (final a in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ArtifactTile(
              artifact: a,
              subtitle: a.location(s).isEmpty ? s.noLocationRecorded : a.location(s),
              trailing: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(Icons.help_outline_rounded, color: context.palette.unverified, semanticLabel: s.locationNotVerified),
              ),
            ),
          ),
      ],
    );
  }
}

/// Draws halls from their recorded rectangles. Halls without coordinates are
/// listed below instead of being placed at invented positions.
class _FloorPlan extends StatelessWidget {
  const _FloorPlan({required this.data, required this.floorId, required this.onHall, this.selectedHallId, this.currentHallId});

  final MuseumMapData data;
  final String floorId;
  final String? selectedHallId;
  final String? currentHallId;
  final ValueChanged<String> onHall;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final halls = data.hallsOn(floorId).where((h) => h.rect != null).toList();
    if (halls.isEmpty) return NoticeBanner(message: s.mapNoOfficialPlanBody, tone: NoticeTone.warning, icon: Icons.grid_off_rounded);
    final floor = data.floors.firstWhere((f) => f.id == floorId);
    final maxX = floor.planWidthM ?? halls.map((h) => h.rect!.x + h.rect!.width).reduce((a, b) => a > b ? a : b);
    final maxY = floor.planHeightM ?? halls.map((h) => h.rect!.y + h.rect!.height).reduce((a, b) => a > b ? a : b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: (maxX / maxY).clamp(0.5, 2.5),
              child: Directionality(
                // Plans use real-world coordinates; never mirror them in RTL.
                textDirection: TextDirection.ltr,
                child: InteractiveViewer(
                  maxScale: 5,
                  child: LayoutBuilder(builder: (context, c) {
                    final sx = c.maxWidth / maxX, sy = c.maxHeight / maxY;
                    return Stack(children: [
                      for (final h in halls)
                        Positioned(
                          left: h.rect!.x * sx,
                          top: h.rect!.y * sy,
                          width: h.rect!.width * sx,
                          height: h.rect!.height * sy,
                          child: _HallBlock(hall: h, selected: h.id == selectedHallId, current: h.id == currentHallId, onTap: () => onHall(h.id)),
                        ),
                    ]);
                  }),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(floor.verified ? s.planNotToScale : '${s.planNotToScale} · ${s.unverifiedHall}', style: context.text.labelSmall, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _HallBlock extends StatelessWidget {
  const _HallBlock({required this.hall, required this.selected, required this.current, required this.onTap});
  final MuseumHall hall;
  final bool selected;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final color = current ? context.palette.turquoise : (selected ? context.palette.gold : context.colors.outline);
    return Semantics(
      button: true,
      selected: selected,
      label: '${hall.name(s)}${current ? ' · ${s.youAreHere}' : ''}${hall.verified ? '' : ' · ${s.unverifiedHall}'}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: selected || current ? 0.28 : 0.08),
            border: Border.all(color: color, width: selected || current ? 2 : 1, style: hall.verified ? BorderStyle.solid : BorderStyle.solid),
            borderRadius: BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(2),
          child: FittedBox(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (current) Icon(Icons.person_pin_circle_rounded, color: context.palette.turquoise),
              Text(hall.name(s), style: context.text.labelSmall),
            ]),
          ),
        ),
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.data, required this.from, required this.to, required this.stepFree, required this.onStepFree, required this.onPickStart});

  final MuseumMapData data;
  final String? from;
  final String? to;
  final bool stepFree;
  final ValueChanged<bool> onStepFree;
  final ValueChanged<String> onPickStart;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final route = (from != null && to != null) ? findHallRoute(data, from!, to!, stepFreeOnly: stepFree) : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(Icons.route_rounded, color: context.palette.gold),
              const SizedBox(width: 8),
              Expanded(child: Text(s.routeTo, style: context.text.titleMedium)),
            ]),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: from,
              isExpanded: true,
              decoration: InputDecoration(labelText: s.currentHall, prefixIcon: const Icon(Icons.my_location_rounded)),
              items: [for (final h in data.halls) DropdownMenuItem(value: h.id, child: Text(h.name(s), overflow: TextOverflow.ellipsis))],
              onChanged: (v) => v == null ? null : onPickStart(v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: stepFree,
              onChanged: onStepFree,
              secondary: const Icon(Icons.accessible_rounded),
              title: Text(s.accessibleRouteOnly),
            ),
            if (from == null || to == null)
              Text(s.chooseStartHall, style: context.text.bodySmall)
            else if (route == null)
              NoticeBanner(message: s.noVerifiedRoute, tone: NoticeTone.warning, icon: Icons.do_not_step_rounded)
            else ...[
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (var i = 0; i < route.hallIds.length; i++) ...[
                    if (i > 0) Icon(Directionality.of(context) == TextDirection.rtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded, size: 16),
                    Chip(label: Text(data.hall(route.hallIds[i])?.name(s) ?? route.hallIds[i])),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(route.distanceM != null ? s.walkingDistance(route.distanceM!.round()) : s.distanceUnknown, style: context.text.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _HallCard extends StatelessWidget {
  const _HallCard({required this.hall, required this.artifacts, required this.selected, required this.onTap});
  final MuseumHall hall;
  final List<Artifact> artifacts;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        shape: selected ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: context.palette.gold, width: 2)) : null,
        child: ExpansionTile(
          initiallyExpanded: selected,
          onExpansionChanged: (_) => onTap(),
          leading: Icon(hall.verified ? Icons.verified_rounded : Icons.help_outline_rounded, color: hall.verified ? context.palette.verified : context.palette.unverified),
          title: Text(hall.name(s)),
          subtitle: Text('${s.artifactsInHall}: ${artifacts.length}${hall.wheelchairAccessible == true ? ' · ♿' : ''}'),
          children: [
            for (final a in artifacts)
              ListTile(
                title: Text(a.name(s)),
                subtitle: a.locationVerified ? null : Text(s.locationNotVerified),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/artifact/${a.id}'),
              ),
          ],
        ),
      ),
    );
  }
}
