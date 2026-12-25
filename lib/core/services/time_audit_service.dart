import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'google_api_service.dart';
import 'ledger_service.dart';
import '../../main.dart';

/// Time taken this week only.
class UrgentOverride {
  final String title;
  final double hours;
  final String date;

  UrgentOverride({
    required this.title,
    required this.hours,
    required this.date,
  });

  /// The day it is on; entries without a readable one count until the week ends.
  bool isBefore(DateTime day) => DateTime.tryParse(date)?.isBefore(day) ?? false;

  Map<String, dynamic> toJson() => {
        'title': title,
        'hours': hours,
        'date': date,
      };

  factory UrgentOverride.fromJson(Map<String, dynamic> json) => UrgentOverride(
        title: json['title'] as String? ?? 'Urgent Task',
        hours: (json['hours'] as num?)?.toDouble() ?? 1.0,
        date: json['date'] as String? ?? '',
      );
}

class CustomRecurringBlock {
  final String id;
  final String title;
  final double hoursPerWeek;
  final String category; // e.g. 'Classes / Lectures', 'Physical / Training', 'Commute', 'Admin / Chores', 'Other'
  final int colorHex;

  CustomRecurringBlock({
    required this.id,
    required this.title,
    required this.hoursPerWeek,
    required this.category,
    this.colorHex = 0xFF8E24AA,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'hoursPerWeek': hoursPerWeek,
        'category': category,
        'colorHex': colorHex,
      };

  factory CustomRecurringBlock.fromJson(Map<String, dynamic> json) => CustomRecurringBlock(
        id: json['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
        title: json['title'] as String? ?? 'Commitment',
        hoursPerWeek: (json['hoursPerWeek'] as num?)?.toDouble() ?? 5.0,
        category: json['category'] as String? ?? 'Classes / Lectures',
        colorHex: (json['colorHex'] as num?)?.toInt() ?? 0xFF8E24AA,
      );
}

class TimeAuditResult {
  final double totalHours = 168.0;
  final double sleepHours;
  final double calendarHours;
  final double urgentHours;
  final double peakWorkHours;
  final double customRecurringHours;
  final double freeHours;
  final String brutalAssessment;
  final List<UrgentOverride> urgentOverrides;
  final List<CustomRecurringBlock> customRecurringBlocks;

  TimeAuditResult({
    required this.sleepHours,
    required this.calendarHours,
    required this.urgentHours,
    required this.peakWorkHours,
    required this.customRecurringHours,
    required this.freeHours,
    required this.brutalAssessment,
    required this.urgentOverrides,
    required this.customRecurringBlocks,
  });
}

class TimeAuditService {
  static final TimeAuditService _instance = TimeAuditService._internal();
  factory TimeAuditService() => _instance;
  TimeAuditService._internal();

  static const String _keySleepHours = 'kairo_sleep_hours_per_night';
  static const String _keyUrgentOverrides = 'kairo_urgent_overrides';
  static const String _keyUrgentWeekStart = 'kairo_urgent_week_start';
  static const String _keyCustomBlocks = 'kairo_custom_recurring_blocks';
  static const _legacySeedIds = {'classes_default', 'gym_default', 'commute_default'};

  Future<double> getSleepBaseline() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_keySleepHours) ?? 7.0; // default 7h/night
  }

