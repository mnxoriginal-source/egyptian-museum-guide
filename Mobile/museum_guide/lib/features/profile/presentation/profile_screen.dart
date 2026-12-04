import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../access/application/access_controller.dart';
import '../../admin/application/staff_controller.dart';
import '../../favorites/application/favorites_controller.dart';
import '../../journey/application/progress_controller.dart';

/// Visit profile: the current visit session, sync identity and staff status.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final access = ref.watch(accessControllerProvider);
    final staff = ref.watch(staffProvider);
    final favorites = ref.watch(favoritesProvider);
    final progress = ref.watch(progressProvider);
    final session = access.session;

    return Scaffold(
      appBar: AppBar(title: Text(s.profile)),
      body: ReadableWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Column(children: [
                ListTile(
                  leading: Icon(Icons.confirmation_number_outlined, color: context.palette.gold),
                  title: Text(s.visit),
                  subtitle: session == null
                      ? Text(s.visitEnded)
                      : Text(s.visitValidUntil(DateFormat.jm(s.locale.code).format(session.expiresAt.toLocal()))),
                  trailing: access.offlineGrace ? Icon(Icons.cloud_off_rounded, semanticLabel: s.offlineBanner, color: context.colors.onSurfaceVariant) : null,
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.favorite_border_rounded),
                  title: Text(s.favorites),
                  trailing: Text('${favorites.ids.length}'),
                  subtitle: Text(favorites.synced ? s.favoritesSynced : s.favoritesLocal),
                ),
                ListTile(
                  leading: const Icon(Icons.explore_outlined),
                  title: Text(s.explorationProgress),
                  trailing: Text('${progress.visited.length}'),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: Text(staff.isStaff ? (staff.isAdmin ? s.roleAdmin : s.roleStaff) : s.staffSignIn),
                subtitle: staff.email == null ? null : Text(staff.email!, textDirection: TextDirection.ltr),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(staff.isStaff ? '/admin' : '/staff/login'),
              ),
            ),
            if (staff.isStaff) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(onPressed: () => ref.read(staffProvider.notifier).signOut(), icon: const Icon(Icons.logout_rounded), label: Text(s.signOut)),
            ],
          ],
        ),
      ),
    );
  }
}
