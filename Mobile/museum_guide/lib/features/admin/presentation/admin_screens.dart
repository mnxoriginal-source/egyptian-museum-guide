import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../app/localization/app_strings.dart';
import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models/artifact.dart';
import '../../../shared/models/museum_map.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../artifacts/presentation/widgets/artifact_widgets.dart';
import '../../museum_map/application/map_controller.dart';
import '../application/staff_controller.dart';
import '../data/admin_repository.dart';

// ---- Shared ---------------------------------------------------------------

class AdminScaffold extends ConsumerWidget {
  const AdminScaffold({super.key, required this.title, required this.body, this.fab, this.actions});
  final String title;
  final Widget body;
  final Widget? fab;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final configured = ref.watch(appConfigProvider).isBackendConfigured;
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      floatingActionButton: configured ? fab : null,
      body: configured ? body : EmptyState(icon: Icons.cloud_off_rounded, title: s.adminNeedsBackend),
    );
  }
}

/// Small helper for "load once, show loading/error/data" admin lists.
class AsyncList<T> extends StatefulWidget {
  const AsyncList({super.key, required this.load, required this.builder, this.empty});
  final Future<T> Function() load;
  final Widget Function(BuildContext, T, VoidCallback reload) builder;
  final Widget? empty;

  @override
  State<AsyncList<T>> createState() => _AsyncListState<T>();
}

class _AsyncListState<T> extends State<AsyncList<T>> {
  late Future<T> _future = widget.load();
  void _reload() => setState(() => _future = widget.load());

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const CenteredLoader();
          if (snap.hasError) return ErrorState(error: snap.error!, onRetry: _reload);
          return RefreshIndicator(onRefresh: () async => _reload(), child: widget.builder(context, snap.data as T, _reload));
        },
      );
}

Future<bool> confirmDialog(BuildContext context, String message) async {
  final s = AppStrings.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.confirm)),
          ],
        ),
      ) ??
      false;
}

Future<void> runAdminAction(BuildContext context, Future<void> Function() action, {String? success}) async {
  final s = AppStrings.of(context);
  try {
    await action();
    if (context.mounted) showMessage(context, success ?? s.saved);
  } on Object catch (e) {
    if (context.mounted) showMessage(context, s.failureOf(e), error: true);
  }
}

String _date(AppStrings s, Object? iso) {
  final d = iso is String ? DateTime.tryParse(iso) : null;
  return d == null ? '—' : DateFormat.yMMMd(s.locale.code).add_jm().format(d.toLocal());
}

// ---- Dashboard --------------------------------------------------------------

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final staff = ref.watch(staffProvider);
    final sections = [
      (Icons.account_balance_outlined, s.adminArtifacts, '/admin/artifacts', false),
      (Icons.category_outlined, s.adminCategories, '/admin/categories', true),
      (Icons.confirmation_number_outlined, s.adminCodes, '/admin/codes', false),
      (Icons.map_outlined, s.adminMap, '/admin/map', true),
      (Icons.volunteer_activism_outlined, s.adminDonations, '/admin/donations', false),
      (Icons.history_rounded, s.adminActivity, '/admin/activity', false),
      (Icons.campaign_outlined, s.adminNotifications, '/admin/notifications', false),
      (Icons.manage_accounts_outlined, s.adminStaff, '/admin/staff', true),
    ];
    return AdminScaffold(
      title: s.adminDashboard,
      actions: [
        IconButton(tooltip: s.signOut, onPressed: () async {
          await ref.read(staffProvider.notifier).signOut();
          if (context.mounted) context.go('/');
        }, icon: const Icon(Icons.logout_rounded)),
      ],
      body: AsyncList<Map<String, dynamic>>(
        load: () => ref.read(adminRepositoryProvider).stats(),
        builder: (context, stats, _) {
          final tiles = [
            (s.statArtifacts, stats['artifacts']),
            (s.statActiveVisits, stats['active_sessions']),
            (s.statUnusedCodes, stats['unused_codes']),
            (s.statRedemptions, stats['redemptions_24h']),
            (s.statFailedAttempts, stats['failed_attempts_24h']),
            (s.statDonationsPending, stats['donations_pending']),
            (s.statDonationsConfirmed, stats['donations_confirmed']),
          ];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (staff.email != null) Text('${staff.email} · ${staff.isAdmin ? s.roleAdmin : s.roleStaff}', style: context.text.labelMedium, textDirection: TextDirection.ltr),
              const SizedBox(height: 12),
              Wrap(spacing: 10, runSpacing: 10, children: [
                for (final (label, value) in tiles)
                  SizedBox(
                    width: 160,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${value ?? '—'}', style: context.text.headlineMedium?.copyWith(color: context.palette.gold)),
                          Text(label, style: context.text.labelMedium),
                        ]),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 20),
              for (final (icon, label, path, adminOnly) in sections)
                if (!adminOnly || staff.isAdmin)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(leading: Icon(icon, color: context.palette.gold), title: Text(label), trailing: const Icon(Icons.chevron_right_rounded), onTap: () => context.push(path)),
                  ),
            ],
          );
        },
      ),
    );
  }
}

