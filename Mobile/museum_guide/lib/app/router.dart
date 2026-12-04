import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/access/application/access_controller.dart';
import '../features/access/presentation/access_screen.dart';
import '../features/access/presentation/splash_screen.dart';
import '../features/admin/application/staff_controller.dart';
import '../features/admin/presentation/admin_screens.dart';
import '../features/admin/presentation/admin_artifact_editor.dart';
import '../features/admin/presentation/staff_login_screen.dart';
import '../features/ai_companion/presentation/companion_screen.dart';
import '../features/ar_viewer/presentation/model_viewer_screen.dart';
import '../features/artifacts/presentation/artifact_detail_screen.dart';
import '../features/categories/presentation/category_screen.dart';
import '../features/donations/presentation/donation_screens.dart';
import '../features/favorites/presentation/favorites_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/journey/presentation/journey_screen.dart';
import '../features/museum_map/presentation/map_screen.dart';
import '../features/notifications/presentation/notifications_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/scanner/presentation/scanner_screen.dart';
import '../features/search/presentation/search_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import 'shell.dart';

const _publicLocations = {'/access', '/staff/login'};

/// Route guard. Pure so it can be unit-tested.
///
/// * Visitors need a server-validated museum session for every app screen.
/// * `/admin/**` needs a staff role (re-checked server-side for every action).
/// * Staff sign-in is reachable without a visit code.
String? guardRedirect({
  required AccessStatus access,
  required bool isStaff,
  required bool staffLoading,
  required Uri uri,
}) {
  final path = uri.path;
  if (path.startsWith('/admin')) {
    if (staffLoading) return null;
    return isStaff ? null : '/staff/login?from=${Uri.encodeComponent(uri.toString())}';
  }
  if (_publicLocations.contains(path)) {
    if (path == '/access' && access == AccessStatus.granted) return '/';
    return null;
  }
  switch (access) {
    case AccessStatus.checking:
      if (path == '/splash') return null;
      return '/splash?from=${Uri.encodeComponent(uri.toString())}';
    case AccessStatus.denied:
      return '/access';
    case AccessStatus.granted:
      if (path == '/splash') {
        final from = uri.queryParameters['from'];
        return safeReturnPath(from) ?? '/';
      }
      return null;
  }
}

/// Only same-app paths are allowed as post-login destinations (no open redirects).
String? safeReturnPath(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) return null;
  if (from.startsWith('/splash') || from.startsWith('/access')) return null;
  return from;
}

class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(accessControllerProvider.select((s) => s.status), (_, _) => notifyListeners());
    ref.listen(staffProvider.select((s) => (s.isStaff, s.loading)), (_, _) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  ref.onDispose(refresh.dispose);
  final rootKey = GlobalKey<NavigatorState>();

  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final access = ref.read(accessControllerProvider);
      final staff = ref.read(staffProvider);
      return guardRedirect(access: access.status, isStaff: staff.isStaff, staffLoading: staff.loading, uri: state.uri);
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/access', builder: (_, _) => const AccessScreen()),
      GoRoute(path: '/staff/login', builder: (_, s) => StaffLoginScreen(from: safeReturnPath(s.uri.queryParameters['from']))),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/favorites', builder: (_, _) => const FavoritesScreen())]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/map', builder: (_, s) => MapScreen(focusArtifactId: s.uri.queryParameters['artifact'])),
          ]),
          StatefulShellBranch(routes: [GoRoute(path: '/journey', builder: (_, _) => const JourneyScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen())]),
        ],
      ),
      GoRoute(parentNavigatorKey: rootKey, path: '/search', builder: (_, s) => SearchScreen(initialQuery: s.uri.queryParameters['q'] ?? '')),
      GoRoute(parentNavigatorKey: rootKey, path: '/category/:id', builder: (_, s) => CategoryScreen(categoryId: s.pathParameters['id']!)),
      GoRoute(parentNavigatorKey: rootKey, path: '/artifact/:id', builder: (_, s) => ArtifactDetailScreen(artifactId: s.pathParameters['id']!)),
      GoRoute(parentNavigatorKey: rootKey, path: '/artifact/:id/3d', builder: (_, s) => ModelViewerScreen(artifactId: s.pathParameters['id']!)),
      GoRoute(parentNavigatorKey: rootKey, path: '/scan', builder: (_, _) => const ScannerScreen()),
      GoRoute(parentNavigatorKey: rootKey, path: '/companion', builder: (_, s) => CompanionScreen(artifactId: s.uri.queryParameters['artifact'])),
      GoRoute(parentNavigatorKey: rootKey, path: '/donate', builder: (_, _) => const DonationScreen()),
      GoRoute(parentNavigatorKey: rootKey, path: '/donate/history', builder: (_, _) => const DonationHistoryScreen()),
      GoRoute(parentNavigatorKey: rootKey, path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(parentNavigatorKey: rootKey, path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(parentNavigatorKey: rootKey, path: '/admin', builder: (_, _) => const AdminDashboardScreen(), routes: [
        GoRoute(path: 'artifacts', builder: (_, _) => const AdminArtifactsScreen()),
        GoRoute(path: 'artifacts/new', builder: (_, _) => const AdminArtifactEditor()),
        GoRoute(path: 'artifacts/:id', builder: (_, s) => AdminArtifactEditor(artifactId: s.pathParameters['id'])),
        GoRoute(path: 'categories', builder: (_, _) => const AdminCategoriesScreen()),
        GoRoute(path: 'codes', builder: (_, _) => const AdminCodesScreen()),
        GoRoute(path: 'map', builder: (_, _) => const AdminMapScreen()),
        GoRoute(path: 'donations', builder: (_, _) => const AdminDonationsScreen()),
        GoRoute(path: 'activity', builder: (_, _) => const AdminActivityScreen()),
        GoRoute(path: 'notifications', builder: (_, _) => const AdminNotificationsScreen()),
        GoRoute(path: 'staff', builder: (_, _) => const AdminStaffScreen()),
      ]),
    ],
    errorBuilder: (context, state) => const ArtifactDetailScreen(artifactId: ''),
  );
});
