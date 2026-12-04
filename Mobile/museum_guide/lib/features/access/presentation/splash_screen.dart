import 'package:flutter/material.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/ornaments.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: MuseumColors.charcoal,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const FriezePattern(opacity: 0.06),
          Center(
            child: Semantics(
              label: s.loading,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MuseumEmblem(size: 96, color: MuseumColors.goldBright),
                  const SizedBox(height: 20),
                  Text(s.appName, style: context.text.headlineMedium?.copyWith(color: MuseumColors.ivory)),
                  const SizedBox(height: 24),
                  const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2, color: MuseumColors.goldBright)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