// ---- Artifacts list ---------------------------------------------------------

class AdminArtifactsScreen extends ConsumerWidget {
  const AdminArtifactsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final catalog = ref.watch(catalogProvider);
    final isAdmin = ref.watch(staffProvider).isAdmin;
    return AdminScaffold(
      title: s.adminArtifacts,
      fab: isAdmin ? FloatingActionButton.extended(onPressed: () => context.push('/admin/artifacts/new'), icon: const Icon(Icons.add_rounded), label: Text(s.newArtifact)) : null,
      body: RefreshIndicator(
        onRefresh: () => ref.read(catalogControllerProvider.notifier).refresh(),
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          itemCount: catalog.artifacts.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final a = catalog.artifacts[i];
            return ArtifactTile(
              artifact: a,
              subtitle: '${a.id} · ${catalog.category(a.categoryId)?.name(s) ?? a.categoryId}',
              leadingBadge: VerificationBadge(status: a.verification, compact: true),
              trailing: isAdmin ? const Icon(Icons.edit_outlined) : null,
              onTap: isAdmin ? () => context.push('/admin/artifacts/${a.id}') : () => context.push('/artifact/${a.id}'),
            );
          },
        ),
      ),
    );
  }
}

// ---- Categories -------------------------------------------------------------

class AdminCategoriesScreen extends ConsumerWidget {
  const AdminCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final catalog = ref.watch(catalogProvider);
    return AdminScaffold(
      title: s.adminCategories,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final c in catalog.categories)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(c.name(s)),
                subtitle: Text('${c.id} · ${c.nameEn} / ${c.nameAr}'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () async {
                  final row = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _CategoryDialog(category: c));
                  if (row == null || !context.mounted) return;
                  await runAdminAction(context, () async {
                    await ref.read(adminRepositoryProvider).saveCategory(row);
                    await ref.read(catalogControllerProvider.notifier).refresh();
                  });
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({required this.category});
  final ArtifactCategory category;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final _en = TextEditingController(text: widget.category.nameEn);
  late final _ar = TextEditingController(text: widget.category.nameAr);
  late final _dEn = TextEditingController(text: widget.category.descriptionEn);
  late final _dAr = TextEditingController(text: widget.category.descriptionAr);

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return AlertDialog(
      title: Text(widget.category.id),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _en, decoration: InputDecoration(labelText: s.nameEn), textDirection: TextDirection.ltr),
          const SizedBox(height: 8),
          TextField(controller: _ar, decoration: InputDecoration(labelText: s.nameAr), textDirection: TextDirection.rtl),
          const SizedBox(height: 8),
          TextField(controller: _dEn, decoration: InputDecoration(labelText: s.descriptionEn), textDirection: TextDirection.ltr, maxLines: 3),
          const SizedBox(height: 8),
          TextField(controller: _dAr, decoration: InputDecoration(labelText: s.descriptionAr), textDirection: TextDirection.rtl, maxLines: 3),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          onPressed: () => _en.text.trim().isEmpty || _ar.text.trim().isEmpty
              ? null
              : Navigator.pop(context, {
                  'id': widget.category.id,
                  'name_en': _en.text.trim(),
                  'name_ar': _ar.text.trim(),
                  'description_en': _dEn.text.trim(),
                  'description_ar': _dAr.text.trim(),
                }),
          child: Text(s.save),
        ),
      ],
    );
  }
}

