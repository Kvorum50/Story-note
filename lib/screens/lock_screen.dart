import 'package:flutter/material.dart';

import '../state/settings.dart';
import '../theme.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.onUnlock});
  final VoidCallback onUnlock;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _ctl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _unlock() {
    final pin = _ctl.text.trim();
    if (AppSettings.hashPin(pin) == settings.pinHash) {
      widget.onUnlock();
    } else {
      setState(() => _error = 'Неверный PIN');
      _ctl.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 56, color: cs.primary),
                const SizedBox(height: 16),
                Text('StoryNotes', style: writing(28, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(
                  'Введите PIN, чтобы открыть заметки',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 220,
                  child: TextField(
                    controller: _ctl,
                    autofocus: true,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 8,
                    onSubmitted: (_) => _unlock(),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: '••••',
                      errorText: _error,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: 220,
                  child: FilledButton(
                    onPressed: _unlock,
                    child: const Text('Открыть'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
