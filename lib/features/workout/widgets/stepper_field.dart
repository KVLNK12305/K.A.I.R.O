import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/services/workout_service.dart';
import '../../finance/widgets/money_style.dart';

/// A large number with buttons to nudge it. Tapping the number types it instead.
class StepperField extends StatelessWidget {
  final String label;
  final String unit;
  final double value;
  final double step;
  final double min;
  final double max;
  final bool whole;
  final ValueChanged<double> onChanged;
  const StepperField({
    super.key,
    required this.label,
    this.unit = '',
    required this.value,
    this.step = 1,
    this.min = 0,
    this.max = 999,
    this.whole = true,
    required this.onChanged,
  });

  void _nudge(double by) {
    HapticFeedback.selectionClick();
    onChanged((value + by).clamp(min, max));
  }

  Future<void> _type(BuildContext context) async {
    final typed = await showMoneySheet<double>(context, title: label, child: _TypeNumber(this));
    if (typed != null) onChanged(typed);
  }

  @override
  Widget build(BuildContext context) => Row(
        children: [
          RoundButton(Icons.remove_rounded, 'Less ${label.toLowerCase()}', onPressed: value <= min ? null : () => _nudge(-step)),
          Expanded(
            child: Semantics(
              button: true,
              label: '$label, ${plainNumber(value)} $unit',
              hint: 'Type a number',
              excludeSemantics: true,
              child: InkWell(
                onTap: () => _type(context),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      FittedBox(fit: BoxFit.scaleDown, child: Text(plainNumber(value), style: Money.number(36, weight: 800))),
                      Text(unit.isEmpty ? label : unit, style: Money.meta),
                    ],
                  ),
                ),
              ),
            ),
          ),
          RoundButton(Icons.add_rounded, 'More ${label.toLowerCase()}', onPressed: value >= max ? null : () => _nudge(step)),
        ],
      );
}

class _TypeNumber extends StatefulWidget {
  final StepperField field;
  const _TypeNumber(this.field);

  @override
  State<_TypeNumber> createState() => _TypeNumberState();
}

class _TypeNumberState extends State<_TypeNumber> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final f = widget.field;
    final v = double.tryParse(_text.text.trim().replaceAll(',', '.'));
    if (v == null || !v.isFinite || v < f.min || v > f.max || (f.whole && v != v.roundToDouble())) {
      setState(() => _error = 'Enter a ${f.whole ? 'whole ' : ''}number from ${plainNumber(f.min)} to ${plainNumber(f.max)}');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoneyField(
            controller: _text,
            label: widget.field.unit.isEmpty ? widget.field.label : widget.field.unit,
            hint: plainNumber(widget.field.value),
            error: _error,
            autofocus: true,
            keyboard: TextInputType.numberWithOptions(decimal: !widget.field.whole),
          ),
          const SizedBox(height: 16),
          MoneyButton('Set', onPressed: _save),
        ],
      );
}
