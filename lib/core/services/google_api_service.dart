import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis_auth/googleapis_auth.dart' show AuthClient;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:googleapis/calendar/v3.dart' as calendar;
import 'package:googleapis/tasks/v1.dart' as tasks_api;
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter/foundation.dart';

class GoogleApiService {
  // Sign-in state lives on the GoogleSignIn instance, so every caller must share one.
  static final GoogleApiService _instance = GoogleApiService._internal();
  factory GoogleApiService() => _instance;
  GoogleApiService._internal();

  static const _scopes = [calendar.CalendarApi.calendarScope, tasks_api.TasksApi.tasksScope];
  static const _connectedKey = 'kairo_google_connected';

  // Only access to Calendar and Tasks is requested, never the user's identity. Signing in
  // would additionally need a web client ID, which this app doesn't have.
  Future<void>? _initializing;
  Future<void> _ensureInitialized() async {
    try {
      await (_initializing ??= GoogleSignIn.instance.initialize());
    } catch (_) {
      _initializing = null;
      rethrow;
    }
  }

  bool _connected = false;
  bool get isConnected => _connected;

  /// Asks for access, showing Google's consent screen if needed.
  Future<bool> connect() async {
    try {
      await _ensureInitialized();
      await GoogleSignIn.instance.authorizationClient.authorizeScopes(_scopes);
      _connected = true;
      await (await SharedPreferences.getInstance()).setBool(_connectedKey, true);
    } catch (e) {
      debugPrint("Google connection failed: $e");
      _connected = false;
    }
    return _connected;
  }

