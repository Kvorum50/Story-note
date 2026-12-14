import 'dart:async';

import 'package:flutter/material.dart';

import 'screens/lock_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/shell_screen.dart';
import 'screens/splash_screen.dart';
import 'state/settings.dart';
import 'theme.dart';

class StoryNotesApp extends StatelessWidget {
  const StoryNotesApp({super.key, this.splash = true});

  /// Заставку можно отключить в тестах, чтобы не ждать таймер.
  final bool splash;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: settings,
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'StoryNotes',
          themeMode: settings.mode,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          home: splash ? const SplashGate() : const RootGate(),
        ),
      );
}

/// Показывает заставку, затем мягко переходит к основному экрану.
class SplashGate extends StatefulWidget {
  const SplashGate({
    super.key,
    this.duration = const Duration(milliseconds: 1600),
  });

  final Duration duration;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  Timer? _timer;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, () {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        switchInCurve: Curves.easeOut,
        child: _done
            ? const RootGate(key: ValueKey('root'))
            : const SplashScreen(key: ValueKey('splash')),
      );
}

class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  late bool _locked;

  @override
  void initState() {
    super.initState();
    _locked = settings.pinHash.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          if (!settings.onboarded) {
            return OnboardingScreen(
              onDone: () => settings.change(() => settings.onboarded = true),
            );
          }
          if (_locked) {
            return LockScreen(onUnlock: () => setState(() => _locked = false));
          }
          return const ShellScreen();
        },
      );
}
