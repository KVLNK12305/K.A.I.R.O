import 'dart:io';
import 'package:flutter/services.dart';
import 'package:isar_community/isar.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../models/financial_event.dart';

/// Puts names to the phone numbers inside UPI IDs such as 9876543210@ybl.
class ContactService {
  static const _channel = MethodChannel('com.kairo.app/finance');

  final Isar isar;

  /// Returns the contact name for each number that has one. Null means contacts can't be read.
  final Future<Map<String, String>?> Function(List<String> numbers) lookup;

  ContactService(this.isar, {this.lookup = _readContacts});

  // Handles can carry a country code in front or a counter behind: 919876543210@…, 9876543210-2@…
  static final _phone = RegExp(r'^(?:\+?91|0)?(\d{10})(?:[-._]\d{1,2})?$');

  static String? phoneIn(String upiId) {
    final at = upiId.indexOf('@');
    return at < 0 ? null : _phone.firstMatch(upiId.substring(0, at).trim())?.group(1);
  }

  static Future<bool> isAllowed() async => Platform.isAndroid && await Permission.contacts.isGranted;

  /// Asks for access, or opens app settings once Android no longer shows the question.
  static Future<bool> requestAccess() async {
    final status = await Permission.contacts.request();
    if (status.isPermanentlyDenied) await openAppSettings();
    return status.isGranted;
  }

  static Future<Map<String, String>?> _readContacts(List<String> numbers) async {
    if (!await isAllowed()) return null;
    return _channel.invokeMapMethod<String, String>('lookupContacts', {'numbers': numbers});
  }

  /// Matches [events], or every payment, against contacts. Also picks up renamed and deleted ones.
  /// Returns how many payments changed.
  Future<int> sync([List<FinancialEvent>? events]) async {
    final withPhone = [
      for (final e in events ?? await isar.financialEvents.filter().vpaOrMerchantContains('@').findAll())
        if (e.phone != null) e,
    ];
    if (withPhone.isEmpty) return 0;
    final names = await lookup({for (final e in withPhone) e.phone!}.toList());
    if (names == null) return 0;
    final changed = [
      for (final e in withPhone)
        if (e.contactName != names[e.phone]) e..contactName = names[e.phone],
    ];
    if (changed.isNotEmpty) await isar.writeTxn(() => isar.financialEvents.putAll(changed));
    return changed.length;
  }
}

extension PayeeName on FinancialEvent {
  /// The ten-digit number in the UPI ID, if it has one.
  String? get phone => ContactService.phoneIn(vpaOrMerchant);

  static String formatPhone(String p) => '${p.substring(0, 5)} ${p.substring(5)}';

  /// Who to show: what the user typed, then the contact, then the bank's or app's name, then the number.
  String get payeeName {
    final given = merchantOrEntity.trim();
    if (payeeEdited && given.isNotEmpty) return given;
    if (contactName != null) return contactName!;
    final number = phone;
    if (number != null && (given.isEmpty || given.replaceAll(RegExp(r'\D'), '').contains(number))) return formatPhone(number);
    if (given.isNotEmpty) return given;
    return vpaOrMerchant.isNotEmpty ? vpaOrMerchant : category;
  }
}
