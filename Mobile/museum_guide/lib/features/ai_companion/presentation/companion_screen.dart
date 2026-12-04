import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ornaments.dart';
import '../../access/application/access_controller.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../settings/application/preferences_controller.dart';
import '../data/companion_repository.dart';

final companionRepositoryProvider = Provider<CompanionRepository>((ref) => CompanionRepository(ref.watch(apiClientProvider)));

class CompanionScreen extends ConsumerStatefulWidget {
  const CompanionScreen({super.key, this.artifactId});
  final String? artifactId;

  @override
  ConsumerState<CompanionScreen> createState() => _CompanionScreenState();
}

class _CompanionScreenState extends ConsumerState<CompanionScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <ChatMessage>[];
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final s = AppStrings.of(context);
    final q = text.trim();
    if (q.isEmpty || _busy) return;
    final session = ref.read(accessControllerProvider).session;
    final history = List<ChatMessage>.of(_messages);
    setState(() {
      _messages.add(ChatMessage(fromUser: true, text: q));
      _busy = true;
      _input.clear();
    });
    _scrollToEnd();
    try {
      if (session == null || session.isDevPreview) throw const AppFailure(FailureCode.sessionMissing);
      final reply = await ref.read(companionRepositoryProvider).ask(
            sessionToken: session.token,
            message: q,
            locale: ref.read(preferencesProvider).locale,
            history: history,
            artifactId: widget.artifactId,
          );
      if (mounted) setState(() => _messages.add(reply));
    } on AppFailure catch (f) {
      if (f.endsVisit && session != null && !session.isDevPreview) {
        await ref.read(accessControllerProvider.notifier).handleServerRejection(f);
      }
      if (mounted) setState(() => _messages.add(ChatMessage(fromUser: false, text: s.failure(f.code), isError: true)));
    } finally {
      if (mounted) setState(() => _busy = false);
      _scrollToEnd();
    }
  }

  void _scrollToEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final catalog = ref.watch(catalogProvider);
    final focus = widget.artifactId == null ? null : catalog.byId(widget.artifactId!);

    return Scaffold(
      appBar: AppBar(title: Text(s.companionTitle)),
      body: Column(
        children: [
          Expanded(
            child: ReadableWidth(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                children: [
                  Center(child: MuseumEmblem(size: 56, color: context.palette.gold)),
                  const SizedBox(height: 12),
                  Text(s.companionIntro, textAlign: TextAlign.center, style: context.text.bodyMedium),
                  const SizedBox(height: 10),
                  NoticeBanner(message: s.companionDisclaimer, icon: Icons.info_outline_rounded),
                  if (focus != null) ...[
                    const SizedBox(height: 10),
                    Chip(avatar: const Icon(Icons.account_balance_outlined, size: 18), label: Text(focus.name(s))),
                  ],
                  const SizedBox(height: 16),
                  if (_messages.isEmpty)
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final q in s.companionSuggestions) ActionChip(label: Text(q), onPressed: () => _send(q)),
                    ]),
                  for (final m in _messages) _Bubble(message: m),
                  if (_busy)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Semantics(liveRegion: true, child: Text(s.thinking, style: context.text.bodySmall)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: ReadableWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: InputDecoration(hintText: s.companionHint, counterText: ''),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: s.send,
                    onPressed: _busy ? null : () => _send(_input.text),
                    icon: const Icon(Icons.send_rounded),
                  ),
                ]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends ConsumerWidget {
  const _Bubble({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final catalog = ref.watch(catalogProvider);
    final mine = message.fromUser;
    final bg = message.isError
        ? context.colors.errorContainer
        : (mine ? context.colors.primaryContainer : context.colors.surfaceContainerHigh);
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadiusDirectional.only(
              topStart: const Radius.circular(18),
              topEnd: const Radius.circular(18),
              bottomStart: Radius.circular(mine ? 18 : 4),
              bottomEnd: Radius.circular(mine ? 4 : 18),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SelectableText(message.text, style: context.text.bodyMedium),
            if (message.artifactIds.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final id in message.artifactIds)
                  if (catalog.byId(id) case final a?)
                    ActionChip(
                      avatar: const Icon(Icons.arrow_outward_rounded, size: 16),
                      label: Text(a.name(s)),
                      onPressed: () => context.push('/artifact/$id'),
                    ),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}
