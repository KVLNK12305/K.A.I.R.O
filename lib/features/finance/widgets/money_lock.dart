import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/services/finance/money_settings.dart';
import 'money_state.dart';
import 'money_style.dart';

enum UnlockResult { ok, cancelled, noScreenLock }

/// Asks for the phone's own PIN, pattern or fingerprint.
Future<UnlockResult> askPhoneLock() async {
  if (!Platform.isAndroid) return UnlockResult.noScreenLock;
  try {
    final answer = await const MethodChannel('com.kairo.app/finance').invokeMethod<String>('confirmIdentity');
    return switch (answer) { 'ok' => UnlockResult.ok, 'none' => UnlockResult.noScreenLock, _ => UnlockResult.cancelled };
  } on PlatformException {
    return UnlockResult.cancelled;
  }
}

/// True when Money may be shown or exported: it isn't locked, it's open already, or the phone confirms.
Future<bool> confirmMoneyAccess(Future<UnlockResult> Function() ask) async =>
    !MoneySettings.current.locked || MoneyLock.isOpen || await ask() != UnlockResult.cancelled;

/// Locks Money after a minute away, whichever page is showing. Lives as long as the app.
class _LockTimer with WidgetsBindingObserver {
  DateTime? _left;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _left = MoneyLock.now();
    if (state == AppLifecycleState.resumed && _left != null) {
      if (MoneyLock.now().difference(_left!) >= MoneyLock.grace) MoneyLock.isOpen = false;
      _left = null;
    }
  }
}

/// Covers Money until the phone's lock is confirmed. Locks again after a minute away.
class MoneyLock extends ConsumerStatefulWidget {
  final Widget child;
  final Future<UnlockResult> Function() ask;
  const MoneyLock({super.key, required this.child, this.ask = askPhoneLock});

  /// Stays open while the app runs, so switching tabs doesn't ask again.
  static bool isOpen = false;
  static const grace = Duration(minutes: 1);
  static _LockTimer? _timer;

  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  @override
  ConsumerState<MoneyLock> createState() => _MoneyLockState();
}

class _MoneyLockState extends ConsumerState<MoneyLock> with WidgetsBindingObserver {
  DateTime? _left;
  bool _asking = false;

  bool get _locked => MoneySettings.current.locked && !MoneyLock.isOpen;

  @override
  void initState() {
    super.initState();
    if (MoneyLock._timer == null) WidgetsBinding.instance.addObserver(MoneyLock._timer = _LockTimer());
    WidgetsBinding.instance.addObserver(this);
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_asking || !MoneySettings.current.locked) return;
    if (state == AppLifecycleState.paused) _left = MoneyLock.now();
    if (state == AppLifecycleState.resumed && _left != null) {
      final away = MoneyLock.now().difference(_left!);
      _left = null;
      if (away < MoneyLock.grace) return;
      // Screens opened from Money hold amounts too, so close them with it.
      Navigator.of(context).popUntil((r) => r.isFirst);
      setState(() => MoneyLock.isOpen = false);
      _unlock();
    }
  }

  Future<void> _unlock() async {
    if (_asking || !mounted) return;
    _asking = true;
    final result = await widget.ask();
    _asking = false;
    if (!mounted) return;
    if (result == UnlockResult.noScreenLock) {
      // The phone's lock was removed. Shutting the user out of their own data would help no one.
      await ref.read(moneySettingsProvider.notifier).change(MoneySettings.current.copyWith(locked: false));
    }
    if (mounted) setState(() => MoneyLock.isOpen = result != UnlockResult.cancelled);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(moneySettingsProvider);
    if (!_locked) return widget.child;
    return Scaffold(
      backgroundColor: Money.page,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline_rounded, size: 48, color: Money.text),
              const SizedBox(height: 16),
              Text('Money is locked', style: Money.title, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              MoneyButton('Unlock', onPressed: _unlock),
            ],
          ),
        ),
      ),
    );
  }
}
