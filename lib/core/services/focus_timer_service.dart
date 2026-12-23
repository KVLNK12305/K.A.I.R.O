import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../main.dart';
import '../models/focus_session.dart';
import '../providers/current_day_provider.dart';
import 'notification_service.dart';
import 'wellbeing_service.dart';
import 'home_widget_sync_service.dart';

class FocusTimerState {
  final FocusSession? activeSession;
  final int secondsRemaining;
  final bool isRunning;
  final bool isPaused;
  final int distractionCount;

  const FocusTimerState({
    this.activeSession,
    this.secondsRemaining = 0,
    this.isRunning = false,
    this.isPaused = false,
    this.distractionCount = 0,
  });

  FocusTimerState copyWith({
    FocusSession? activeSession,
    int? secondsRemaining,
    bool? isRunning,
    bool? isPaused,
    int? distractionCount,
  }) {
    return FocusTimerState(
      activeSession: activeSession ?? this.activeSession,
      secondsRemaining: secondsRemaining ?? this.secondsRemaining,
      isRunning: isRunning ?? this.isRunning,
      isPaused: isPaused ?? this.isPaused,
      distractionCount: distractionCount ?? this.distractionCount,
    );
  }
}

class FocusTimerController extends StateNotifier<FocusTimerState> with WidgetsBindingObserver {
  final Isar isar;
  Timer? _timer;
  // Wall-clock deadline, so time spent with the app suspended still counts down.
  // Null while paused.
  DateTime? _endsAt;

  static const String _storageKey = 'kairo_active_focus_session';

  FocusTimerController(this.isar) : super(const FocusTimerState()) {
    WidgetsBinding.instance.addObserver(this);
    restored = _restore();
  }

