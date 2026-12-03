import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Design tokens distilled from the AcadTrack mobile reference UI:
/// Crisp alabaster light surfaces, electric lime highlights, and deep obsidian dark cards/analytics.
class AcadColors {
  AcadColors._();

  // Light Mode Surfaces
  static const Color canvasLight = Color(0xFFF5F3FA);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardSoft = Color(0xFFEFEAF6);
  static const Color borderLight = Color(0xFFE0DAE9);

  // Obsidian / Dark Surfaces
  static const Color obsidian = Color(0xFF201B2A);
  static const Color navObsidian = Color(0xFF211D2A);
  static const Color darkCanvas = Color(0xFF121018);
  static const Color darkGlowTop = Color(0xFF342843);
  static const Color darkCard = Color(0xFF211D2A);
  static const Color darkCardInner = Color(0xFF302A3A);
  static const Color darkBorder = Color(0xFF403749);

  // Electric Lime Brand Accents
  static const Color lime = Color(0xFFC9F238);
  static const Color limeBright = Color(0xFFD6FB54);
  static const Color limeSoft = Color(0xFFE4EDC6);
  static const Color limeHeroStart = Color(0xFFF6F9E9);
  static const Color limeHeroMid = Color(0xFFE6F5B2);
  static const Color limeHeroEnd = Color(0xFFC9F238);
  static const Color limeDeep = Color(0xFF88B814);

  // Typography
  static const Color inkPrimary = Color(0xFF201B2A);
  static const Color inkMuted = Color(0xFF605969);
  static const Color inkSubtle = Color(0xFF81788D);
  static const Color darkTextPrimary = Color(0xFFF9F6FC);
  static const Color darkTextMuted = Color(0xFFBEB5C9);

  // Semantic Accents
  static const Color dotLime = Color(0xFF9ED420);
  static const Color dotTeal = Color(0xFF2FB78D);
  static const Color dotBlue = Color(0xFF4F8EF7);
  static const Color dotAmber = Color(0xFFF59E0B);
  static const Color dotRed = Color(0xFFEF4444);

  static const Color successBg = Color(0xFFEAF7CD);
  static const Color successText = Color(0xFF3E6307);
  static const Color dangerBg = Color(0xFFFEECEC);
  static const Color dangerText = Color(0xFFB91C1C);
  static const Color warnBg = Color(0xFFFEF3C7);
  static const Color warnText = Color(0xFF92400E);

  // Theme-aware helpers
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bg(BuildContext context) =>
      isDark(context) ? darkCanvas : canvasLight;

  static Color card(BuildContext context) =>
      isDark(context) ? darkCard : cardLight;

  static Color cardMuted(BuildContext context) =>
      isDark(context) ? darkCardInner : cardSoft;

  static Color border(BuildContext context) =>
      isDark(context) ? darkBorder : borderLight;

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? darkTextPrimary : inkPrimary;

  static Color textMuted(BuildContext context) =>
      isDark(context) ? darkTextMuted : inkMuted;
}

class AcadThemeController extends ChangeNotifier {
  static const _prefKey = 'acadtrack_dark_mode';
  bool _isDark = false;

  bool get isDark => _isDark;
  ThemeMode get themeMode => _isDark ? ThemeMode.dark : ThemeMode.light;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _isDark = prefs.getBool(_prefKey) ?? false;
    notifyListeners();
  }

  Future<void> toggle() async {
    _isDark = !_isDark;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, _isDark);
  }
}

class AcadThemeScope extends InheritedNotifier<AcadThemeController> {
  const AcadThemeScope({
    super.key,
    required AcadThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static AcadThemeController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AcadThemeScope>()?.notifier;

  static AcadThemeController of(BuildContext context) => maybeOf(context)!;
}

class AcadTheme {
  AcadTheme._();

  static TextStyle displayNum(
    BuildContext context, {
    double size = 44,
    Color? color,
    FontWeight weight = FontWeight.w700,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      height: 1.02,
      letterSpacing: -1.5,
      color: color ?? AcadColors.textPrimary(context),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static const _pageTransitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: _AcadPageTransitionsBuilder(),
      TargetPlatform.iOS: _AcadPageTransitionsBuilder(),
      TargetPlatform.windows: _AcadPageTransitionsBuilder(),
      TargetPlatform.macOS: _AcadPageTransitionsBuilder(),
      TargetPlatform.linux: _AcadPageTransitionsBuilder(),
    },
  );

  static ThemeData lightTheme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AcadColors.canvasLight,
      colorScheme: const ColorScheme.light(
        primary: AcadColors.obsidian,
        secondary: AcadColors.lime,
        surface: AcadColors.cardLight,
        error: AcadColors.dotRed,
        onPrimary: Colors.white,
        onSecondary: AcadColors.obsidian,
        onSurface: AcadColors.inkPrimary,
      ),
    );

    return base.copyWith(
      pageTransitionsTheme: _pageTransitions,
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AcadColors.obsidian,
        contentTextStyle: TextStyle(color: AcadColors.darkTextPrimary),
        actionTextColor: AcadColors.lime,
      ),
      textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
        bodyColor: AcadColors.inkPrimary,
        displayColor: AcadColors.inkPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AcadColors.inkPrimary,
      ),
      cardTheme: CardThemeData(
        color: AcadColors.cardLight,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AcadColors.borderLight),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AcadColors.cardLight,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AcadColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AcadColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AcadColors.obsidian, width: 1.5),
        ),
      ),
    );
  }

  static ThemeData darkTheme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AcadColors.darkCanvas,
      colorScheme: const ColorScheme.dark(
        primary: AcadColors.lime,
        secondary: AcadColors.lime,
        surface: AcadColors.darkCard,
        error: AcadColors.dotRed,
        onPrimary: AcadColors.obsidian,
        onSecondary: AcadColors.obsidian,
        onSurface: AcadColors.darkTextPrimary,
      ),
    );

    return base.copyWith(
      pageTransitionsTheme: _pageTransitions,
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AcadColors.obsidian,
        contentTextStyle: TextStyle(color: AcadColors.darkTextPrimary),
        actionTextColor: AcadColors.lime,
      ),
      textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
        bodyColor: AcadColors.darkTextPrimary,
        displayColor: AcadColors.darkTextPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AcadColors.darkTextPrimary,
      ),
      cardTheme: CardThemeData(
        color: AcadColors.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AcadColors.darkBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AcadColors.darkCard,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AcadColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AcadColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AcadColors.lime, width: 1.5),
        ),
      ),
    );
  }
}

class _AcadPageTransitionsBuilder extends PageTransitionsBuilder {
  const _AcadPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.04, 0.02),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
