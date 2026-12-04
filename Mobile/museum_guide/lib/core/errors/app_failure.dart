/// Every failure the UI can show maps to one of these codes, and every code has
/// an Arabic and English message in `AppStrings.failure`.
enum FailureCode {
  network,
  timeout,
  backendNotConfigured,
  invalidCode,
  codeUsed,
  codeExpired,
  codeRevoked,
  rateLimited,
  sessionMissing,
  sessionExpired,
  sessionRevoked,
  sessionInvalid,
  signInRequired,
  invalidCredentials,
  accountLocked,
  forbidden,
  notFound,
  invalidInput,
  qrUnrecognized,
  aiUnavailable,
  aiNotConfigured,
  paymentUnavailable,
  storage,
  unknown,
}

class AppFailure implements Exception {
  const AppFailure(this.code, [this.detail]);

  final FailureCode code;

  /// Developer-facing detail; never shown to visitors.
  final String? detail;

  bool get endsVisit =>
      code == FailureCode.sessionExpired ||
      code == FailureCode.sessionRevoked ||
      code == FailureCode.sessionInvalid ||
      code == FailureCode.sessionMissing;

  /// Maps the `error`/`status` strings returned by the Edge Functions.
  static AppFailure fromServer(String? code, {int? httpStatus}) {
    switch (code) {
      case 'invalid':
        return const AppFailure(FailureCode.invalidCode);
      case 'used':
        return const AppFailure(FailureCode.codeUsed);
      case 'expired':
        return const AppFailure(FailureCode.codeExpired);
      case 'revoked':
        return const AppFailure(FailureCode.codeRevoked);
      case 'rate_limited':
        return const AppFailure(FailureCode.rateLimited);
      case 'session_missing':
        return const AppFailure(FailureCode.sessionMissing);
      case 'session_expired':
        return const AppFailure(FailureCode.sessionExpired);
      case 'session_revoked':
        return const AppFailure(FailureCode.sessionRevoked);
      case 'session_invalid':
        return const AppFailure(FailureCode.sessionInvalid);
      case 'sign_in_required':
      case 'staff_sign_in_required':
        return const AppFailure(FailureCode.signInRequired);
      case 'forbidden':
        return const AppFailure(FailureCode.forbidden);
      case 'not_staff':
        return const AppFailure(FailureCode.forbidden, 'not_staff');
      case 'invalid_credentials':
        return const AppFailure(FailureCode.invalidCredentials);
      case 'account_locked':
        return const AppFailure(FailureCode.accountLocked);
      case 'not_found':
      case 'user_not_found':
        return const AppFailure(FailureCode.notFound);
      case 'unrecognized':
        return const AppFailure(FailureCode.qrUnrecognized);
      case 'invalid_parameters':
      case 'invalid_donation':
      case 'empty_message':
      case 'invalid_body':
      case 'cannot_revoke_self':
      case 'unsupported_file_type':
      case 'file_too_large':
      case 'empty_file':
      case 'qr_code_in_use':
      case 'invalid_id':
      case 'unknown_category':
      case 'unknown_hall':
      case 'invalid_coordinates':
      case 'weak_password':
      case 'invalid_role':
        return AppFailure(FailureCode.invalidInput, code);
      case 'ai_unavailable':
      case 'ai_credits_exhausted':
        return const AppFailure(FailureCode.aiUnavailable);
      case 'ai_not_configured':
        return const AppFailure(FailureCode.aiNotConfigured);
      case 'payment_provider_unavailable':
        return const AppFailure(FailureCode.paymentUnavailable);
      case 'server_not_configured':
        return const AppFailure(FailureCode.backendNotConfigured);
    }
    if (httpStatus == 401) return const AppFailure(FailureCode.signInRequired);
    if (httpStatus == 403) return const AppFailure(FailureCode.forbidden);
    if (httpStatus == 404) return const AppFailure(FailureCode.notFound);
    if (httpStatus == 429) return const AppFailure(FailureCode.rateLimited);
    return AppFailure(FailureCode.unknown, code ?? 'http_$httpStatus');
  }

  @override
  String toString() => 'AppFailure($code${detail == null ? '' : ', $detail'})';
}
