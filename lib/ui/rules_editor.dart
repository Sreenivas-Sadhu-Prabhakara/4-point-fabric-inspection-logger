import 'package:flutter/material.dart';

import '../domain/four_point.dart';
import '../domain/model.dart';
import '../domain/units.dart';
import 'common.dart';

/// The buyer's acceptance rules and the units used for entry. Reports the
/// edited [Rules], or null while a field is not a valid number.
class RulesEditor extends StatefulWidget {
  const RulesEditor({
    required this.initial,
    required this.onChanged,
    super.key,
  });

  final Rules initial;
  final ValueChanged<Rules?> onChanged;

  @override
  State<RulesEditor> createState() => _RulesEditorState();
}

class _RulesEditorState extends State<RulesEditor> {
  late Rules _rules = widget.initial;
  late final _roll = TextEditingController(
    text: formatCenti(_rules.rollThresholdCenti),
  );
  late final _lot = TextEditingController(
    text: _rules.lotThresholdCenti > 0
        ? formatCenti(_rules.lotThresholdCenti)
        : '',
  );
  late final _sample = TextEditingController(text: '${_rules.samplePercent}');
  late final _accept = TextEditingController(
    text: '${_rules.maxRejectedRolls}',
  );

  @override
  void dispose() {
    _roll.dispose();
    _lot.dispose();
    _sample.dispose();
    _accept.dispose();
    super.dispose();
  }

  int? get _rollC {
    final v = parseCenti(_roll.text);
    return v == null || v <= 0 ? null : v;
  }

  int? get _lotC => _lot.text.trim().isEmpty ? 0 : parseCenti(_lot.text);

  int? get _sampleP {
    final v = int.tryParse(_sample.text.trim());
    return v == null || v < 1 || v > 100 ? null : v;
  }

  int? get _acceptN {
    final v = int.tryParse(_accept.text.trim());
    return v == null || v < 0 ? null : v;
  }

  void _emit([Rules Function(Rules)? change]) {
    setState(() {
      if (change != null) _rules = change(_rules);
    });
    final roll = _rollC, lot = _lotC, sample = _sampleP, accept = _acceptN;
    widget.onChanged(
      roll == null || lot == null || sample == null || accept == null
          ? null
          : _rules.copyWith(
              rollThresholdCenti: roll,
              lotThresholdCenti: lot,
              samplePercent: sample,
              maxRejectedRolls: accept,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    void changed(String _) => _emit();
    const gap = SizedBox(height: 14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Units', style: text.titleMedium),
        const SizedBox(height: 8),
        _Segments<LengthUnit>(
          label: 'Roll length and positions',
          values: LengthUnit.values,
          selected: _rules.lengthUnit,
          name: (u) => u.plural,
          onChanged: (u) => _emit((r) => r.copyWith(lengthUnit: u)),
        ),
        _Segments<SizeUnit>(
          label: 'Defect size and width',
          values: SizeUnit.values,
          selected: _rules.sizeUnit,
          name: (u) => u.plural,
          onChanged: (u) => _emit((r) => r.copyWith(sizeUnit: u)),
        ),
        gap,
        Text("Buyer's acceptance rules", style: text.titleMedium),
        Text(
          "Take these from the buyer's quality manual — the figures here are "
          'only starting values.',
          style: text.bodySmall,
        ),
        const SizedBox(height: 8),
        _Segments<LengthUnit>(
          label: 'At most 4 points per linear',
          values: LengthUnit.values,
          selected: _rules.capWindow,
          name: (u) => u.name,
          onChanged: (u) => _emit((r) => r.copyWith(capWindow: u)),
        ),
        _Segments<ScoreBasis>(
          label: 'Score expressed',
          values: ScoreBasis.values,
          selected: _rules.basis,
          name: (b) => b.short,
          onChanged: (b) => _emit((r) => r.copyWith(basis: b)),
        ),
        const SizedBox(height: 8),
        NumberField(
          controller: _roll,
          label: 'Roll limit, ${_rules.basis.label}',
          helper:
              "A roll passes at or below this. 40 is a common default; "
              "check the buyer's manual.",
          error: _rollC == null ? 'A number above 0, like 40' : null,
          onChanged: changed,
        ),
        gap,
        NumberField(
          controller: _lot,
          label: 'Lot average limit (optional)',
          helper: 'Total points over total area. Blank = not used.',
          error: _lotC == null ? 'A number like 28, or blank' : null,
          onChanged: changed,
        ),
        gap,
        NumberField(
          controller: _sample,
          label: 'Rolls to inspect, % of lot',
          helper: "Rounded up. 10% is common; check the buyer's manual.",
          error: _sampleP == null ? 'A whole number from 1 to 100' : null,
          onChanged: changed,
        ),
        gap,
        NumberField(
          controller: _accept,
          label: 'Failed rolls allowed in the sample',
          helper:
              'The acceptance number from the buyer (or their ISO 2859-1 '
              'plan). 0 = any failed roll rejects the lot.',
          error: _acceptN == null ? 'A whole number, 0 or more' : null,
          onChanged: changed,
        ),
      ],
    );
  }
}

class _Segments<T> extends StatelessWidget {
  const _Segments({
    required this.label,
    required this.values,
    required this.selected,
    required this.name,
    required this.onChanged,
  });

  final String label;
  final List<T> values;
  final T selected;
  final String Function(T) name;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 4),
          SegmentedButton<T>(
            segments: [
              for (final v in values)
                ButtonSegment<T>(value: v, label: Text(name(v))),
            ],
            selected: {selected},
            showSelectedIcon: false,
            onSelectionChanged: (s) => onChanged(s.single),
          ),
        ],
      ),
    );
  }
}
