import 'package:material_ui/material_ui.dart';

class AppColors {
  static const bg = Color(0xFF0C1115); // Deep obsidian backdrop for stronger 3D pop
  static const surface = Color(0xFF171E24); // Raised slate panel face
  static const surfaceTop = Color(0xFF212B34); // Specular top gradient edge
  static const surfaceHigh = Color(0xFF242E37); // Elevated controls & chips
  static const border = Color(0xFF33414D); // Crisp metallic rim highlight
  static const borderDark = Color(0xFF0A0E12); // Recessed bottom shadow edge
  static const accent = Color(0xFF7BC143); // Rich 3D emerald green
  static const accentBright = Color(0xFFA3E064); // Specular lime glow
  static const gold = Color(0xFFF0C96D); // Brushed 3D metallic gold
  static const teal = Color(0xFF2CD4E8); // Crisp AI cyan highlight
  static const danger = Color(0xFFE95650);
  static const warning = Color(0xFFF7AC28);
  static const textPrimary = Color(0xFFF4F7F6);
  static const textSecondary = Color(0xFF9FB0BC);
}

/// Reusable 3D beveled surface decoration with directional studio gradient,
/// crisp top specular rim, and multi-layered ambient + contact drop shadows.
BoxDecoration depthDecoration({
  Color topColor = AppColors.surfaceTop,
  Color bottomColor = AppColors.surface,
  Color? borderColor,
  double borderWidth = 1.1,
  double radius = 14,
  Color? glowColor,
  double elevation = 1.0,
}) {
  return BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [topColor, bottomColor],
    ),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: borderColor ?? AppColors.border,
      width: borderWidth,
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.48),
        offset: Offset(0, 4 * elevation),
        blurRadius: 10 * elevation,
        spreadRadius: -1,
      ),
      BoxShadow(
        color: Colors.white.withValues(alpha: 0.06),
        offset: const Offset(0, -1),
        blurRadius: 1,
      ),
      if (glowColor != null)
        BoxShadow(
          color: glowColor.withValues(alpha: 0.28),
          blurRadius: 14,
          spreadRadius: 0,
        ),
    ],
  );
}

/// Renders the exact app name "Chess trAIner" with the AI letters accented.
Widget brandTitleText({double fontSize = 16, double letterSpacing = 0.2}) {
  return RichText(
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    text: TextSpan(
      style: TextStyle(
        fontFamily: 'Exo2',
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: letterSpacing,
        color: AppColors.textPrimary,
      ),
      children: const [
        TextSpan(text: 'Chess tr'),
        TextSpan(
          text: 'AI',
          style: TextStyle(
            color: AppColors.accentBright,
            fontWeight: FontWeight.w900,
          ),
        ),
        TextSpan(text: 'ner'),
      ],
    ),
  );
}

ThemeData buildAppTheme() {
  const font = 'Exo2';
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    brightness: Brightness.dark,
    surface: AppColors.surface,
  ).copyWith(
    primary: AppColors.accent,
    onPrimary: const Color(0xFF0A1407),
    secondary: AppColors.gold,
    surface: AppColors.surface,
    error: AppColors.danger,
  );

  final baseText = Typography.material2021().white.apply(
        fontFamily: font,
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: font,
    textTheme: baseText,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.65),
      surfaceTintColor: Colors.white.withValues(alpha: 0.04),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: const BorderSide(color: AppColors.border, width: 1.1),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.textPrimary,
      elevation: 4,
      shadowColor: Colors.black54,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: font,
        color: AppColors.textPrimary,
        fontSize: 19,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.1,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      elevation: 18,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border, width: 1.2),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      elevation: 12,
      shadowColor: Colors.black,
      indicatorColor: AppColors.accent.withValues(alpha: 0.28),
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppColors.accentBright.withValues(alpha: 0.45), width: 1),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: font,
          fontSize: 10.5,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          color: selected ? AppColors.accentBright : AppColors.textSecondary,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: selected ? AppColors.accentBright : AppColors.textSecondary,
        );
      }),
      height: 64,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: const Color(0xFF0A1407),
        elevation: 6,
        shadowColor: AppColors.accent.withValues(alpha: 0.55),
        side: BorderSide(color: AppColors.accentBright.withValues(alpha: 0.65), width: 1),
        textStyle: const TextStyle(
          fontFamily: font,
          fontWeight: FontWeight.w800,
          fontSize: 14,
          letterSpacing: 0.2,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.surfaceHigh.withValues(alpha: 0.55),
        foregroundColor: AppColors.textPrimary,
        elevation: 2,
        shadowColor: Colors.black54,
        side: const BorderSide(color: AppColors.border, width: 1.1),
        textStyle: const TextStyle(fontFamily: font, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surfaceHigh,
      selectedColor: AppColors.accent.withValues(alpha: 0.28),
      elevation: 3,
      shadowColor: Colors.black54,
      side: const BorderSide(color: AppColors.border, width: 1),
      labelStyle: const TextStyle(fontFamily: font, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1),
  );
}