// ---- Visit codes ------------------------------------------------------------

class AdminCodesScreen extends ConsumerStatefulWidget {
  const AdminCodesScreen({super.key});

  @override
  ConsumerState<AdminCodesScreen> createState() => _AdminCodesScreenState();
}

class _AdminCodesScreenState extends ConsumerState<AdminCodesScreen> {
  int _count = 1;
  int _validHours = 24;
  int _sessionMinutes = 480;
  final _label = TextEditingController();
  bool _busy = false;
  List<String> _generated = const [];
  int _listVersion = 0;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final s = AppStrings.of(context);
    setState(() => _busy = true);
    try {
      final r = await ref.read(adminRepositoryProvider).generateCodes(count: _count, validHours: _validHours, sessionMinutes: _sessionMinutes, label: _label.text.trim());
      setState(() {
        _generated = [for (final c in r.codes) c.code];
        _listVersion++;
      });
    } on Object catch (e) {
      if (mounted) showMessage(context, s.failureOf(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    Widget stepper(String label, int value, List<int> options, ValueChanged<int> onChanged) => DropdownButtonFormField<int>(
          initialValue: value,
          decoration: InputDecoration(labelText: label),
          items: [for (final o in options) DropdownMenuItem(value: o, child: Text('$o'))],
          onChanged: (v) => onChanged(v ?? value),
        );

    return AdminScaffold(
      title: s.adminCodes,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(s.generateCodes, style: context.text.titleMedium),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: stepper(s.codeCount, _count, const [1, 5, 10, 25, 50, 100], (v) => setState(() => _count = v))),
                  const SizedBox(width: 10),
                  Expanded(child: stepper(s.codeValidHours, _validHours, const [2, 8, 24, 72, 168], (v) => setState(() => _validHours = v))),
                ]),
                const SizedBox(height: 10),
                stepper(s.sessionMinutes, _sessionMinutes, const [60, 120, 240, 480, 720, 1440], (v) => setState(() => _sessionMinutes = v)),
                const SizedBox(height: 10),
                TextField(controller: _label, maxLength: 80, decoration: InputDecoration(labelText: s.codeLabel)),
                FilledButton.icon(
                  onPressed: _busy ? null : _generate,
                  icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add_card_rounded),
                  label: Text(s.generateCodes),
                ),
              ]),
            ),
          ),
          if (_generated.isNotEmpty) ...[
            const SizedBox(height: 12),
            NoticeBanner(message: s.generatedCodesNote, tone: NoticeTone.warning, icon: Icons.warning_amber_rounded),
            const SizedBox(height: 8),
            Card(
              child: Column(children: [
                for (final c in _generated)
                  ListTile(
                    dense: true,
                    title: SelectableText(c, style: context.text.titleMedium?.copyWith(letterSpacing: 2, fontFeatures: const [FontFeature.tabularFigures()]), textDirection: TextDirection.ltr),
                    trailing: IconButton(tooltip: s.copied, icon: const Icon(Icons.copy_rounded), onPressed: () {
                      Clipboard.setData(ClipboardData(text: c));
                      showMessage(context, s.copied);
                    }),
                  ),
                TextButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _generated.join('\n')));
                    showMessage(context, s.copied);
                  },
                  icon: const Icon(Icons.copy_all_rounded),
                  label: Text(s.copyAll),
                ),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 600,
            child: AsyncList<List<Map<String, dynamic>>>(
              key: ValueKey(_listVersion),
              load: () => ref.read(adminRepositoryProvider).listCodes(),
              builder: (context, codes, reload) => codes.isEmpty
                  ? EmptyState(icon: Icons.confirmation_number_outlined, title: s.nothingHere)
                  : ListView(children: [
                      for (final c in codes)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: _CodeStatusIcon(status: c['status'] as String?),
                            title: Text('••••••••${c['code_hint'] ?? ''}${(c['label'] as String?)?.isNotEmpty == true ? ' · ${c['label']}' : ''}', textDirection: TextDirection.ltr),
                            subtitle: Text('${_statusLabel(s, c['status'] as String?)} · ${_date(s, c['expires_at'])}'),
                            trailing: c['status'] == 'unused' || c['status'] == 'used'
                                ? TextButton(
                                    onPressed: () async {
                                      if (!await confirmDialog(context, s.revokeCodeConfirm) || !context.mounted) return;
                                      await runAdminAction(context, () => ref.read(adminRepositoryProvider).revokeCode(c['id'] as String), success: s.codeRevokedLabel);
                                      reload();
                                    },
                                    child: Text(s.revoke),
                                  )
                                : null,
                          ),
                        ),
                    ]),
            ),
          ),
        ],
      ),
    );
  }
}

