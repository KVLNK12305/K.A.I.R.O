import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/ledger_service.dart';
import '../../../core/services/time_audit_service.dart';
import '../../../core/theme/kairo_design_system.dart';

/// Weekly fixed commitments (classes, commute, gym…) that count against the 168 hours.
class CommitmentsCard extends ConsumerWidget {
  const CommitmentsCard({super.key});

  void _refresh(WidgetRef ref) {
    ref.invalidate(recurringBlocksProvider);
    ref.invalidate(weeklyLedgerProvider);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, [CustomRecurringBlock? existing]) async {
    final result = await showDialog<(String, double)>(
      context: context,
      builder: (_) => _CommitmentDialog(existing: existing),
    );
    if (result == null) return;
    final (title, hours) = result;
    final service = TimeAuditService();
    if (existing == null) {
      await service.addCustomRecurringBlock(title, hours, 'Other', 0xFF8E24AA);
    } else {
      await service.updateCustomRecurringBlock(existing.id, title, hours, existing.category, existing.colorHex);
    }
    if (context.mounted) _refresh(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocks = ref.watch(recurringBlocksProvider).value ?? const <CustomRecurringBlock>[];

    return KairoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Weekly commitments',
                  style: TextStyle(color: KairoTheme.textPrimary, fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(onPressed: () => _edit(context, ref), child: const Text('Add')),
            ],
          ),
          if (blocks.isEmpty)
            const Text(
              'Add fixed time like classes, work or commute so your free hours are accurate.',
              style: TextStyle(color: KairoTheme.textSecondary, fontSize: 13, height: 1.4),
            ),
          for (final block in blocks)
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _edit(context, ref, block),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: KairoTheme.md),
                      child: Text(
                        '${block.title}, ${block.hoursPerWeek.toStringAsFixed(1)}h a week',
                        style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 14),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove ${block.title}',
                  icon: const Icon(Icons.close_rounded, color: KairoTheme.textSecondary, size: 18),
                  onPressed: () async {
                    await TimeAuditService().deleteCustomRecurringBlock(block.id);
                    if (context.mounted) _refresh(ref);
                  },
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _CommitmentDialog extends StatefulWidget {
  final CustomRecurringBlock? existing;
  const _CommitmentDialog({this.existing});

  @override
  State<_CommitmentDialog> createState() => _CommitmentDialogState();
}

class _CommitmentDialogState extends State<_CommitmentDialog> {
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _hours = TextEditingController(text: widget.existing?.hoursPerWeek.toString() ?? '');
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _hours.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    final hours = double.tryParse(_hours.text.trim());
    if (title.isEmpty || hours == null || !(hours > 0 && hours <= 168)) {
      setState(() => _error = 'Enter a name and between 0 and 168 hours.');
      return;
    }
    Navigator.pop(context, (title, hours));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: KairoTheme.surface,
      title: Text(
        widget.existing == null ? 'Add commitment' : 'Edit commitment',
        style: const TextStyle(color: KairoTheme.textPrimary, fontSize: 16),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _title,
            autofocus: true,
            style: const TextStyle(color: KairoTheme.textPrimary),
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          TextField(
            controller: _hours,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(color: KairoTheme.textPrimary),
            decoration: InputDecoration(labelText: 'Hours per week', errorText: _error),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
