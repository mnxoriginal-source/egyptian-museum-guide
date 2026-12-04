import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/widgets/common.dart';
import '../../../shared/models/artifact.dart';
import '../application/audio_guide_controller.dart';

class AudioGuidePanel extends ConsumerStatefulWidget {
  const AudioGuidePanel({super.key, required this.artifact});
  final Artifact artifact;

  @override
  ConsumerState<AudioGuidePanel> createState() => _AudioGuidePanelState();
}

class _AudioGuidePanelState extends ConsumerState<AudioGuidePanel> {
  bool _showTranscript = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(audioGuideProvider.notifier).refreshDownloads(widget.artifact));
  }

  String _fmt(Duration d) => '${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final audio = ref.watch(audioGuideProvider);
    final controller = ref.read(audioGuideProvider.notifier);
    final mine = audio.isFor(widget.artifact.id);
    final lang = audio.language;
    final guide = widget.artifact.audioFor(lang);
    final recorded = guide?.hasRecording ?? false;
    final status = mine ? audio.status : PlaybackStatus.idle;
    final playing = status == PlaybackStatus.playing;
    final transcript = (guide?.transcript.trim().isNotEmpty ?? false)
        ? guide!.transcript
        : (lang == AppLocale.ar ? widget.artifact.descriptionAr : widget.artifact.descriptionEn);
    final url = guide?.audioUrl;

    ref.listen(audioGuideProvider.select((a) => a.errorNarrationOff), (_, off) {
      if (off) showMessage(context, s.narrationOff, error: true);
    });

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.headphones_rounded, color: context.palette.gold),
                const SizedBox(width: 10),
                Expanded(child: Text(s.audioGuide, style: context.text.titleMedium)),
                SegmentedButton<AppLocale>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: [
                    ButtonSegment(value: AppLocale.ar, label: const Text('ع'), tooltip: s.arabic),
                    ButtonSegment(value: AppLocale.en, label: const Text('EN'), tooltip: s.english),
                  ],
                  selected: {lang},
                  onSelectionChanged: (v) => controller.setLanguage(v.first),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(recorded ? s.recordedNarration : s.ttsNarration, style: context.text.bodySmall),
            const SizedBox(height: 14),
            Semantics(
              label: s.audioGuide,
              value: '${(audio.progress * 100).round()}%',
              child: LinearProgressIndicator(
                value: mine ? audio.progress : 0,
                minHeight: 6,
                borderRadius: BorderRadius.circular(99),
                backgroundColor: context.colors.surfaceContainerHighest,
              ),
            ),
            if (mine && audio.mode == NarrationMode.recorded && audio.duration != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(s.audioPosition(_fmt(audio.position), _fmt(audio.duration!)), style: context.text.labelSmall),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: status == PlaybackStatus.loading
                        ? null
                        : () => playing ? controller.pause() : controller.play(widget.artifact, language: lang),
                    icon: status == PlaybackStatus.loading
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                    label: Text(playing ? s.pause : (status == PlaybackStatus.paused ? s.resume : s.play)),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: s.stop,
                  onPressed: mine && status != PlaybackStatus.idle ? controller.stop : null,
                  icon: const Icon(Icons.stop_rounded),
                ),
                const SizedBox(width: 4),
                PopupMenuButton<double>(
                  tooltip: s.playbackSpeed,
                  initialValue: audio.speed,
                  onSelected: controller.setSpeed,
                  itemBuilder: (_) => [for (final v in const [0.75, 1.0, 1.25, 1.5]) PopupMenuItem(value: v, child: Text('$v×'))],
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
                    alignment: Alignment.center,
                    child: Text('${audio.speed}×', style: context.text.labelLarge),
                  ),
                ),
              ],
            ),
            if (status == PlaybackStatus.error) ...[
              const SizedBox(height: 10),
              NoticeBanner(message: s.audioError, tone: NoticeTone.error, icon: Icons.volume_off_rounded),
            ],
            if (url != null) ...[
              const SizedBox(height: 8),
              _DownloadRow(url: url),
            ],
            TextButton.icon(
              onPressed: () => setState(() => _showTranscript = !_showTranscript),
              icon: Icon(_showTranscript ? Icons.expand_less_rounded : Icons.subject_rounded),
              label: Text(_showTranscript ? s.hideTranscript : s.showTranscript),
            ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 200),
              crossFadeState: _showTranscript ? CrossFadeState.showSecond : CrossFadeState.showFirst,
              firstChild: const SizedBox(width: double.infinity),
              secondChild: Directionality(
                textDirection: lang.isRtl ? TextDirection.rtl : TextDirection.ltr,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: context.colors.surfaceContainer, borderRadius: BorderRadius.circular(12)),
                  child: Text(transcript, style: context.text.bodyMedium),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DownloadRow extends ConsumerWidget {
  const _DownloadRow({required this.url});
  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final audio = ref.watch(audioGuideProvider);
    final supported = ref.watch(audioDownloadsProvider).supported;
    if (!supported) return const SizedBox.shrink();
    final done = audio.downloadedUrls.contains(url);
    final busy = audio.downloading.contains(url);
    if (done) {
      return Row(children: [
        Icon(Icons.offline_pin_rounded, color: context.palette.verified),
        const SizedBox(width: 8),
        Expanded(child: Text(s.downloaded, style: context.text.labelLarge)),
        TextButton(onPressed: () => ref.read(audioGuideProvider.notifier).removeDownload(url), child: Text(s.removeDownload)),
      ]);
    }
    return OutlinedButton.icon(
      onPressed: busy
          ? null
          : () async {
              final ok = await ref.read(audioGuideProvider.notifier).download(url);
              if (!ok && context.mounted) showMessage(context, s.failure(FailureCode.storage), error: true);
            },
      icon: busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download_rounded),
      label: Text(busy ? s.downloading : s.downloadAudio),
    );
  }
}
