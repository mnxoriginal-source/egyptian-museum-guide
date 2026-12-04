import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Museum palette: deep charcoal, warm ivory, antique gold, subtle turquoise
/// (faience), with a lapis accent used sparingly.
abstract final class MuseumColors {
  static const charcoal = Color(0xFF15120E);
  static const charcoalSoft = Color(0xFF221D17);
  static const charcoalRaised = Color(0xFF2C251D);
  static const ivory = Color(0xFFF6EFE1);
  static const ivoryDeep = Color(0xFFEDE2CC);
  static const papyrus = Color(0xFFFFFBF3);
  static const gold = Color(0xFFC9A24D);
  static const goldBright = Color(0xFFE3C477);
  static const goldDeep = Color(0xFF7D5D1C); // 4.9:1 on ivory → safe for text
  static const turquoise = Color(0xFF2E8C87);
  static const turquoiseLight = Color(0xFF6FC3BC);
  static const lapis = Color(0xFF26407A);
  static const terracotta = Color(0xFFB4502F);
  static const inkMuted = Color(0xFF6B5F4E);
  static const sandMuted = Color(0xFFB8AC97);
}

/// Semantic extras not covered by ColorScheme.
@immutable
class MuseumPalette extends ThemeExtension<MuseumPalette> {
  const MuseumPalette({
    required this.gold,
    required this.onGold,
    required this.turquoise,
    required this.verified,
    required this.unverified,
    required this.illustrative,
    required this.hairline,
    required this.heroGradient,
  });

  final Color gold;
  final Color onGold;
  final Color turquoise;
  final Color verified;
  final Color unverified;
  final Color illustrative;
  final Color hairline;
  final List<Color> heroGradient;

  @override
  MuseumPalette copyWith() => this;

  @override
  MuseumPalette lerp(ThemeExtension<MuseumPalette>? other, double t) {
    if (other is! MuseumPalette) return this;
    return MuseumPalette(
      gold: Color.lerp(gold, other.gold, t)!,
      onGold: Color.lerp(onGold, other.onGold, t)!,
      turquoise: Color.lerp(turquoise, other.turquoise, t)!,
      verified: Color.lerp(verified, other.verified, t)!,
      unverified: Color.lerp(unverified, other.unverified, t)!,
      illustrative: Color.lerp(illustrative, other.illustrative, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      heroGradient: [for (var i = 0; i < heroGradient.length; i++) Color.lerp(heroGradient[i], other.heroGradient[i], t)!],
    );
  }
}

extension MuseumThemeX on BuildContext {
  MuseumPalette get palette => Theme.of(this).extension<MuseumPalette>()!;
  TextTheme get text => Theme.of(this).textTheme;
  ColorScheme get colors => Theme.of(this).colorScheme;
}

class AppTheme {
  const AppTheme({this.useGoogleFonts = true});

  /// Disabled in tests (no network) — falls back to platform fonts.
  final bool useGoogleFonts;

