import 'package:flutter/foundation.dart';

import '../../../app/localization/app_strings.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/network/api_client.dart';

@immutable
class ChatMessage {
  const ChatMessage({required this.fromUser, required this.text, this.artifactIds = const [], this.isError = false});

  final bool fromUser;
  final String text;
  final List<String> artifactIds;
  final bool isError;
}

/// Talks to POST /api/companion/ask. The AI key stays on the server; the visit
/// token proves an active museum session.
class CompanionRepository {
  CompanionRepository(this._client);
  final ApiClient _client;

  Future<ChatMessage> ask({
    required String sessionToken,
    required String message,
    required AppLocale locale,
    required List<ChatMessage> history,
    String? artifactId,
  }) async {
    final data = (await _client.ok(_client.post(
      '/api/companion/ask',
      session: sessionToken,
      body: {
        'message': message,
        'locale': locale.code,
        'artifact_id': ?artifactId,
        'history': [
          for (final m in history.where((m) => !m.isError))
            {'role': m.fromUser ? 'user' : 'assistant', 'content': m.text},
        ],
      },
    )))
        .map;
    final answer = data['answer'];
    if (answer is! String || answer.trim().isEmpty) throw const AppFailure(FailureCode.aiUnavailable);
    return ChatMessage(
      fromUser: false,
      // Strip the [artifact-id] markers; they are rendered as chips instead.
      text: answer.replaceAll(RegExp(r'\s*\[[a-z0-9-]{2,80}\]'), ''),
      artifactIds: List<String>.from((data['artifact_ids'] as List?) ?? const []),
    );
  }
}