  Future<void> setSleepBaseline(double hoursPerNight) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_keySleepHours, hoursPerNight);
  }

  Future<void> _autoResetIfNewWeek(SharedPreferences prefs) async {
    final storedWeekStart = prefs.getString(_keyUrgentWeekStart);
    final currentWeekStart = GoogleApiService.getStartOfCurrentWeek().toIso8601String().substring(0, 10);

    if (storedWeekStart != currentWeekStart) {
      await prefs.setStringList(_keyUrgentOverrides, []);
      await prefs.setString(_keyUrgentWeekStart, currentWeekStart);
      debugPrint("Weekly audit reset for week starting $currentWeekStart");
    }
  }

  Future<List<UrgentOverride>> getUrgentOverrides() async {
    final prefs = await SharedPreferences.getInstance();
    await _autoResetIfNewWeek(prefs);
    final list = prefs.getStringList(_keyUrgentOverrides) ?? [];
    return list.map((item) {
      try {
        return UrgentOverride.fromJson(jsonDecode(item) as Map<String, dynamic>);
      } catch (e) {
        return UrgentOverride(title: 'Urgent Task', hours: 1.0, date: '');
      }
    }).toList();
  }

  Future<void> addUrgentOverride(String title, double hours, {DateTime? day}) async {
    final prefs = await SharedPreferences.getInstance();
    await _autoResetIfNewWeek(prefs);
    final list = prefs.getStringList(_keyUrgentOverrides) ?? [];
    
    final override = UrgentOverride(
      title: title,
      hours: hours,
      date: (day ?? DateTime.now()).toIso8601String().substring(0, 10),
    );
    list.add(jsonEncode(override.toJson()));
    await prefs.setStringList(_keyUrgentOverrides, list);
  }

  /// Removes one entry equal to [entry]. They have no id of their own.
  Future<void> removeUrgentOverride(UrgentOverride entry) async {
    final prefs = await SharedPreferences.getInstance();
    await _autoResetIfNewWeek(prefs);
    final list = [...?prefs.getStringList(_keyUrgentOverrides)];
    list.remove(jsonEncode(entry.toJson()));
    await prefs.setStringList(_keyUrgentOverrides, list);
  }

  Future<List<CustomRecurringBlock>> getCustomRecurringBlocks() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_keyCustomBlocks) ?? [];
    final blocks = list.map((item) {
      try {
        return CustomRecurringBlock.fromJson(jsonDecode(item) as Map<String, dynamic>);
      } catch (e) {
        return CustomRecurringBlock(id: 'err', title: 'Commitment', hoursPerWeek: 2.0, category: 'Other');
      }
    }).toList();
    // Earlier versions pre-filled 26h/week the user never entered and couldn't edit.
    return blocks.where((b) => !_legacySeedIds.contains(b.id)).toList();
  }

  Future<void> addCustomRecurringBlock(String title, double hoursPerWeek, String category, int colorHex) async {
    final blocks = await getCustomRecurringBlocks();
    blocks.add(CustomRecurringBlock(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      hoursPerWeek: hoursPerWeek,
      category: category,
      colorHex: colorHex,
    ));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyCustomBlocks, blocks.map((b) => jsonEncode(b.toJson())).toList());
  }

  Future<void> updateCustomRecurringBlock(String id, String title, double hoursPerWeek, String category, int colorHex) async {
    final blocks = await getCustomRecurringBlocks();
    final index = blocks.indexWhere((b) => b.id == id);
    if (index != -1) {
      blocks[index] = CustomRecurringBlock(
        id: id,
        title: title,
        hoursPerWeek: hoursPerWeek,
        category: category,
        colorHex: colorHex,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_keyCustomBlocks, blocks.map((b) => jsonEncode(b.toJson())).toList());
    }
  }

  Future<void> deleteCustomRecurringBlock(String id) async {
    final blocks = await getCustomRecurringBlocks();
    blocks.removeWhere((b) => b.id == id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyCustomBlocks, blocks.map((b) => jsonEncode(b.toJson())).toList());
  }

  /// Weekly audit derived from [LedgerService], so the AI context sees the same
  /// numbers as the TIME tab.
  Future<TimeAuditResult> calculateWeeklyAudit() async {
    final ledger = await LedgerService(isar).calculateWeeklyBreakdown();
    final urgentList = await getUrgentOverrides();
    final customList = await getCustomRecurringBlocks();
    final freeHours = ledger.unobservedHours;

    String assessment;
    if (freeHours > 50) {
      assessment = "${freeHours.toStringAsFixed(1)} hours unallocated. Abundant bandwidth. Zero excuses for non-execution.";
    } else if (freeHours >= 30) {
      assessment = "${freeHours.toStringAsFixed(1)} hours free. Moderate bandwidth. Prioritize execution ruthlessly.";
    } else if (freeHours >= 15) {
      assessment = "WARNING: Only ${freeHours.toStringAsFixed(1)} hours free. Severe bandwidth compression. Cut non-essential admin.";
    } else {
      assessment = "CRITICAL: ${freeHours.toStringAsFixed(1)} hours remaining. You are in survival mode. Cancel everything non-essential NOW.";
    }

    return TimeAuditResult(
      sleepHours: ledger.sleepHours,
      calendarHours: ledger.calendarHours,
      urgentHours: ledger.urgentHours,
      peakWorkHours: ledger.observedFocusHours,
      customRecurringHours: ledger.recurringHours,
      freeHours: freeHours,
      brutalAssessment: assessment,
      urgentOverrides: urgentList,
      customRecurringBlocks: customList,
    );
  }
}
