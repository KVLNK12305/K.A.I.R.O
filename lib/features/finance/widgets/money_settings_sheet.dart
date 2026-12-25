import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/services/finance/money_settings.dart';
import '../../../core/services/financial_ledger_service.dart';
import 'money_lock.dart';
import 'money_sheets.dart';
import 'money_style.dart';

class MoneySettingsSheet extends ConsumerStatefulWidget {
  final Future<UnlockResult> Function() ask;
  const MoneySettingsSheet({super.key, this.ask = askPhoneLock});

  static Future<void> show(BuildContext context) =>
      showMoneySheet(context, title: 'Money settings', child: const MoneySettingsSheet());

  @override
  ConsumerState<MoneySettingsSheet> createState() => _MoneySettingsSheetState();
}

class _MoneySettingsSheetState extends ConsumerState<MoneySettingsSheet> {
  late final _start = TextEditingController(text: '${MoneySettings.current.monthStart}');
  String? _startError, _lockError;

  @override
  void dispose() {
    _start.dispose();
    super.dispose();
  }

  Future<void> _change(MoneySettings next) async {
    await ref.read(moneySettingsProvider.notifier).change(next);
    refreshMoney(ref);
  }

  Future<void> _setStart(String text) async {
    final day = int.tryParse(text.trim());
    if (day == null || day < 1 || day > 28) {
      setState(() => _startError = 'Enter a day from 1 to 28');
      return;
    }
    setState(() => _startError = null);
    if (day == MoneySettings.current.monthStart) return;
    await _change(MoneySettings.current.copyWith(monthStart: day));
    ref.read(selectedMonthProvider.notifier).state = MoneyMonth.of(DateTime.now());
  }

  Future<void> _setLock(bool on) async {
    final result = await widget.ask();
    if (!mounted) return;
    if (result == UnlockResult.ok) {
      MoneyLock.isOpen = true;
      await _change(MoneySettings.current.copyWith(locked: on));
    }
    if (mounted) {
      setState(() => _lockError = result == UnlockResult.noScreenLock ? 'Set a PIN or fingerprint on your phone first' : null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(moneySettingsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoneyField(
          controller: _start,
          label: 'Month starts on day',
          keyboard: TextInputType.number,
          error: _startError,
          onChanged: _setStart,
        ),
        const SizedBox(height: 4),
        Text('Use your payday to see each salary against what it paid for', style: Money.meta),
        const SizedBox(height: 12),
        MoneySwitch('Lock Money', s.locked, _setLock, note: _lockError ?? 'Opens with your phone’s PIN or fingerprint'),
        MoneySwitch('Hide amounts', s.hidden, (v) => _change(s.copyWith(hidden: v))),
        MoneySwitch('Light theme', s.light, (v) => _change(s.copyWith(light: v)), note: 'For the Money section'),
      ],
    );
  }
}
