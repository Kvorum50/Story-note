import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/settings.dart';
import '../state/store.dart';

const widgetChannel = MethodChannel('com.storynotes/widget');

/// Данные, которые показывает домашний виджет Android.
Map<String, Object?> widgetPayload() => {
      'today': store.todayValue,
      'goal': settings.goalValue,
      'unit': settings.statUnit.name,
      'unitLabel': settings.unitGenitive,
      'streak': store.streak,
      'total': store.totalValue,
      'updated': DateTime.now().toIso8601String(),
    };

String widgetPayloadJson() => jsonEncode(widgetPayload());

/// Передаёт статистику нативному виджету. Если плагина нет (тесты,
/// desktop), молча ничего не делает.
Future<void> syncHomeWidget() async {
  try {
    await widgetChannel.invokeMethod<void>('update', widgetPayloadJson());
  } catch (_) {}
}

/// Слушает изменения библиотеки и обновляет виджет с небольшой задержкой.
class WidgetSync extends StatefulWidget {
  const WidgetSync({super.key, required this.child});

  final Widget child;

  @override
  State<WidgetSync> createState() => _WidgetSyncState();
}

class _WidgetSyncState extends State<WidgetSync> {
  Timer? _timer;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    store.addListener(_schedule);
    settings.addListener(_schedule);
    _lifecycle = AppLifecycleListener(
      onResume: _schedule,
      onPause: syncHomeWidget,
    );
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 900), syncHomeWidget);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    store.removeListener(_schedule);
    settings.removeListener(_schedule);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