  ThemeData build({required Brightness brightness, required bool arabic, bool highContrast = false}) {
    final dark = brightness == Brightness.dark;
    final scheme = _scheme(dark, highContrast);
    final palette = MuseumPalette(
      gold: highContrast ? (dark ? const Color(0xFFFFD478) : const Color(0xFF5A3F00)) : (dark ? MuseumColors.goldBright : MuseumColors.goldDeep),
      onGold: dark ? MuseumColors.charcoal : Colors.white,
      turquoise: dark ? MuseumColors.turquoiseLight : MuseumColors.turquoise,
      verified: dark ? const Color(0xFF7BD3A6) : const Color(0xFF1F7A4D),
      unverified: dark ? const Color(0xFFF0C063) : const Color(0xFF8A5A00),
      illustrative: dark ? const Color(0xFF9FB6F0) : MuseumColors.lapis,
      hairline: highContrast ? scheme.onSurface : (dark ? const Color(0x33E3C477) : const Color(0x337D5D1C)),
      heroGradient: dark
          ? const [MuseumColors.charcoal, Color(0xFF2B2117), Color(0xFF3A2B17)]
          : const [Color(0xFF1C1712), Color(0xFF3B2C18), Color(0xFF6B4E1F)],
    );
    final textTheme = _textTheme(scheme, arabic);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme,
      extensions: [palette],
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.hairline, width: highContrast ? 1.5 : 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.primary.withValues(alpha: highContrast ? 1 : 0.5)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(minimumSize: const Size(48, 48))),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(minimumSize: const Size(48, 48))),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: dark ? 0.6 : 0.7),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: palette.hairline)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: palette.hairline)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: scheme.primary, width: 2)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: scheme.error)),
      ),
      chipTheme: ChipThemeData(
        shape: StadiumBorder(side: BorderSide(color: palette.hairline)),
        side: BorderSide(color: palette.hairline),
        labelStyle: textTheme.labelLarge,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primaryContainer,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStatePropertyAll(textTheme.labelMedium),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(color: palette.hairline, space: 1),
      listTileTheme: const ListTileThemeData(minVerticalPadding: 12),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }

  ColorScheme _scheme(bool dark, bool highContrast) {
    if (dark) {
      return ColorScheme(
        brightness: Brightness.dark,
        primary: highContrast ? const Color(0xFFFFD478) : MuseumColors.goldBright,
        onPrimary: MuseumColors.charcoal,
        primaryContainer: const Color(0xFF4A3A1C),
        onPrimaryContainer: const Color(0xFFFCE8BF),
        secondary: MuseumColors.turquoiseLight,
        onSecondary: MuseumColors.charcoal,
        secondaryContainer: const Color(0xFF1D3F3C),
        onSecondaryContainer: const Color(0xFFBDEDE7),
        tertiary: const Color(0xFF9FB6F0),
        onTertiary: MuseumColors.charcoal,
        error: const Color(0xFFFFB4A6),
        onError: const Color(0xFF5C1305),
        surface: highContrast ? Colors.black : MuseumColors.charcoal,
        onSurface: highContrast ? Colors.white : const Color(0xFFF1E8D8),
        onSurfaceVariant: highContrast ? Colors.white : MuseumColors.sandMuted,
        surfaceContainerLowest: Colors.black,
        surfaceContainerLow: highContrast ? Colors.black : MuseumColors.charcoalSoft,
        surfaceContainer: highContrast ? const Color(0xFF111111) : const Color(0xFF1C1813),
        surfaceContainerHigh: MuseumColors.charcoalRaised,
        surfaceContainerHighest: const Color(0xFF362E24),
        outline: highContrast ? Colors.white : const Color(0xFF8C7F6B),
        outlineVariant: const Color(0xFF4A4034),
        shadow: Colors.black,
        inverseSurface: MuseumColors.ivory,
        onInverseSurface: MuseumColors.charcoal,
        inversePrimary: MuseumColors.goldDeep,
      );
    }
    return ColorScheme(
      brightness: Brightness.light,
      primary: highContrast ? const Color(0xFF4A3300) : MuseumColors.goldDeep,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFF3DFAE),
      onPrimaryContainer: const Color(0xFF2B1D00),
      secondary: highContrast ? const Color(0xFF0B4F4B) : MuseumColors.turquoise,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFCDEDE9),
      onSecondaryContainer: const Color(0xFF00201E),
      tertiary: MuseumColors.lapis,
      onTertiary: Colors.white,
      error: const Color(0xFFA2321A),
      onError: Colors.white,
      surface: highContrast ? Colors.white : MuseumColors.ivory,
      onSurface: highContrast ? Colors.black : MuseumColors.charcoal,
      onSurfaceVariant: highContrast ? Colors.black : MuseumColors.inkMuted,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: highContrast ? Colors.white : MuseumColors.papyrus,
      surfaceContainer: highContrast ? const Color(0xFFF4F4F4) : const Color(0xFFF1E8D6),
      surfaceContainerHigh: MuseumColors.ivoryDeep,
      surfaceContainerHighest: const Color(0xFFE6D9BF),
      outline: highContrast ? Colors.black : const Color(0xFF8E8270),
      outlineVariant: const Color(0xFFD5C7AC),
      shadow: const Color(0xFF3B2C18),
      inverseSurface: MuseumColors.charcoal,
      onInverseSurface: MuseumColors.ivory,
      inversePrimary: MuseumColors.goldBright,
    );
  }

  TextTheme _textTheme(ColorScheme scheme, bool arabic) {
    final base = Typography.material2021(platform: TargetPlatform.android).black.apply(
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        );
    TextStyle display(TextStyle? s) {
      if (!useGoogleFonts) return s!;
      return arabic ? GoogleFonts.amiri(textStyle: s, fontWeight: FontWeight.w700) : GoogleFonts.cormorantGaramond(textStyle: s, fontWeight: FontWeight.w700);
    }

    TextStyle body(TextStyle? s) {
      if (!useGoogleFonts) return s!;
      return arabic ? GoogleFonts.ibmPlexSansArabic(textStyle: s) : GoogleFonts.inter(textStyle: s);
    }

    // Arabic needs more line height for diacritics and ascenders.
    final lh = arabic ? 1.6 : 1.45;
    return base.copyWith(
      displayLarge: display(base.displayLarge?.copyWith(fontSize: 48, height: 1.1)),
      displayMedium: display(base.displayMedium?.copyWith(fontSize: 38, height: 1.12)),
      displaySmall: display(base.displaySmall?.copyWith(fontSize: 32, height: 1.15)),
      headlineLarge: display(base.headlineLarge?.copyWith(fontSize: 30, height: 1.2)),
      headlineMedium: display(base.headlineMedium?.copyWith(fontSize: 26, height: 1.25)),
      headlineSmall: display(base.headlineSmall?.copyWith(fontSize: 22, height: 1.3)),
      titleLarge: body(base.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w600, height: 1.3)),
      titleMedium: body(base.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w600, height: 1.35)),
      titleSmall: body(base.titleSmall?.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
      bodyLarge: body(base.bodyLarge?.copyWith(fontSize: 16, height: lh + 0.1)),
      bodyMedium: body(base.bodyMedium?.copyWith(fontSize: 14.5, height: lh)),
      bodySmall: body(base.bodySmall?.copyWith(fontSize: 12.5, height: lh, color: scheme.onSurfaceVariant)),
      labelLarge: body(base.labelLarge?.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
      labelMedium: body(base.labelMedium?.copyWith(fontSize: 12.5, fontWeight: FontWeight.w500)),
      labelSmall: body(base.labelSmall?.copyWith(fontSize: 11.5, letterSpacing: arabic ? 0 : 0.6)),
    );
  }
}
