import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ornaments.dart';
import '../../settings/application/preferences_controller.dart';
import '../application/access_controller.dart';
import '../data/access_repository.dart';
import 'server_address_dialog.dart';

/// Public entry point: visitors type the code handed out by museum staff.
class AccessScreen extends ConsumerStatefulWidget {
  const AccessScreen({super.key});

  @override
  ConsumerState<AccessScreen> createState() => _AccessScreenState();
}

class _AccessScreenState extends ConsumerState<AccessScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  String? _localError;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = AppStrings.of(context);
    if (AccessCodeFormat.normalize(_controller.text) == null) {
      setState(() => _localError = s.accessCodeTooShort);
      return;
    }
    setState(() => _localError = null);
    HapticFeedback.selectionClick();
    final ok = await ref.read(accessControllerProvider.notifier).redeem(_controller.text);
    if (!mounted) return;
    if (ok) {
      HapticFeedback.mediumImpact();
      context.go('/');
    } else {
      HapticFeedback.heavyImpact();
      _focus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final state = ref.watch(accessControllerProvider);
    final config = ref.watch(appConfigProvider);
    final failure = state.failure;
    final message = _localError ?? (failure == null ? null : s.failure(failure.code));
    final endedVisit = failure != null && failure.endsVisit && failure.code != FailureCode.sessionMissing;

    return Scaffold(
      backgroundColor: MuseumColors.charcoal,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const FriezePattern(opacity: 0.05),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton.icon(
                              onPressed: () => ref.read(preferencesProvider.notifier).toggleLocale(),
                              icon: const Icon(Icons.translate_rounded, color: MuseumColors.goldBright),
                              label: Text(s.switchLanguage, style: const TextStyle(color: MuseumColors.goldBright)),
                            ),
                          ),
                          const SizedBox(height: 24),
                          const Center(child: MuseumEmblem(size: 92, color: MuseumColors.goldBright)),
                          const SizedBox(height: 20),
                          Text(s.appName.toUpperCase(),
                              textAlign: TextAlign.center,
                              style: context.text.labelMedium?.copyWith(color: MuseumColors.goldBright, letterSpacing: s.isAr ? 0 : 3)),
                          const SizedBox(height: 10),
                          Semantics(
                            header: true,
                            child: Text(s.accessTitle, textAlign: TextAlign.center, style: context.text.displaySmall?.copyWith(color: MuseumColors.ivory)),
                          ),
                          const SizedBox(height: 12),
                          const Center(child: LotusDivider(width: 140, color: MuseumColors.goldBright)),
                          const SizedBox(height: 16),
                          Text(s.accessSubtitle,
                              textAlign: TextAlign.center,
                              style: context.text.bodyLarge?.copyWith(color: MuseumColors.ivory.withValues(alpha: 0.78))),
                          const SizedBox(height: 32),
                          if (endedVisit && message != null) ...[
                            NoticeBanner(message: message, icon: Icons.door_back_door_outlined, tone: NoticeTone.warning),
                            const SizedBox(height: 16),
                          ],
                          _CodeField(
                            controller: _controller,
                            focusNode: _focus,
                            enabled: !state.busy,
                            error: endedVisit ? null : message,
                            onSubmitted: (_) => _submit(),
                            onChanged: (_) {
                              if (_localError != null || state.failure != null) {
                                setState(() => _localError = null);
                                ref.read(accessControllerProvider.notifier).clearFailure();
                              }
                            },
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: state.busy ? null : _submit,
                            style: FilledButton.styleFrom(backgroundColor: MuseumColors.goldBright, foregroundColor: MuseumColors.charcoal, minimumSize: const Size.fromHeight(56)),
                            child: state.busy
                                ? Row(mainAxisSize: MainAxisSize.min, children: [
                                    const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: MuseumColors.charcoal)),
                                    const SizedBox(width: 12),
                                    Text(s.verifyingCode),
                                  ])
                                : Text(s.enterMuseum),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.lock_outline_rounded, size: 16, color: MuseumColors.ivory.withValues(alpha: 0.6)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(s.accessPrivacyNote, style: context.text.bodySmall?.copyWith(color: MuseumColors.ivory.withValues(alpha: 0.6))),
                              ),
                            ],
                          ),
                          if (!config.isBackendConfigured) ...[
                            const SizedBox(height: 16),
                            NoticeBanner(message: s.failure(FailureCode.backendNotConfigured), tone: NoticeTone.warning),
                          ],
                          const SizedBox(height: 32),
                          Divider(color: MuseumColors.goldBright.withValues(alpha: 0.2)),
                          TextButton.icon(
                            onPressed: () => context.push('/staff/login'),
                            icon: const Icon(Icons.badge_outlined, color: MuseumColors.sandMuted),
                            label: Text(s.staffSignIn, style: const TextStyle(color: MuseumColors.sandMuted)),
                          ),
                          TextButton.icon(
                            onPressed: () => showServerAddressDialog(context),
                            icon: const Icon(Icons.dns_outlined, color: MuseumColors.sandMuted),
                            label: Text(
                              '${s.serverAddress}: ${config.apiBaseUrl.isEmpty ? s.serverNotSet : config.apiBaseUrl.replaceFirst(RegExp('^https?://'), '')}',
                              style: const TextStyle(color: MuseumColors.sandMuted),
                              textDirection: TextDirection.ltr,
                            ),
                          ),
                          if (config.devPreviewEnabled)
                            TextButton.icon(
                              onPressed: () async {
                                await ref.read(accessControllerProvider.notifier).startDevPreview();
                                if (context.mounted) context.go('/');
                              },
                              icon: const Icon(Icons.developer_mode_rounded, color: MuseumColors.turquoiseLight),
                              label: Text(s.devPreviewEnter, style: const TextStyle(color: MuseumColors.turquoiseLight)),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CodeField extends StatelessWidget {
  const _CodeField({required this.controller, required this.focusNode, required this.enabled, required this.onSubmitted, required this.onChanged, this.error});

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final String? error;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: s.accessCodeSemantics,
          textField: true,
          child: Directionality(
            // Codes are Latin letters/digits: always left-to-right, even in Arabic.
            textDirection: TextDirection.ltr,
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              enabled: enabled,
              autofocus: true,
              textAlign: TextAlign.center,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.go,
              maxLength: 11,
              inputFormatters: [AccessCodeInputFormatter()],
              onSubmitted: onSubmitted,
              onChanged: onChanged,
              style: context.text.titleLarge?.copyWith(fontSize: 24, fontWeight: FontWeight.w600, color: MuseumColors.ivory, letterSpacing: 4, fontFeatures: const [FontFeature.tabularFigures(), FontFeature.liningFigures()]),
              cursorColor: MuseumColors.goldBright,
              decoration: InputDecoration(
                counterText: '',
                hintText: 'XXXXX-XXXXX',
                hintStyle: context.text.titleLarge?.copyWith(fontSize: 24, color: MuseumColors.ivory.withValues(alpha: 0.22), letterSpacing: 4),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.06),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: MuseumColors.goldBright.withValues(alpha: 0.35))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: MuseumColors.goldBright, width: 2)),
                disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: MuseumColors.goldBright.withValues(alpha: 0.2))),
                errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFFF9A85), width: 1.5)),
                focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFFF9A85), width: 2)),
                errorText: null,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(s.accessCodeLabel, textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: MuseumColors.sandMuted)),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: error == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.error_outline_rounded, color: Color(0xFFFF9A85), size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text(error!, style: context.text.bodyMedium?.copyWith(color: const Color(0xFFFFC4B8)))),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Uppercases, drops characters outside the code alphabet, and inserts the
/// dash after five characters so codes read like the printed ticket.
class AccessCodeInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final raw = newValue.text.toUpperCase().split('').where(AccessCodeFormat.alphabet.contains).take(AccessCodeFormat.length).join();
    final formatted = raw.length > 5 ? '${raw.substring(0, 5)}-${raw.substring(5)}' : raw;
    return TextEditingValue(text: formatted, selection: TextSelection.collapsed(offset: formatted.length));
  }
}
