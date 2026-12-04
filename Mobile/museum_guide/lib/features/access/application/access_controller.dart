import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/errors/app_failure.dart';
import '../../../shared/models/visit_models.dart';
import '../data/access_repository.dart';

enum AccessStatus { checking, granted, denied }

@immutable
class AccessState {
  const AccessState({required this.status, this.session, this.failure, this.busy = false, this.offlineGrace = false});

  const AccessState.checking() : this(status: AccessStatus.checking);

  final AccessStatus status;
  final AccessSession? session;

  /// Why the visitor is on the access screen (expired, revoked, wrong code…).
  final AppFailure? failure;
  final bool busy;

  /// Access continues offline until the server-issued expiry; re-checked when online.
  final bool offlineGrace;

  bool get isGranted => status == AccessStatus.granted;
}

class AccessController extends Notifier<AccessState> {
  Timer? _timer;

  AccessRepository get _repo => ref.read(accessRepositoryProvider);

  @override
  AccessState build() {
    ref.onDispose(() => _timer?.cancel());
    Future.microtask(_restore);
    return const AccessState.checking();
  }

  Future<void> _restore() async {
    final stored = await _repo.readStored();
    if (stored == null) {
      state = const AccessState(status: AccessStatus.denied);
      return;
    }
    await _check(stored);
  }

  Future<void> _check(AccessSession session) async {
    SessionCheck result;
    try {
      result = await _repo.validate(session);
    } on AppFailure catch (f) {
      // A build without a backend cannot hold a real visit session.
      if (f.code == FailureCode.backendNotConfigured) {
        await _repo.clear();
        state = AccessState(status: AccessStatus.denied, failure: f);
        return;
      }
      // Transient server error: same grace as offline, until the server-issued
      // expiry; protected calls are still validated server-side.
      result = SessionCheck.offline;
    }
    switch (result) {
      case SessionCheck.active:
        state = AccessState(status: AccessStatus.granted, session: session);
        _schedule(session);
      case SessionCheck.offline:
        state = AccessState(status: AccessStatus.granted, session: session, offlineGrace: true);
        _schedule(session, recheckSoon: true);
      case SessionCheck.expired:
        await _deny(const AppFailure(FailureCode.sessionExpired));
      case SessionCheck.revoked:
        await _deny(const AppFailure(FailureCode.sessionRevoked));
      case SessionCheck.invalid:
        await _deny(const AppFailure(FailureCode.sessionInvalid));
    }
  }

  void _schedule(AccessSession session, {bool recheckSoon = false}) {
    _timer?.cancel();
    final untilExpiry = session.expiresAt.difference(DateTime.now());
    var next = recheckSoon ? const Duration(minutes: 1) : const Duration(minutes: 5);
    if (untilExpiry < next) next = untilExpiry.isNegative ? Duration.zero : untilExpiry;
    _timer = Timer(next, () => _check(session));
  }

  Future<void> _deny(AppFailure failure) async {
    _timer?.cancel();
    await _repo.clear();
    state = AccessState(status: AccessStatus.denied, failure: failure);
  }

  /// Re-validate now (app resumed, or a protected call reported the session ended).
  Future<void> revalidate() async {
    final session = state.session;
    if (session != null) await _check(session);
  }

  /// Called by repositories when the server rejects the visit token.
  Future<void> handleServerRejection(AppFailure failure) async {
    if (failure.endsVisit) await _deny(failure);
  }

  Future<bool> redeem(String code) async {
    state = AccessState(status: AccessStatus.denied, busy: true);
    try {
      final session = await _repo.redeem(code);
      state = AccessState(status: AccessStatus.granted, session: session);
      _schedule(session);
      return true;
    } on AppFailure catch (f) {
      state = AccessState(status: AccessStatus.denied, failure: f);
      return false;
    }
  }

  Future<void> startDevPreview() async {
    final session = await _repo.startDevPreview();
    state = AccessState(status: AccessStatus.granted, session: session);
  }

  Future<void> endVisit() async {
    final session = state.session;
    _timer?.cancel();
    if (session != null) await _repo.end(session);
    state = const AccessState(status: AccessStatus.denied);
  }

  void clearFailure() {
    if (state.failure != null) state = AccessState(status: state.status, session: state.session);
  }
}

final accessControllerProvider = NotifierProvider<AccessController, AccessState>(AccessController.new);
