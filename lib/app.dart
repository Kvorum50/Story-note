import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/lock_screen.dart';
import 'screens/onboarding_screen.dart';
import 'state/settings.dart';
import 'theme.dart';

class StoryNotesApp extends StatelessWidget {
  const StoryNotesApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: settings,
        builder: (context, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'StoryNotes',
          themeMode: settings.mode,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          home: const RootGate(),
        ),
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
          return const HomeScreen();
        },
      );
}
