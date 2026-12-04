import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../app/localization/app_strings.dart';
import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models/visit_models.dart';

/// Published announcements (GET /api/notifications).
final notificationsProvider = FutureProvider.autoDispose<List<MuseumNotification>>((ref) async {
  if (!ref.watch(appConfigProvider).isBackendConfigured) throw const AppFailure(FailureCode.backendNotConfigured);
  final api = ref.watch(apiClientProvider);
  final res = await api.ok(api.get('/api/notifications'));
  return [for (final r in res.list.whereType<Map<String, dynamic>>()) MuseumNotification.fromRow(r)];
});

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final list = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.notifications)),
      body: list.when(
        loading: () => const CenteredLoader(),
        error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(notificationsProvider)),
        data: (items) => items.isEmpty
            ? EmptyState(icon: Icons.notifications_none_rounded, title: s.noNotifications)
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(notificationsProvider),
                child: ReadableWidth(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final n = items[i];
                      return Card(
                        child: ListTile(
                          leading: Icon(switch (n.kind) {
                            'exhibition' => Icons.museum_rounded,
                            'closure' => Icons.do_not_disturb_on_outlined,
                            'event' => Icons.event_rounded,
                            _ => Icons.campaign_rounded,
                          }, color: context.palette.gold),
                          title: Text(n.title(s)),
                          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (n.body(s).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(n.body(s))),
                            if (n.publishedAt != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(DateFormat.yMMMd(s.locale.code).format(n.publishedAt!.toLocal()), style: context.text.labelSmall),
                              ),
                          ]),
                          isThreeLine: n.body(s).isNotEmpty,
                          onTap: n.artifactId == null ? null : () => context.push('/artifact/${n.artifactId}'),
                        ),
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }
}
