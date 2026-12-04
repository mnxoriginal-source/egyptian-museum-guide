import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/widgets/common.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../artifacts/domain/catalog.dart';
import '../../museum_map/application/map_controller.dart';
import '../application/qr_resolver.dart';

class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key});

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode], detectionSpeed: DetectionSpeed.noDuplicates);
  final _manual = TextEditingController();
  bool _resolving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    _manual.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_resolving) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null) return;
    setState(() {
      _resolving = true;
      _error = null;
    });
    final s = AppStrings.of(context);
    final result = await ref.read(qrResolverProvider).resolve(raw);
    if (!mounted) return;
    switch (result) {
      case ResolvedArtifact(:final artifactId):
        HapticFeedback.mediumImpact();
        context.pushReplacement('/artifact/$artifactId');
      case ResolvedHall(:final hallId):
        HapticFeedback.mediumImpact();
        ref.read(mapControllerProvider.notifier).confirmHall(hallId);
        final hall = ref.read(mapControllerProvider).data.hall(hallId);
        showMessage(context, s.hallConfirmed(hall?.name(s) ?? hallId));
        context.go('/map');
      case QrUnresolved(:final failure):
        HapticFeedback.heavyImpact();
        setState(() {
          _resolving = false;
          _error = failure == FailureCode.notFound ? s.qrArtifactMissing : s.failure(failure);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final catalog = ref.watch(catalogProvider);
    final matches = _manual.text.trim().isEmpty ? const [] : searchArtifacts(catalog.artifacts, _manual.text).take(6).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(s.scannerTitle),
        actions: [
          IconButton(tooltip: s.toggleTorch, onPressed: _controller.toggleTorch, icon: const Icon(Icons.flashlight_on_rounded)),
          IconButton(tooltip: s.switchCamera, onPressed: _controller.switchCamera, icon: const Icon(Icons.cameraswitch_rounded)),
        ],
      ),
      body: ReadableWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(s.scannerHint, style: context.text.bodyMedium),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MobileScanner(
                      controller: _controller,
                      onDetect: _onDetect,
                      errorBuilder: (context, error) => _CameraError(error: error),
                      placeholderBuilder: (_) => const ColoredBox(color: MuseumColors.charcoal, child: CenteredLoader()),
                    ),
                    const IgnorePointer(child: _Viewfinder()),
                    if (_resolving) const ColoredBox(color: Colors.black45, child: CenteredLoader()),
                  ],
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              NoticeBanner(message: _error!, tone: NoticeTone.error, icon: Icons.qr_code_2_rounded),
            ],
            const SizedBox(height: 24),
            Text(s.manualSearch, style: context.text.titleMedium),
            const SizedBox(height: 8),
            TextField(
              controller: _manual,
              decoration: InputDecoration(hintText: s.manualSearchHint, prefixIcon: const Icon(Icons.keyboard_rounded)),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                final first = matches.firstOrNull;
                if (first != null) context.pushReplacement('/artifact/${first.id}');
              },
            ),
            const SizedBox(height: 8),
            for (final a in matches)
              ListTile(
                leading: const Icon(Icons.account_balance_outlined),
                title: Text(a.name(s)),
                subtitle: Text(a.id, textDirection: TextDirection.ltr),
                onTap: () => context.pushReplacement('/artifact/${a.id}'),
              ),
          ],
        ),
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.error});
  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: MuseumColors.charcoal,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(denied ? Icons.no_photography_rounded : Icons.videocam_off_rounded, color: MuseumColors.goldBright, size: 48),
            const SizedBox(height: 12),
            Text(denied ? s.cameraPermissionDenied : s.cameraUnavailable, textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: MuseumColors.ivory)),
          ]),
        ),
      ),
    );
  }
}

class _Viewfinder extends StatelessWidget {
  const _Viewfinder();

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _ViewfinderPainter(context.palette.gold));
}

class _ViewfinderPainter extends CustomPainter {
  _ViewfinderPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide * 0.62;
    final rect = Rect.fromCenter(center: size.center(Offset.zero), width: side, height: side);
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), Path()..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(20)))),
      Paint()..color = Colors.black.withValues(alpha: 0.45),
    );
    final p = Paint()
      ..color = color
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const l = 28.0;
    for (final (corner, dx, dy) in [
      (rect.topLeft, 1.0, 1.0),
      (rect.topRight, -1.0, 1.0),
      (rect.bottomLeft, 1.0, -1.0),
      (rect.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawLine(corner, corner + Offset(l * dx, 0), p);
      canvas.drawLine(corner, corner + Offset(0, l * dy), p);
    }
  }

  @override
  bool shouldRepaint(covariant _ViewfinderPainter old) => old.color != color;
}
