import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../state/settings.dart';
import '../theme.dart';

const moodNames = {
  'idle': 'Обычный',
  'think': 'Думает',
  'happy': 'Доволен',
  'sad': 'Грустит',
};

const moodIcons = {
  'think': Icons.more_horiz,
  'happy': Icons.sentiment_very_satisfied,
  'sad': Icons.sentiment_dissatisfied,
};

final mood = ValueNotifier<String>('idle');
Timer? _moodTimer;

void setMood(String m, {bool temporary = false}) {
  _moodTimer?.cancel();
  mood.value = m;
  if (temporary) {
    _moodTimer = Timer(const Duration(seconds: 4), () => mood.value = 'idle');
  }
}

/// Выбор картинки из галереи телефона.
Future<Uint8List?> pickImageBytes() async {
  try {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery);
    return f == null ? null : await f.readAsBytes();
  } catch (_) {
    return null;
  }
}

/// Уменьшает картинку до 256 px и переводит в base64 для хранения.
Future<String?> shrinkToB64(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 256);
    final img = (await codec.getNextFrame()).image;
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data == null
        ? null
        : base64Encode(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          );
  } catch (_) {
    return null;
  }
}

Widget avatarImage(String src, {BoxFit fit = BoxFit.cover}) {
  if (src.startsWith('b64:')) {
    try {
      final bytes = base64Decode(src.substring(4));
      return Image.memory(bytes, fit: fit, gaplessPlayback: true);
    } catch (_) {
      return const Icon(Icons.broken_image_outlined);
    }
  }
  if (src.startsWith('http')) {
    return Image.network(
      src,
      fit: fit,
      errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined),
    );
  }
  return const Icon(Icons.person_outline);
}

class BotFace extends StatelessWidget {
  const BotFace({super.key, required this.size, this.forMood});

  final double size;
  final String? forMood;

  @override
  Widget build(BuildContext context) {
    if (forMood != null) return _draw(context, forMood!);
    return ValueListenableBuilder<String>(
      valueListenable: mood,
      builder: (context, m, _) => _draw(context, m),
    );
  }

  Widget _draw(BuildContext context, String m) {
    final cs = Theme.of(context).colorScheme;
    final a = settings.botOpacity;
    final src =
        settings.faces[m] ?? (forMood == null ? settings.faces['idle'] : null);
    final fit = settings.botFrame ? BoxFit.cover : BoxFit.contain;
    Widget? img;
    if (src != null) {
      img = src.startsWith('b64:') || src.startsWith('http')
          ? avatarImage(src, fit: fit)
          : null;
    }
    if (img != null && !settings.botFrame) {
      return SizedBox(
        width: size,
        height: size,
        child: Opacity(opacity: a, child: img),
      );
    }
    final icon = m == 'idle'
        ? botIcons[settings.botIcon]
        : (moodIcons[m] ?? botIcons[settings.botIcon]);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: cs.primary.withValues(alpha: a),
        border: Border.all(color: cs.surface.withValues(alpha: a), width: 3),
        boxShadow: [
          BoxShadow(
            color: cs.primary.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: img ?? Icon(icon, color: cs.onPrimary, size: size * 0.47),
    );
  }
}
