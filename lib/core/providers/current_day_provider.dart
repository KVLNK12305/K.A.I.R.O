import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The current local date (midnight). Rolls over at midnight and on app resume, so
/// providers that watch it never keep showing yesterday's data.
class CurrentDayNotifier extends StateNotifier<DateTime> with WidgetsBindingObserver {
  final DateTime Function() _clock;
  Timer? _timer;

  CurrentDayNotifier({DateTime Function() clock = DateTime.now})
      : _clock = clock,
        super(_dateOf(clock())) {
    WidgetsBinding.instance.addObserver(this);
    _scheduleRollover();
  }

  static DateTime _dateOf(DateTime t) => DateTime(t.year, t.month, t.day);

  void _scheduleRollover() {
    _timer?.cancel();
    final now = _clock();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(nextMidnight.difference(now) + const Duration(seconds: 1), refresh);
  }

  void refresh() {
    final today = _dateOf(_clock());
    if (today != state) state = today;
    _scheduleRollover();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Timers don't fire while the app is suspended.
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }
}

final currentDayProvider = StateNotifierProvider<CurrentDayNotifier, DateTime>((ref) {
  return CurrentDayNotifier();
});
