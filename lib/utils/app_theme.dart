import 'package:flutter/material.dart';

/// Tema dashboard IoT profesional untuk Ambajaya SmartRoom.
/// Hanya menggunakan 3 base warna utama (Navy Tua, Putih Bersih, dan Cyan),
/// dengan seluruh turunan permukaan, teks, dan indikator diturunkan dari 3 warna tersebut.
class AppTheme {
  AppTheme._();

  // 3 Base Warna Utama Aplikasi
  static const Color baseNavy = Color(0xFF0A1E3D);
  static const Color baseWhite = Color(0xFFFFFFFF);
  static const Color baseCyan = Color(0xFF00B4D8);

  // Turunan Navy & Cyan untuk struktur header, kartu gelap, dan tombol
  static const Color navyDark = baseNavy;
  static const Color navyPrimary = Color(0xFF0D2B52); // Navy + sedikit Cyan
  static const Color navySurface = Color(0xFF123866); // Gradasi Navy-Cyan
  static const Color cyanAccent = baseCyan;
  static const Color cyanBright = Color(0xFF73D6EA); // Cyan + Putih
  static const Color cyanLight = Color(0xFFE0F6FA); // Tint Cyan sangat lembut

  // Turunan Netral dari Putih + Navy
  static const Color background = Color(0xFFF3F6FA);
  static const Color cardBackground = baseWhite;
  static const Color surfaceMuted = Color(0xFFF7F9FC);
  static const Color borderSubtle = Color(0xFFE2E6EC);

  // Hierarki Teks dari Navy + Putih
  static const Color textPrimary = baseNavy;
  static const Color textSecondary = Color(0xFF5B687D);
  static const Color textOnDarkMuted = Color(0xFFC2E8F2);

  // Indikator Status strictly dari 3 base warna (Cyan = normal, Teal-Navy = warning, Navy = alert, Muted Navy = offline)
  static const Color statusNormal = baseCyan;
  static const Color statusWarning = Color(0xFF08698A);
  static const Color statusDanger = baseNavy;
  static const Color statusOffline = Color(0xFF7A8699);

  static List<BoxShadow> get softCardShadow => [
        BoxShadow(
          color: navyDark.withValues(alpha: 0.05),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
        BoxShadow(
          color: cyanAccent.withValues(alpha: 0.03),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ];

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: navyPrimary,
      primary: navyPrimary,
      secondary: cyanAccent,
      surface: cardBackground,
      error: statusDanger,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _LightSlidePageTransitionsBuilder(),
          TargetPlatform.iOS: _LightSlidePageTransitionsBuilder(),
          TargetPlatform.windows: _LightSlidePageTransitionsBuilder(),
        },
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: navyDark,
        foregroundColor: baseWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w800,
          color: baseWhite,
          letterSpacing: 0.15,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBackground,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: borderSubtle, width: 1),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: cyanAccent,
        inactiveTrackColor: borderSubtle,
        thumbColor: navyPrimary,
        overlayColor: cyanAccent.withValues(alpha: 0.15),
        trackHeight: 6,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: navyPrimary,
          foregroundColor: baseWhite,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: navyPrimary,
          side: const BorderSide(color: borderSubtle, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: background,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: cyanAccent, width: 1.8),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
    );
  }
}

/// Transisi halaman ringan (geser halus + fade) untuk Navigator push/pop.
class _LightSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const _LightSlidePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.25, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
