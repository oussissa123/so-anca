import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Charte graphique « soŋayca » (voir docs/charte-graphique.md).
///
/// Les couleurs viennent du pays sonray de Gao :
/// - **banco** : la terre crue des cases, des greniers et du tombeau des Askia ;
/// - **fleuve** (Isa, le Niger) : la pêche et la vie du fleuve ;
/// - **mil** (hayni) : les champs et les greniers — l'agriculture ;
/// - **bourgou** : l'herbe des pâturages inondés du fleuve — l'élevage ;
/// - **sable** : les dunes et la cour de la concession (fond de l'application).
///
/// Ne jamais coder une couleur en dur dans un écran : passer par ces jetons.
class AppColors {
  // Banco — couleur principale
  static const banco = Color(0xFFB4532A);
  static const bancoDark = Color(0xFF8A3B1C);
  static const bancoLight = Color(0xFFC9874F);

  // Fleuve Isa (Niger) — couleur secondaire
  static const fleuve = Color(0xFF1D5C73);
  static const fleuveDeep = Color(0xFF123E4F);
  static const fleuveLight = Color(0xFF7FB3C2);

  // Mil (hayni) — accent, récompenses
  static const mil = Color(0xFFD9A21B);
  static const milLight = Color(0xFFF2D58A);

  // Bourgou — pâturage, élevage ; sert aussi de « succès »
  static const bourgou = Color(0xFF5D7B2F);
  static const bourgouLight = Color(0xFF8FAE5A);

  // Sable — fonds
  static const sable = Color(0xFFF7EFE1);
  static const sableDark = Color(0xFFEBDCC2);

  // Textes
  static const ink = Color(0xFF2B1D14); // charbon de bois
  static const muted = Color(0xFF7A6655);
  static const line = Color(0x1F2B1D14); // filets et bordures
  static const lineStrong = Color(0x332B1D14);

  // États
  static const success = bourgou;
  static const warning = Color(0xFFB7791F);
  static const danger = Color(0xFFB3261E);

  // Podium (classement) : mil, argent, bronze de banco
  static const silver = Color(0xFFB0B7C3);
  static const bronze = bancoLight;

  // Couleur de marque tierce (bouton de partage WhatsApp) — seule exception tolérée
  static const whatsapp = Color(0xFF25D366);
}

/// Polices : Charis Mali (SIL, conçue pour les langues du Mali) pour les titres et le mot
/// « soŋayca », Noto Sans pour le texte courant. Les deux couvrent ɛ ɔ ɲ ŋ.
class AppFonts {
  static const display = 'CharisMali';
  static const body = 'NotoSans';
}

/// Rayons : la charte privilégie les formes rondes de l'architecture sonray (cases, greniers).
class AppRadii {
  static const sm = 12.0;
  static const md = 18.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

class AppTheme {
  static TextStyle display(double size, {Color? color}) => TextStyle(
    fontFamily: AppFonts.display,
    fontSize: size,
    fontWeight: FontWeight.w700,
    height: 1.15,
    color: color,
  );

  static ThemeData light() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.banco,
          primary: AppColors.banco,
          onPrimary: Colors.white,
          secondary: AppColors.fleuve,
          onSecondary: Colors.white,
          tertiary: AppColors.mil,
          onTertiary: AppColors.ink,
          surface: Colors.white,
          onSurface: AppColors.ink,
          error: AppColors.danger,
        ).copyWith(
          primaryContainer: const Color(0xFFF6DCCB),
          onPrimaryContainer: AppColors.bancoDark,
          secondaryContainer: const Color(0xFFD5E8EE),
          onSecondaryContainer: AppColors.fleuveDeep,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: const Color(0xFFFCF8F1),
          surfaceContainer: AppColors.sable,
          surfaceContainerHigh: AppColors.sableDark,
          outline: AppColors.lineStrong,
          outlineVariant: AppColors.line,
        );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppFonts.body,
    );
    final text = base.textTheme.apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    );
    TextStyle? disp(TextStyle? s, {double ls = 0}) => s?.copyWith(
      fontFamily: AppFonts.display,
      fontWeight: FontWeight.w700,
      letterSpacing: ls,
    );
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.sable,
      textTheme: text.copyWith(
        displayLarge: disp(text.displayLarge),
        displayMedium: disp(text.displayMedium),
        displaySmall: disp(text.displaySmall),
        headlineLarge: disp(text.headlineLarge),
        headlineMedium: disp(text.headlineMedium, ls: -0.3),
        headlineSmall: disp(text.headlineSmall, ls: -0.2),
        titleLarge: disp(text.titleLarge),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.sable,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: AppFonts.display,
          color: AppColors.ink,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
      // Boutons en « galet » : bords entièrement arrondis, comme les cases rondes
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 54),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 54),
          shape: const StadiumBorder(),
          foregroundColor: AppColors.bancoDark,
          side: const BorderSide(color: AppColors.lineStrong),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.bancoDark,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.banco,
        foregroundColor: Colors.white,
        shape: CircleBorder(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.lineStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.lineStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: const BorderSide(color: AppColors.banco, width: 2),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: const StadiumBorder(),
        side: const BorderSide(color: AppColors.line),
        backgroundColor: Colors.white,
        selectedColor: AppColors.mil.withValues(alpha: 0.28),
        checkmarkColor: AppColors.bancoDark,
        labelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: AppColors.banco,
          selectedForegroundColor: Colors.white,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: AppColors.mil.withValues(alpha: 0.3),
        indicatorShape: const StadiumBorder(),
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? AppColors.bancoDark
                : AppColors.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            color: s.contains(WidgetState.selected)
                ? AppColors.bancoDark
                : AppColors.muted,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w500,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: Colors.white,
        indicatorColor: AppColors.mil.withValues(alpha: 0.3),
        indicatorShape: const StadiumBorder(),
        selectedIconTheme: const IconThemeData(color: AppColors.bancoDark),
        selectedLabelTextStyle: const TextStyle(
          color: AppColors.bancoDark,
          fontWeight: FontWeight.w800,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.banco,
        linearTrackColor: AppColors.sableDark,
        circularTrackColor: AppColors.sableDark,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.line),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.xl),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        titleTextStyle: const TextStyle(
          fontFamily: AppFonts.display,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }
}

/// Dégradés de la charte : un par univers (terre, fleuve, champs, pâturage).
const kGradientBanco = LinearGradient(
  colors: [AppColors.banco, AppColors.bancoLight],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

const kGradientFleuve = LinearGradient(
  colors: [AppColors.fleuveDeep, AppColors.fleuve],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

const kGradientMil = LinearGradient(
  colors: [AppColors.warning, AppColors.mil],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

const kGradientBourgou = LinearGradient(
  colors: [AppColors.bourgou, AppColors.bourgouLight],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
