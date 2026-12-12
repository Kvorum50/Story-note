import 'package:flutter/material.dart';

import 'state/settings.dart';

const botIcons = [
  Icons.auto_stories,
  Icons.auto_awesome,
  Icons.psychology_alt,
  Icons.edit_note,
];

const _papersLight = [
  null,
  Color(0xFFF7F0E1),
  Color(0xFFE9F0EA),
  Color(0xFFEAEDF6),
];
const _papersDark = [
  null,
  Color(0xFF1F1B16),
  Color(0xFF151D1B),
  Color(0xFF181B26),
];

Color? paperColor(BuildContext context, [int? i]) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final index = (i ?? settings.paperIndex).clamp(0, 3).toInt();
  return (dark ? _papersDark : _papersLight)[index];
}

TextStyle writing(
  double size, {
  FontWeight? weight,
  double height = 1.45,
  Color? color,
}) =>
    TextStyle(
      fontFamily: settings.font,
      fontSize: size,
      fontWeight: weight,
      height: height,
      color: color,
    );

ThemeData buildTheme(Brightness b) {
  var scheme = ColorScheme.fromSeed(seedColor: settings.accent, brightness: b);
  if (b == Brightness.light) {
    scheme = scheme.copyWith(surface: const Color(0xFFF1F3EF));
  }
  if (b == Brightness.dark && settings.amoled) {
    scheme = scheme.copyWith(surface: Colors.black);
  }
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(settings.radius),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      scrolledUnderElevation: 0,
    ),
    chipTheme: ChipThemeData(shape: shape),
    floatingActionButtonTheme: FloatingActionButtonThemeData(shape: shape),
    bottomSheetTheme: BottomSheetThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(settings.radius + 8),
        ),
      ),
    ),
  );
}

Color tagColor(String t) => HSLColor.fromAHSL(
      1,
      t.codeUnits.fold<int>(0, (a, c) => (a * 31 + c) % 360).toDouble(),
      0.5,
      0.42,
    ).toColor();
