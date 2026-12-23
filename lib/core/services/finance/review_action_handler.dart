import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:isar_community/isar.dart';
import '../../models/financial_event.dart';
import '../kairo_isar.dart';
import 'category_service.dart';

class ReviewQuickTag {
  final String actionId;
  final String label;
  final String tagId;
  final String emoji;

  const ReviewQuickTag({
    required this.actionId,
    required this.label,
    required this.tagId,
    required this.emoji,
  });
}

/// Top-level background entry point invoked by flutter_local_notifications when the user
/// taps a quick-tag action button on an unknown-payment notification without opening the app.
@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  await ReviewActionHandler.handleResponse(response);
}

class ReviewActionHandler {
  static const List<ReviewQuickTag> quickTags = [
    ReviewQuickTag(actionId: 'tag_food', label: '🍔 Food', tagId: 'Food', emoji: '🍔'),
    ReviewQuickTag(actionId: 'tag_travel', label: '🚕 Travel', tagId: 'Transport', emoji: '🚕'),
    ReviewQuickTag(actionId: 'tag_groceries', label: '🛒 Groceries', tagId: 'Groceries', emoji: '🛒'),
    ReviewQuickTag(actionId: 'tag_chai', label: '☕ Chai', tagId: 'Chai', emoji: '☕'),
    ReviewQuickTag(actionId: 'tag_split', label: '💸 Split', tagId: 'Split', emoji: '💸'),
  ];

  static const _customPrefix = 'tag:';

  /// Notification buttons for the user's first tags. Android shows three at most.
  static Future<List<ReviewQuickTag>> tagsForNotification(Isar db) async => [
        for (final c in (await CategoryService(db).all()).take(3))
          ReviewQuickTag(actionId: '$_customPrefix${c.name}', label: c.name, tagId: c.name, emoji: ''),
      ];

  static final Map<String, ReviewQuickTag> _tagByActionId = {
    for (final t in quickTags) t.actionId: t,
  };

  /// Optional UI refresh callback when tapped while the app is open.
  static void Function()? onTransactionTagged;

  static ReviewQuickTag? resolveQuickTag(String? actionId) {
    if (actionId == null || actionId.isEmpty) return null;
    if (actionId.startsWith(_customPrefix)) {
      final name = actionId.substring(_customPrefix.length);
      return ReviewQuickTag(actionId: actionId, label: name, tagId: name, emoji: '');
    }
    return _tagByActionId[actionId];
  }

  static String encodePayload({required int eventId, required String vpaOrMerchant}) {
    return jsonEncode({
      'eventId': eventId,
      'vpaOrMerchant': vpaOrMerchant,
    });
  }

  static ({int? eventId, String vpaOrMerchant}) decodePayload(String? payload) {
    if (payload == null || payload.trim().isEmpty) {
      return (eventId: null, vpaOrMerchant: '');
    }
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        final rawId = decoded['eventId'];
        final int? eventId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
        final vpa = (decoded['vpaOrMerchant'] ?? '').toString().trim();
        return (eventId: eventId, vpaOrMerchant: vpa);
      }
    } catch (_) {}
    return (eventId: null, vpaOrMerchant: '');
  }

  /// Applies the selected quick tag to [FinancialEvent] and saves/updates [VpaRule] in Isar
  /// safely inside either foreground or background isolates.
  static Future<bool> handleResponse(NotificationResponse response, {Isar? isarOverride}) async {
    try {
      final tag = resolveQuickTag(response.actionId);
      if (tag == null) return false;

      final parsed = decodePayload(response.payload);
      if (parsed.eventId == null) return false;

      final db = isarOverride ?? await openKairoIsar();
      final updated = await applyQuickTag(
        db: db,
        eventId: parsed.eventId!,
        tag: tag,
      );

      if (updated) {
        onTransactionTagged?.call();
      }
      return updated;
    } catch (e) {
      debugPrint('ReviewActionHandler background error: $e');
      return false;
    }
  }

  static Future<bool> applyQuickTag({required Isar db, required int eventId, required ReviewQuickTag tag}) async {
    final service = CategoryService(db);
    return await service.tag(eventId, await service.resolve(tag.tagId)) > 0;
  }
}