String _statusLabel(AppStrings s, String? status) => switch (status) {
      'used' => s.codeUsedLabel,
      'expired' => s.codeExpiredLabel,
      'revoked' => s.codeRevokedLabel,
      _ => s.codeUnused,
    };

class _CodeStatusIcon extends StatelessWidget {
  const _CodeStatusIcon({required this.status});
  final String? status;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (icon, color) = switch (status) {
      'used' => (Icons.how_to_reg_rounded, p.turquoise),
      'expired' => (Icons.timer_off_outlined, context.colors.outline),
      'revoked' => (Icons.block_rounded, context.colors.error),
      _ => (Icons.confirmation_number_outlined, p.gold),
    };
    return Icon(icon, color: color);
  }
}

// ---- Floors & halls ---------------------------------------------------------

class AdminMapScreen extends ConsumerWidget {
  const AdminMapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final data = ref.watch(mapControllerProvider).data;
    final repo = ref.read(adminRepositoryProvider);
    Future<void> reload() => ref.read(mapControllerProvider.notifier).refresh();

    return AdminScaffold(
      title: s.adminMap,
      fab: FloatingActionButton.extended(
        icon: const Icon(Icons.add_rounded),
        label: Text(s.add),
        onPressed: () async {
          final kind = await showModalBottomSheet<String>(
            context: context,
            showDragHandle: true,
            builder: (ctx) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ListTile(leading: const Icon(Icons.layers_outlined), title: Text(s.newFloor), onTap: () => Navigator.pop(ctx, 'floor')),
                ListTile(leading: const Icon(Icons.meeting_room_outlined), title: Text(s.newHall), onTap: () => Navigator.pop(ctx, 'hall')),
                ListTile(leading: const Icon(Icons.route_outlined), title: Text(s.newConnection), onTap: () => Navigator.pop(ctx, 'connection')),
              ]),
            ),
          );
          if (kind == null || !context.mounted) return;
          final row = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _MapRowDialog(kind: kind, data: data));
          if (row == null || !context.mounted) return;
          await runAdminAction(context, () async {
            switch (kind) {
              case 'floor':
                await repo.saveFloor(row);
              case 'hall':
                await repo.saveHall(row);
              case 'connection':
                await repo.saveConnection(row);
            }
            await reload();
          });
        },
      ),
      body: RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            NoticeBanner(message: s.mapNoOfficialPlanBody, icon: Icons.info_outline_rounded),
            for (final f in data.floors) ...[
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: Text('${f.name(s)} (${f.id})', style: context.text.titleMedium)),
                if (f.verified) Icon(Icons.verified_rounded, color: context.palette.verified),
                IconButton(
                  tooltip: s.delete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () async {
                    if (!await confirmDialog(context, '${s.delete} ${f.id}?') || !context.mounted) return;
                    await runAdminAction(context, () async {
                      await repo.deleteFloor(f.id);
                      await reload();
                    });
                  },
                ),
              ]),
              for (final h in data.hallsOn(f.id))
                Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    leading: Icon(h.verified ? Icons.verified_rounded : Icons.help_outline_rounded, color: h.verified ? context.palette.verified : context.palette.unverified),
                    title: Text(h.name(s)),
                    subtitle: Text([h.id, if (h.rect != null) '(${h.rect!.x}, ${h.rect!.y}, ${h.rect!.width}×${h.rect!.height} m)', if (h.qrCode != null) h.qrCode!].join(' · '), textDirection: TextDirection.ltr),
                    onTap: () async {
                      final row = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _MapRowDialog(kind: 'hall', data: data, hall: h));
                      if (row == null || !context.mounted) return;
                      await runAdminAction(context, () async {
                        await repo.saveHall(row);
                        await reload();
                      });
                    },
                    trailing: IconButton(
                      tooltip: s.delete,
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
                        if (!await confirmDialog(context, '${s.delete} ${h.id}?') || !context.mounted) return;
                        await runAdminAction(context, () async {
                          await repo.deleteHall(h.id);
                          await reload();
                        });
                      },
                    ),
                  ),
                ),
            ],
            if (data.connections.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(s.routeTo, style: context.text.titleMedium),
              for (final c in data.connections)
                ListTile(
                  leading: Icon(c.verified ? Icons.verified_rounded : Icons.help_outline_rounded, color: c.verified ? context.palette.verified : context.palette.unverified),
                  title: Text('${data.hall(c.fromHallId)?.name(s) ?? c.fromHallId} ↔ ${data.hall(c.toHallId)?.name(s) ?? c.toHallId}'),
                  subtitle: Text([c.connectionType, if (c.distanceM != null) '${c.distanceM} m', if (c.wheelchairAccessible) s.stepFree].join(' · ')),
                  trailing: IconButton(
                    tooltip: s.delete,
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => runAdminAction(context, () async {
                      await repo.deleteConnection(c.fromHallId, c.toHallId);
                      await reload();
                    }),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MapRowDialog extends StatefulWidget {
  const _MapRowDialog({required this.kind, required this.data, this.hall});
  final String kind;
  final MuseumMapData data;
  final MuseumHall? hall;

  @override
  State<_MapRowDialog> createState() => _MapRowDialogState();
}

class _MapRowDialogState extends State<_MapRowDialog> {
  late final _id = TextEditingController(text: widget.hall?.id ?? '');
  late final _en = TextEditingController(text: widget.hall?.nameEn ?? '');
  late final _ar = TextEditingController(text: widget.hall?.nameAr ?? '');
  late final _x = TextEditingController(text: widget.hall?.rect?.x.toString() ?? '');
  late final _y = TextEditingController(text: widget.hall?.rect?.y.toString() ?? '');
  late final _w = TextEditingController(text: widget.hall?.rect?.width.toString() ?? '');
  late final _h = TextEditingController(text: widget.hall?.rect?.height.toString() ?? '');
  late final _qr = TextEditingController(text: widget.hall?.qrCode ?? '');
  final _sort = TextEditingController(text: '0');
  final _distance = TextEditingController();
  late String? _floor = widget.hall?.floorId ?? widget.data.floors.firstOrNull?.id;
  String? _from;
  String? _to;
  String _type = 'walkway';
  late bool _verified = widget.hall?.verified ?? false;
  late bool _stepFree = widget.hall?.wheelchairAccessible ?? false;
  String? _error;

  static final _idPattern = RegExp(r'^[a-z0-9][a-z0-9-]{1,79}$');

  Map<String, dynamic>? _build(AppStrings s) {
    double? n(TextEditingController c) => c.text.trim().isEmpty ? null : double.tryParse(c.text.trim());
    switch (widget.kind) {
      case 'connection':
        if (_from == null || _to == null || _from == _to) return null;
        return {'from_hall_id': _from, 'to_hall_id': _to, 'distance_m': n(_distance), 'connection_type': _type, 'wheelchair_accessible': _stepFree, 'verified': _verified};
      case 'floor':
        if (!_idPattern.hasMatch(_id.text.trim()) || _en.text.trim().isEmpty || _ar.text.trim().isEmpty) return null;
        return {'id': _id.text.trim(), 'name_en': _en.text.trim(), 'name_ar': _ar.text.trim(), 'sort_order': int.tryParse(_sort.text) ?? 0, 'verified': _verified};
      default:
        if (!_idPattern.hasMatch(_id.text.trim()) || _en.text.trim().isEmpty || _ar.text.trim().isEmpty) return null;
        return {
          'id': _id.text.trim(),
          'floor_id': _floor,
          'name_en': _en.text.trim(),
          'name_ar': _ar.text.trim(),
          'x_m': n(_x),
          'y_m': n(_y),
          'width_m': n(_w),
          'height_m': n(_h),
          'qr_code': _qr.text.trim().isEmpty ? null : _qr.text.trim().toUpperCase(),
          'wheelchair_accessible': _stepFree,
          'verified': _verified,
        };
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final halls = widget.data.halls;
    final kindTitle = switch (widget.kind) { 'floor' => s.newFloor, 'connection' => s.newConnection, _ => widget.hall == null ? s.newHall : s.edit };
    return AlertDialog(
      title: Text(kindTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.kind == 'connection') ...[
              DropdownButtonFormField<String>(initialValue: _from, isExpanded: true, decoration: InputDecoration(labelText: s.hall), items: [for (final h in halls) DropdownMenuItem(value: h.id, child: Text(h.name(s)))], onChanged: (v) => setState(() => _from = v)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(initialValue: _to, isExpanded: true, decoration: InputDecoration(labelText: s.hall), items: [for (final h in halls) DropdownMenuItem(value: h.id, child: Text(h.name(s)))], onChanged: (v) => setState(() => _to = v)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(initialValue: _type, decoration: const InputDecoration(labelText: 'Type'), items: [for (final t in const ['walkway', 'stairs', 'elevator', 'ramp', 'escalator']) DropdownMenuItem(value: t, child: Text(t))], onChanged: (v) => setState(() => _type = v ?? _type)),
              const SizedBox(height: 8),
              TextField(controller: _distance, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: s.distanceMeters)),
            ] else ...[
              TextField(controller: _id, enabled: widget.hall == null, decoration: InputDecoration(labelText: s.artifactId), textDirection: TextDirection.ltr),
              const SizedBox(height: 8),
              TextField(controller: _en, decoration: InputDecoration(labelText: s.nameEn), textDirection: TextDirection.ltr),
              const SizedBox(height: 8),
              TextField(controller: _ar, decoration: InputDecoration(labelText: s.nameAr), textDirection: TextDirection.rtl),
              const SizedBox(height: 8),
              if (widget.kind == 'floor')
                TextField(controller: _sort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '#'))
              else ...[
                DropdownButtonFormField<String>(initialValue: _floor, decoration: InputDecoration(labelText: s.floor), items: [for (final f in widget.data.floors) DropdownMenuItem(value: f.id, child: Text(f.name(s)))], onChanged: (v) => setState(() => _floor = v)),
                const SizedBox(height: 8),
                Text(s.coordinatesHint, style: context.text.bodySmall),
                Row(children: [
                  for (final c in [_x, _y, _w, _h])
                    Expanded(child: Padding(padding: const EdgeInsets.all(2), child: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true)))),
                ]),
                const SizedBox(height: 8),
                TextField(controller: _qr, decoration: InputDecoration(labelText: s.qrCodeField), textDirection: TextDirection.ltr),
              ],
            ],
            if (widget.kind != 'floor') SwitchListTile(contentPadding: EdgeInsets.zero, value: _stepFree, onChanged: (v) => setState(() => _stepFree = v), title: Text(s.stepFree)),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: _verified, onChanged: (v) => setState(() => _verified = v), title: Text(s.verifiedToggle)),
            if (_error != null) Text(_error!, style: TextStyle(color: context.colors.error)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          onPressed: () {
            final row = _build(s);
            if (row == null) {
              setState(() => _error = s.invalidId);
              return;
            }
            Navigator.pop(context, row);
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}

// ---- Donations ----------------------------------------------------------------

class AdminDonationsScreen extends ConsumerWidget {
  const AdminDonationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    return AdminScaffold(
      title: s.adminDonations,
      body: AsyncList<List<Map<String, dynamic>>>(
        load: () => ref.read(adminRepositoryProvider).donations(),
        builder: (context, rows, _) => rows.isEmpty
            ? EmptyState(icon: Icons.volunteer_activism_outlined, title: s.noDonations)
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: rows.length,
                itemBuilder: (_, i) {
                  final d = rows[i];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text('${d['amount_egp']} ${d['currency'] ?? 'EGP'} · ${d['purpose']}'),
                      subtitle: Text('${d['payment_status']}${d['is_sandbox'] == true ? ' · ${s.sandboxLabel}' : ''} · ${_date(s, d['created_at'])}'),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

// ---- Activity -----------------------------------------------------------------

class AdminActivityScreen extends ConsumerWidget {
  const AdminActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    return AdminScaffold(
      title: s.adminActivity,
      body: AsyncList<List<Map<String, dynamic>>>(
        load: () => ref.read(adminRepositoryProvider).activity(),
        builder: (context, events, _) => events.isEmpty
            ? EmptyState(icon: Icons.history_rounded, title: s.nothingHere)
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: events.length,
                itemBuilder: (_, i) {
                  final e = events[i];
                  final event = e['event'] as String? ?? '';
                  final bad = event.startsWith('redeem_') && event != 'redeem_authorized' || event == 'session_rejected';
                  return ListTile(
                    dense: true,
                    leading: Icon(bad ? Icons.gpp_maybe_outlined : Icons.check_circle_outline, color: bad ? context.colors.error : context.palette.turquoise),
                    title: Text(event, textDirection: TextDirection.ltr),
                    subtitle: Text('${_date(s, e['created_at'])}${e['client_fingerprint'] == null ? '' : ' · #${(e['client_fingerprint'] as String).substring(0, 8)}'}'),
                  );
                },
              ),
      ),
    );
  }
}

// ---- Announcements ------------------------------------------------------------

class AdminNotificationsScreen extends ConsumerStatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  ConsumerState<AdminNotificationsScreen> createState() => _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends ConsumerState<AdminNotificationsScreen> {
  int _version = 0;

  Future<void> _create() async {
    final row = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => const _NotificationDialog());
    if (row == null || !mounted) return;
    await runAdminAction(context, () => ref.read(adminRepositoryProvider).saveNotification(row));
    setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return AdminScaffold(
      title: s.adminNotifications,
      fab: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add_rounded), label: Text(s.newAnnouncement)),
      body: AsyncList<List<Map<String, dynamic>>>(
        key: ValueKey(_version),
        load: () => ref.read(adminRepositoryProvider).notifications(),
        builder: (context, rows, reload) => rows.isEmpty
            ? EmptyState(icon: Icons.campaign_outlined, title: s.noNotifications)
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: rows.length,
                itemBuilder: (_, i) {
                  final n = rows[i];
                  final published = n['published_at'] != null;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(s.pick(n['title_en'] as String? ?? '', n['title_ar'] as String? ?? '')),
                      subtitle: Text(published ? '${s.published} · ${_date(s, n['published_at'])}' : s.draft),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (!published)
                          IconButton(
                            tooltip: s.publishNow,
                            icon: const Icon(Icons.send_rounded),
                            onPressed: () async {
                              await runAdminAction(context, () => ref.read(adminRepositoryProvider).saveNotification({...n, 'published_at': DateTime.now().toUtc().toIso8601String()}));
                              reload();
                            },
                          ),
                        IconButton(
                          tooltip: s.delete,
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () async {
                            if (!await confirmDialog(context, '${s.delete}?') || !context.mounted) return;
                            await runAdminAction(context, () => ref.read(adminRepositoryProvider).deleteNotification(n['id'] as String));
                            reload();
                          },
                        ),
                      ]),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _NotificationDialog extends StatefulWidget {
  const _NotificationDialog();

  @override
  State<_NotificationDialog> createState() => _NotificationDialogState();
}

class _NotificationDialogState extends State<_NotificationDialog> {
  final _tEn = TextEditingController();
  final _tAr = TextEditingController();
  final _bEn = TextEditingController();
  final _bAr = TextEditingController();
  String _kind = 'announcement';
  bool _publish = true;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return AlertDialog(
      title: Text(s.newAnnouncement),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(initialValue: _kind, items: [for (final k in const ['announcement', 'exhibition', 'closure', 'event']) DropdownMenuItem(value: k, child: Text(k))], onChanged: (v) => setState(() => _kind = v ?? _kind)),
            TextField(controller: _tEn, decoration: InputDecoration(labelText: s.titleEn), textDirection: TextDirection.ltr),
            TextField(controller: _tAr, decoration: InputDecoration(labelText: s.titleAr), textDirection: TextDirection.rtl),
            TextField(controller: _bEn, decoration: InputDecoration(labelText: s.bodyEn), textDirection: TextDirection.ltr, maxLines: 3),
            TextField(controller: _bAr, decoration: InputDecoration(labelText: s.bodyAr), textDirection: TextDirection.rtl, maxLines: 3),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: _publish, onChanged: (v) => setState(() => _publish = v), title: Text(s.publishNow)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          onPressed: () {
            if (_tEn.text.trim().isEmpty || _tAr.text.trim().isEmpty) return;
            Navigator.pop(context, {
              'title_en': _tEn.text.trim(),
              'title_ar': _tAr.text.trim(),
              'body_en': _bEn.text.trim(),
              'body_ar': _bAr.text.trim(),
              'kind': _kind,
              'published_at': _publish ? DateTime.now().toUtc().toIso8601String() : null,
            });
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}

// ---- Staff roles --------------------------------------------------------------

class AdminStaffScreen extends ConsumerStatefulWidget {
  const AdminStaffScreen({super.key});

  @override
  ConsumerState<AdminStaffScreen> createState() => _AdminStaffScreenState();
}

class _AdminStaffScreenState extends ConsumerState<AdminStaffScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  String _role = 'moderator';
  int _version = 0;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    if (!ref.watch(staffProvider).isAdmin) {
      return AdminScaffold(title: s.adminStaff, body: EmptyState(icon: Icons.lock_outline_rounded, title: s.adminOnly));
    }
    return AdminScaffold(
      title: s.adminStaff,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(s.grantRole, style: context.text.titleMedium),
                const SizedBox(height: 8),
                TextField(controller: _name, decoration: InputDecoration(labelText: s.profile)),
                const SizedBox(height: 8),
                TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: s.email), textDirection: TextDirection.ltr),
                const SizedBox(height: 8),
                TextField(
                  controller: _password,
                  obscureText: true,
                  decoration: InputDecoration(labelText: s.password, helperText: s.staffEmailHint, helperMaxLines: 2),
                  textDirection: TextDirection.ltr,
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: [ButtonSegment(value: 'moderator', label: Text(s.roleStaff)), ButtonSegment(value: 'admin', label: Text(s.roleAdmin))],
                  selected: {_role},
                  onSelectionChanged: (v) => setState(() => _role = v.first),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    if (!_email.text.contains('@')) return showMessage(context, s.invalidEmail, error: true);
                    if (_password.text.length < 8) return showMessage(context, s.passwordTooShort, error: true);
                    await runAdminAction(context, () => ref.read(adminRepositoryProvider).createOrGrantStaff(
                          email: _email.text.trim(),
                          password: _password.text,
                          role: _role,
                          fullName: _name.text.trim(),
                        ));
                    _password.clear();
                    setState(() => _version++);
                  },
                  child: Text(s.grantRole),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 500,
            child: AsyncList<List<Map<String, dynamic>>>(
              key: ValueKey(_version),
              load: () => ref.read(adminRepositoryProvider).listStaff(),
              builder: (context, staff, reload) => ListView(children: [
                for (final m in staff)
                  ListTile(
                    leading: Icon(m['role'] == 'admin' ? Icons.shield_rounded : Icons.badge_outlined, color: context.palette.gold),
                    title: Text('${m['email'] ?? m['user_id']}', textDirection: TextDirection.ltr),
                    subtitle: Text(m['role'] == 'admin' ? s.roleAdmin : s.roleStaff),
                    trailing: TextButton(
                      onPressed: () async {
                        if (!await confirmDialog(context, '${s.revoke}?') || !context.mounted) return;
                        await runAdminAction(context, () => ref.read(adminRepositoryProvider).revokeRole(userId: m['user_id'] as String, role: m['role'] as String));
                        reload();
                      },
                      child: Text(s.revoke),
                    ),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
