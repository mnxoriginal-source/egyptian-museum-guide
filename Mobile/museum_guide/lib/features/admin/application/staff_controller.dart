import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/errors/app_failure.dart';

@immutable
class StaffState {
  const StaffState({this.email, this.roles = const {}, this.loading = false});

  final String? email;

  /// API role names: "Admin", "Staff".
  final Set<String> roles;
  final bool loading;

  bool get isAdmin => roles.contains('Admin');
  bool get isStaff => isAdmin || roles.contains('Staff');
}

/// Staff authentication (email + password against /api/auth/login).
///
/// The UI only uses [StaffState] to decide what to show; every privileged action is
/// re-checked by the API's role policies, so hiding a button is never the protection.
class StaffController extends Notifier<StaffState> {
  static const storageKey = 'staff_token.v1';

  @override
  StaffState build() {
    Future.microtask(_restore);
    return const StaffState(loading: true);
  }

  Future<void> _restore() async {
    final store = ref.read(secureStoreProvider);
    final token = await store.read(storageKey);
    if (token == null || !ref.read(appConfigProvider).isBackendConfigured) {
      if (ref.mounted) state = const StaffState();
      return;
    }
    ref.read(staffTokenProvider).token = token;
    try {
      final api = ref.read(apiClientProvider);
      final me = await api.ok(api.get('/api/auth/me', staff: true));
      if (!ref.mounted) return;
      state = StaffState(email: me.map['email'] as String?, roles: {...?(me.map['roles'] as List?)?.cast<String>()});
    } on AppFailure catch (f) {
      // Expired or revoked token: forget it. Network problems keep it for later.
      if (f.code == FailureCode.signInRequired || f.code == FailureCode.forbidden) await _forget();
      if (ref.mounted) state = const StaffState();
    }
  }

  Future<void> signIn(String email, String password) async {
    state = const StaffState(loading: true);
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.post('/api/auth/login', body: {'email': email.trim(), 'password': password});
      if (!res.ok) {
        final code = res.map['error'] as String?;
        throw code == 'not_staff'
            ? const AppFailure(FailureCode.forbidden, 'not_staff')
            : AppFailure.fromServer(code == null && res.status == 401 ? 'invalid_credentials' : code, httpStatus: res.status);
      }
      final token = res.map['access_token'] as String;
      final user = res.map['user'] as Map<String, dynamic>;
      ref.read(staffTokenProvider).token = token;
      await ref.read(secureStoreProvider).write(storageKey, token);
      state = StaffState(email: user['email'] as String?, roles: {...?(user['roles'] as List?)?.cast<String>()});
    } on AppFailure {
      state = const StaffState();
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _forget();
    state = const StaffState();
  }

  Future<void> _forget() async {
    ref.read(staffTokenProvider).token = null;
    await ref.read(secureStoreProvider).delete(storageKey);
  }
}

final staffProvider = NotifierProvider<StaffController, StaffState>(StaffController.new);
