import 'package:flutter/material.dart';

/// Единые размеры интерфейса. Новые экраны используют эти значения вместо
/// случайных отступов, чтобы ритм совпадал от экрана к экрану.
abstract final class Insets {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  static const EdgeInsets page = EdgeInsets.fromLTRB(lg, md, lg, xl);
  static const EdgeInsets pageWide = EdgeInsets.fromLTRB(22, lg, 22, 32);
}

abstract final class Radii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 20;
  static const double xl = 28;
}

abstract final class Motion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);
  static const Duration splash = Duration(milliseconds: 1400);
}

/// Брендовые цвета иконки и заставки.
abstract final class Brand {
  static const Color night = Color(0xFF150D24);
  static const Color nightSoft = Color(0xFF2A1B3D);
  static const Color lavender = Color(0xFFB9A7FF);
  static const Color paper = Color(0xFFF1F3EF);
}

/// Относительное время для карточек: «только что», «2 ч назад», «вчера».
String relativeTime(DateTime time, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final diff = current.difference(time);
  if (diff.inMinutes < 1) return 'только что';
  if (diff.inMinutes < 60) return '${diff.inMinutes} мин назад';
  if (diff.inHours < 24) return '${diff.inHours} ч назад';
  if (diff.inDays == 1) return 'вчера';
  if (diff.inDays < 7) return '${diff.inDays} дн назад';
  return '${time.day}.${time.month}.${time.year}';
}

/// 1234567 → «1 234 567».
String fmtNumber(int value) {
  final text = value.abs().toString();
  final out = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    if (i > 0 && (text.length - i) % 3 == 0) out.write(' ');
    out.write(text[i]);
  }
  return value < 0 ? '−$out' : out.toString();
}

/// Компактно для карточек: 950, 1,2 тыс., 3,4 млн.
String fmtCompact(int value) {
  if (value.abs() < 10000) return fmtNumber(value);
  if (value.abs() < 1000000) {
    final v = value / 1000;
    return '${v.toStringAsFixed(v.abs() < 10 ? 1 : 0).replaceAll('.', ',')} тыс.';
  }
  final v = value / 1000000;
  return '${v.toStringAsFixed(v.abs() < 10 ? 1 : 0).replaceAll('.', ',')} млн';
}
