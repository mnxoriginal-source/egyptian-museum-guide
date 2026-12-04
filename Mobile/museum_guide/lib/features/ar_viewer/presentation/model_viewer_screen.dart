import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../artifacts/presentation/widgets/artifact_widgets.dart';

/// AR placement is offered only on mobile platforms that can host it
/// (ARCore Scene Viewer on Android, AR Quick Look on iOS); model-viewer
/// hides its AR button itself when the device lacks support.
bool get platformMaySupportAr =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

class ModelViewerScreen extends ConsumerWidget {
  const ModelViewerScreen({super.key, required this.artifactId});
  final String artifactId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final artifact = ref.watch(catalogProvider).byId(artifactId);
    if (artifact == null) {
      return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.search_off_rounded, title: s.artifactNotFound));
    }
    final modelUrl = artifact.modelUrl;
    return Scaffold(
      appBar: AppBar(title: Text(s.viewer3d)),
      body: modelUrl == null
          ? ListView(
              padding: const EdgeInsets.all(20),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: AspectRatio(aspectRatio: 4 / 3, child: ArtifactImage(artifact: artifact, showIllustrativeLabel: true)),
                ),
                EmptyState(icon: Icons.view_in_ar_outlined, title: s.noModelTitle, body: s.noModelBody),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Semantics(
                    label: '${artifact.name(s)} · ${s.modelGestures}',
                    child: ModelViewer(
                      key: ValueKey(modelUrl),
                      src: modelUrl,
                      alt: artifact.name(s),
                      ar: platformMaySupportAr,
                      arModes: const ['scene-viewer', 'webxr', 'quick-look'],
                      autoRotate: !MediaQuery.of(context).disableAnimations,
                      cameraControls: true,
                      disableZoom: false,
                      backgroundColor: context.colors.surface,
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      Text(artifact.name(s), style: context.text.titleLarge, textAlign: TextAlign.center),
                      const SizedBox(height: 6),
                      Text(s.modelGestures, style: context.text.bodySmall, textAlign: TextAlign.center),
                      if (!platformMaySupportAr) ...[
                        const SizedBox(height: 10),
                        NoticeBanner(message: s.arUnsupported, icon: Icons.phonelink_erase_rounded),
                      ] else ...[
                        const SizedBox(height: 6),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.view_in_ar_rounded, size: 16, color: context.palette.gold),
                          const SizedBox(width: 6),
                          Text(s.viewInRoom, style: context.text.labelMedium),
                        ]),
                      ],
                    ]),
                  ),
                ),
              ],
            ),
    );
  }
}
