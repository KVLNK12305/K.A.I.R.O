import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/services/ledger_service.dart';
import '../../../core/services/time_audit_service.dart';
import '../../finance/widgets/money_motion.dart';
import '../../finance/widgets/money_style.dart';
import 'time_style.dart';

/// Classes, work or commute every week, and anything that only happens this week.
class Commitments extends StatelessWidget {
  final LedgerBreakdown week;
  const Commitments(this.week, {super.key});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoneyHeading('Commitments', action: 'Add', onAction: () => CommitmentSheet.show(context)),
          if (week.recurring.isEmpty && week.oneOff.isEmpty)
            Text('Add classes, work or commute, so your free hours are right', style: Money.caption)
          else
            MoneyGroup([
              for (final b in week.recurring)
                HoursRow(
                  TimePart.commitments.icon,
                  TimePart.commitments.color,
                  title: b.title,
                  subtitle: 'Every week',
                  value: hoursText(b.hoursPerWeek),
                  onTap: () => CommitmentSheet.show(context, weekly: b),
                ),
              for (final o in week.oneOff)
                HoursRow(
                  Icons.looks_one_outlined,
                  TimePart.commitments.color,
                  title: o.title,
                  subtitle: switch (DateTime.tryParse(o.date)) {
                    final day? => 'Only ${DateFormat('EEEE').format(day)}',
                    _ => 'This week only',
                  },
                  value: hoursText(o.hours),
                  onTap: () => CommitmentSheet.show(context, oneOff: o),
                ),
            ]),
        ],
      );
}

class CommitmentSheet extends ConsumerStatefulWidget {
  final CustomRecurringBlock? weekly;
  final UrgentOverride? oneOff;
  const CommitmentSheet({super.key, this.weekly, this.oneOff});

  static Future<void> show(BuildContext context, {CustomRecurringBlock? weekly, UrgentOverride? oneOff}) => showMoneySheet<void>(
        context,
        title: weekly == null && oneOff == null ? 'Add commitment' : 'Edit commitment',
        child: CommitmentSheet(weekly: weekly, oneOff: oneOff),
      );

  @override
  ConsumerState<CommitmentSheet> createState() => _CommitmentSheetState();
}

class _CommitmentSheetState extends ConsumerState<CommitmentSheet> {
  static String _plain(double? h) => h == null ? '' : (h == h.roundToDouble() ? h.toStringAsFixed(0) : '$h');

  late final _title = TextEditingController(text: widget.weekly?.title ?? widget.oneOff?.title ?? '');
  late final _hours = TextEditingController(text: _plain(widget.weekly?.hoursPerWeek ?? widget.oneOff?.hours));
  late bool _everyWeek = widget.oneOff == null;
  late DateTime _day = DateTime.tryParse(widget.oneOff?.date ?? '') ?? DateUtils.dateOnly(DateTime.now());
  String? _titleError, _hoursError;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _hours.dispose();
    super.dispose();
  }

  Future<void> _remove() async {
    final service = TimeAuditService();
    if (widget.weekly case final b?) await service.deleteCustomRecurringBlock(b.id);
    if (widget.oneOff case final o?) await service.removeUrgentOverride(o);
  }

  void _close() {
    if (!mounted) return;
    ref.invalidate(weeklyLedgerProvider);
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    await _remove();
    _close();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final hours = double.tryParse(_hours.text.trim());
    final most = _everyWeek ? 168 : 24;
    setState(() {
      _titleError = title.isEmpty ? 'Give it a name' : null;
      _hoursError = hours == null || !(hours > 0 && hours <= most) ? 'Enter hours, up to $most' : null;
    });
    if (_titleError != null || _hoursError != null) return;
    setState(() => _saving = true);
    final service = TimeAuditService();
    final weekly = widget.weekly;
    if (_everyWeek && weekly != null) {
      await service.updateCustomRecurringBlock(weekly.id, title, hours!, weekly.category, weekly.colorHex);
    } else {
      // The new one is saved before the old one goes, so stopping halfway loses nothing
      if (_everyWeek) {
        await service.addCustomRecurringBlock(title, hours!, 'Other', 0xFF8E24AA);
      } else {
        await service.addUrgentOverride(title, hours!, day: _day);
      }
      await _remove();
    }
    _close();
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final days = [for (var i = 0; i <= 7 - today.weekday; i++) DateTime(today.year, today.month, today.day + i)];
    if (_day.isBefore(today)) days.insert(0, _day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlideSwitch<bool>(
          options: const [(true, 'Every week'), (false, 'This week only')],
          selected: _everyWeek,
          background: Money.raised,
          onSelected: (v) => setState(() => _everyWeek = v),
        ),
        const SizedBox(height: 16),
        MoneyField(controller: _title, label: 'Name', hint: 'Classes', error: _titleError),
        const SizedBox(height: 12),
        MoneyField(
          controller: _hours,
          label: _everyWeek ? 'Hours a week' : 'Hours',
          error: _hoursError,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
        ),
        if (!_everyWeek) ...[
          const SizedBox(height: 16),
          MoneyChoices<DateTime>(
            options: [for (final d in days) (d, d == today ? 'Today' : DateFormat('EEE').format(d))],
            selected: _day,
            onSelected: (d) => setState(() => _day = d),
          ),
        ],
        const SizedBox(height: 24),
        MoneyButton('Save', icon: Icons.check_rounded, onPressed: _saving ? null : _save),
        if (widget.weekly != null || widget.oneOff != null) ...[
          const SizedBox(height: 8),
          HoldToDelete(
            onDelete: _saving ? null : _delete,
            question: 'Delete this commitment?',
            note: 'Its hours will count as free again.',
          ),
        ],
      ],
    );
  }
}
