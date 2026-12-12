import 'package:flutter/material.dart';

import 'app.dart';
import 'state/settings.dart';
import 'state/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await settings.load();
  } catch (_) {}
  try {
    await store.load();
  } catch (e) {
    debugPrint('Не удалось открыть базу данных: $e');
  }
  runApp(const StoryNotesApp());
}