  /// Completes once any session left over from a previous run has been picked up.
  late final Future<void> restored;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _timer != null) {
      _onTick(_timer!);
    } else if (state == AppLifecycleState.paused && this.state.isRunning && !this.state.isPaused) {
      _countExitUnlessLocked();
    }
  }

  /// Switching to another app is a distraction; locking the phone to work is not.
  Future<void> _countExitUnlessLocked() async {
    if (!await WellbeingService.isDeviceInUse()) return;
    if (!mounted || !state.isRunning) return;
    state = state.copyWith(distractionCount: state.distractionCount + 1);
    await _persist();
  }

  // Android can kill the app at any point in a session, so it is saved on every change.
  Future<void> _persist() async {
    final session = state.activeSession;
    if (session == null) return;
    final snapshot = jsonEncode({
      'title': session.title,
      'peakTaskId': session.peakTaskId,
      'startTime': session.startTime.toIso8601String(),
      'plannedMinutes': session.plannedDurationMinutes,
      'endsAt': _endsAt?.toIso8601String(),
      'secondsRemaining': state.secondsRemaining,
      'distractions': state.distractionCount,
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, snapshot);
  }

  Future<void> _clearPersisted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || !mounted || state.isRunning) return;

      final data = jsonDecode(raw) as Map<String, dynamic>;
      final endsAt = data['endsAt'] == null ? null : DateTime.parse(data['endsAt'] as String);
      final session = FocusSession(
        startTime: DateTime.parse(data['startTime'] as String),
        title: data['title'] as String,
        peakTaskId: data['peakTaskId'] as String?,
        plannedDurationMinutes: data['plannedMinutes'] as int,
      );
      final remaining = endsAt == null
          ? data['secondsRemaining'] as int
          : endsAt.difference(DateTime.now()).inSeconds.clamp(0, session.plannedDurationMinutes * 60);

      _endsAt = endsAt;
      state = FocusTimerState(
        activeSession: session,
        secondsRemaining: remaining,
        isRunning: true,
        isPaused: endsAt == null,
        distractionCount: data['distractions'] as int,
      );
      if (remaining <= 0) {
        await completeSession();
      } else {
        _timer = Timer.periodic(const Duration(seconds: 1), _onTick);
      }
    } catch (e) {
      debugPrint('Could not restore focus session: $e');
      await _clearPersisted();
    }
  }

  void _beginCountdown(int seconds, String title) {
    final endsAt = DateTime.now().add(Duration(seconds: seconds));
    _endsAt = endsAt;
    WellbeingService.setFocusMode(true, endsAt: endsAt);
    NotificationService().scheduleFocusEnd(endsAt, title).catchError((e) {
      debugPrint('Could not schedule focus end alert: $e');
    });
  }

  void _stopCountdown() {
    _endsAt = null;
    WellbeingService.setFocusMode(false);
    NotificationService().cancelFocusEnd().catchError((e) {
      debugPrint('Could not cancel focus end alert: $e');
    });
  }

  void startSession(String title, {String? peakTaskId, int durationMinutes = 25}) {
    _timer?.cancel();
    final session = FocusSession(
      startTime: DateTime.now(),
      title: title.isEmpty ? 'Deep Work Block' : title,
      peakTaskId: peakTaskId,
      plannedDurationMinutes: durationMinutes,
    );

    state = FocusTimerState(
      activeSession: session,
      secondsRemaining: durationMinutes * 60,
      isRunning: true,
      isPaused: false,
      distractionCount: 0,
    );
    _beginCountdown(durationMinutes * 60, session.title);
    _timer = Timer.periodic(const Duration(seconds: 1), _onTick);
    _persist();
  }

  void _onTick(Timer timer) {
    final endsAt = _endsAt;
    if (!state.isRunning || state.isPaused || endsAt == null) return;

    final remaining = endsAt.difference(DateTime.now()).inSeconds;
    if (remaining <= 0) {
      state = state.copyWith(secondsRemaining: 0);
      completeSession();
    } else {
      state = state.copyWith(secondsRemaining: remaining);
    }
  }

  void pauseSession() {
    if (state.isRunning && !state.isPaused) {
      _stopCountdown();
      state = state.copyWith(isPaused: true);
      _persist();
    }
  }

  void resumeSession() {
    if (state.isRunning && state.isPaused) {
      _beginCountdown(state.secondsRemaining, state.activeSession!.title);
      state = state.copyWith(isPaused: false);
      _persist();
    }
  }

  Future<FocusSession?> completeSession() async {
    _timer?.cancel();
    _timer = null;
    final deadline = _endsAt;
    final session = state.activeSession;
    if (session == null) {
      state = const FocusTimerState();
      return null;
    }

    final ranToEnd = state.secondsRemaining <= 0;
    if (ranToEnd) {
      // The end alert is due right now; leave it to fire rather than cancelling it.
      _endsAt = null;
      WellbeingService.setFocusMode(false);
    } else {
      _stopCountdown();
    }

    final totalPlannedSeconds = session.plannedDurationMinutes * 60;
    final elapsedSeconds = totalPlannedSeconds - state.secondsRemaining;
    final actualMinutes = (elapsedSeconds / 60).round();

    // A session that finished while the app was closed ended at its deadline, not now.
    session.endTime = ranToEnd && deadline != null ? deadline : DateTime.now();
    session.actualDurationMinutes = actualMinutes > 0 ? actualMinutes : 1;
    session.distractionCount = state.distractionCount;
    session.completed = ranToEnd;

    await isar.writeTxn(() async {
      await isar.focusSessions.put(session);
    });
    await _clearPersisted();

    // Update native Android home screen widgets
    HomeWidgetSyncService.syncTaskPulseData();
    HomeWidgetSyncService.syncDailyAuditData();
    HomeWidgetSyncService.syncEnergyArcData();

    if (mounted) state = const FocusTimerState();
    return session;
  }

  void cancelSession() {
    _timer?.cancel();
    _timer = null;
    _stopCountdown();
    _clearPersisted();
    state = const FocusTimerState();
  }
}

final focusTimerProvider = StateNotifierProvider<FocusTimerController, FocusTimerState>((ref) {
  return FocusTimerController(isar);
});

/// Minutes of focus logged today; recomputes whenever a session starts or ends.
final todayFocusMinutesProvider = FutureProvider.autoDispose<int>((ref) async {
  ref.watch(currentDayProvider);
  ref.watch(focusTimerProvider.select((s) => s.isRunning));
  final sessions = await FocusService(isar).getTodaySessions();
  return sessions.fold<int>(0, (sum, s) => sum + s.actualDurationMinutes);
});

class FocusService {
  final Isar isar;
  FocusService(this.isar);

  Future<List<FocusSession>> getTodaySessions() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    return await isar.focusSessions.filter().startTimeGreaterThan(startOfDay).findAll();
  }

  Future<List<FocusSession>> getRecentSessions({int limit = 10}) async {
    return await isar.focusSessions.where().sortByStartTimeDesc().limit(limit).findAll();
  }

  Future<double> getTodayTotalFocusHours() async {
    final sessions = await getTodaySessions();
    final totalMinutes = sessions.fold<int>(0, (sum, s) => sum + s.actualDurationMinutes);
    return totalMinutes / 60.0;
  }
}