  /// Picks up access granted earlier, without showing any UI.
  Future<bool> reconnectSilently() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_connectedKey) == false) return _connected = false;
    return _connected = await _client() != null;
  }

  Future<void> disconnect() async {
    _connected = false;
    await (await SharedPreferences.getInstance()).setBool(_connectedKey, false);
  }

  /// Tokens expire after about an hour, so a client is requested for each use.
  Future<AuthClient?> _client() async {
    try {
      await _ensureInitialized();
      final authorization = await GoogleSignIn.instance.authorizationClient.authorizationForScopes(_scopes);
      return authorization?.authClient(scopes: _scopes);
    } catch (e) {
      debugPrint("Google access unavailable: $e");
      return null;
    }
  }

  Future<List<calendar.Event>> fetchTodayEvents() async {
    if (!_connected) return [];
    
    final authClient = await _client();
    if (authClient == null) return [];

    final calendarApi = calendar.CalendarApi(authClient);
    
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59);

    try {
      final events = await calendarApi.events.list(
        'primary',
        timeMin: startOfDay.toUtc(),
        timeMax: endOfDay.toUtc(),
        orderBy: 'startTime',
        singleEvents: true,
      );
      return events.items ?? [];
    } catch (e) {
      debugPrint("Error fetching events: $e");
      return [];
    }
  }

  static DateTime getStartOfCurrentWeek() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1)); // Monday 00:00:00
  }

  Future<List<calendar.Event>> fetchWeeklyEvents() async {
    if (!_connected) return [];
    
    final authClient = await _client();
    if (authClient == null) return [];

    final calendarApi = calendar.CalendarApi(authClient);
    
    final startOfWeek = getStartOfCurrentWeek();
    final endOfWeek = startOfWeek.add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59));

    try {
      final events = await calendarApi.events.list(
        'primary',
        timeMin: startOfWeek.toUtc(),
        timeMax: endOfWeek.toUtc(),
        orderBy: 'startTime',
        singleEvents: true,
      );
      return events.items ?? [];
    } catch (e) {
      debugPrint("Error fetching weekly events: $e");
      return [];
    }
  }

  Future<List<calendar.Event>> fetchTomorrowEvents() async {
    if (!_connected) return [];
    
    final authClient = await _client();
    if (authClient == null) return [];

    final calendarApi = calendar.CalendarApi(authClient);
    
    final now = DateTime.now();
    final startOfTomorrow = DateTime(now.year, now.month, now.day + 1);
    final endOfTomorrow = DateTime(now.year, now.month, now.day + 1, 23, 59, 59);

    try {
      final events = await calendarApi.events.list(
        'primary',
        timeMin: startOfTomorrow.toUtc(),
        timeMax: endOfTomorrow.toUtc(),
        orderBy: 'startTime',
        singleEvents: true,
      );
      return events.items ?? [];
    } catch (e) {
      debugPrint("Error fetching tomorrow events: $e");
      return [];
    }
  }

  Future<List<tasks_api.Task>> fetchPendingTasks() async {
    if (!_connected) return [];

    final authClient = await _client();
    if (authClient == null) return [];

    final tasksApi = tasks_api.TasksApi(authClient);

    try {
      final tasksList = await tasksApi.tasks.list('@default', showCompleted: false);
      return tasksList.items ?? [];
    } catch (e) {
      debugPrint("Error fetching tasks: $e");
      return [];
    }
  }

  Future<bool> createEvent(String title, DateTime start, DateTime end, {String? description, List<String>? recurrence}) async {
    if (!_connected) return false;
    final authClient = await _client();
    if (authClient == null) return false;

    final calendarApi = calendar.CalendarApi(authClient);
    final event = calendar.Event(
      summary: title,
      description: description ?? 'Created by K.A.I.R.O Discipline Engine',
      start: calendar.EventDateTime(dateTime: start.toUtc()),
      end: calendar.EventDateTime(dateTime: end.toUtc()),
      recurrence: recurrence,
    );

    try {
      await calendarApi.events.insert(event, 'primary');
      debugPrint("Created Calendar Event: $title");
      return true;
    } catch (e) {
      debugPrint("Error creating calendar event: $e");
      return false;
    }
  }

  Future<bool> createKairoRitualBlocks() async {
    if (!_connected) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final rituals = [
      {
        'title': '🔥 K.A.I.R.O Morning Enforcer',
        'start': today.add(const Duration(hours: 6)),
        'end': today.add(const Duration(hours: 6, minutes: 30)),
        'desc': 'Assign peak energy tasks for the day before entropy takes hold.'
      },
      {
        'title': '⚡ Peak 1 Deep Work',
        'start': today.add(const Duration(hours: 9)),
        'end': today.add(const Duration(hours: 11)),
        'desc': 'Highest cognitive demand block. Zero distractions.'
      },
      {
        'title': '⚡ Peak 2 Deep Work',
        'start': today.add(const Duration(hours: 11)),
        'end': today.add(const Duration(hours: 12, minutes: 30)),
        'desc': 'Second wind execution block.'
      },
      {
        'title': '🧘 Recovery Block',
        'start': today.add(const Duration(hours: 14)),
        'end': today.add(const Duration(hours: 15, minutes: 30)),
        'desc': 'Low-stakes admin and recovery. Protect cognitive bandwidth.'
      },
      {
        'title': '🔪 Evening Interrogation',
        'start': today.add(const Duration(hours: 18)),
        'end': today.add(const Duration(hours: 18, minutes: 30)),
        'desc': 'Brutalist Review: confront the truth of your execution today.'
      },
    ];

    bool allSuccess = true;
    for (final r in rituals) {
      final success = await createEvent(
        r['title'] as String,
        r['start'] as DateTime,
        r['end'] as DateTime,
        description: r['desc'] as String,
        recurrence: ['RRULE:FREQ=DAILY'],
      );
      if (!success) allSuccess = false;
    }
    return allSuccess;
  }

  Future<bool> syncPeakTasksToCalendar(String peak1Title, String peak2Title) async {
    if (!_connected) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final p1Success = await createEvent(
      '⚡ PEAK 1: $peak1Title',
      today.add(const Duration(hours: 9)),
      today.add(const Duration(hours: 11)),
      description: 'K.A.I.R.O Assigned Peak 1 Objective',
    );

    final p2Success = await createEvent(
      '⚡ PEAK 2: $peak2Title',
      today.add(const Duration(hours: 11)),
      today.add(const Duration(hours: 12, minutes: 30)),
      description: 'K.A.I.R.O Assigned Peak 2 Objective',
    );

    return p1Success && p2Success;
  }
}
