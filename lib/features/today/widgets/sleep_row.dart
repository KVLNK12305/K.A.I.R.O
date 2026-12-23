import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/sleep_log.dart';
import '../../../core/services/ledger_service.dart';
import '../../../core/services/sleep_intelligence_service.dart';
import '../../../core/services/time_audit_service.dart';
import '../../../core/theme/kairo_design_system.dart';
import '../../../main.dart';
import 'today_controls.dart';

class SleepRow extends ConsumerWidget {
  const SleepRow({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, SleepLog? log) async {
    final hours = log?.hoursSlept ?? await TimeAuditService().getSleepBaseline();
    if (!context.mounted) return;
    await showTodaySheet<void>(context, _SleepSheet(hours: hours, quality: log?.qualityRating ?? 3));
    if (!context.mounted) return;
    ref.invalidate(todaySleepLogProvider);
    ref.invalidate(weeklyLedgerProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = ref.watch(todaySleepLogProvider).value;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: () => _open(context, ref, log),
      leading: const Icon(Icons.bedtime_outlined, color: KairoTheme.textSecondary),
      title: Text(
        log == null ? 'Log last night\'s sleep' : 'Slept ${log.hoursSlept.toStringAsFixed(1)} hours',
        style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 16),
      ),
    );
  }
}

class _SleepSheet extends StatefulWidget {
  final double hours;
  final int quality;
  const _SleepSheet({required this.hours, required this.quality});

  @override
  State<_SleepSheet> createState() => _SleepSheetState();
}

class _SleepSheetState extends State<_SleepSheet> {
  late double _hours = widget.hours.clamp(3.0, 12.0);
  late int _quality = widget.quality;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Slept ${_hours.toStringAsFixed(2)} hours', style: KairoTheme.title),
        Slider(value: _hours, min: 3, max: 12, divisions: 36, onChanged: (v) => setState(() => _hours = v)),
        const Text('How rested do you feel? (1 to 5)', style: TextStyle(color: KairoTheme.textSecondary, fontSize: 14)),
        const SizedBox(height: KairoTheme.sm),
        Wrap(
          spacing: KairoTheme.sm,
          children: [
            for (var q = 1; q <= 5; q++)
              PickChip(label: '$q', selected: _quality == q, onTap: () => setState(() => _quality = q)),
          ],
        ),
        const SizedBox(height: KairoTheme.xl),
        BigButton(
          label: 'Save',
          onPressed: () async {
            await SleepIntelligenceService(isar).logSleep(date: DateTime.now(), hours: _hours, quality: _quality);
            if (context.mounted) Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
