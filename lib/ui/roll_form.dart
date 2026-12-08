import 'package:flutter/material.dart';

import '../domain/model.dart';
import '../domain/units.dart';
import 'app_scope.dart';
import 'common.dart';
import 'roll_screen.dart';

/// Adds a roll to a lot, or edits [rollId]'s details.
class RollForm extends StatefulWidget {
  const RollForm({required this.lotId, this.rollId, super.key});

  final String lotId;
  final String? rollId;

  @override
  State<RollForm> createState() => _RollFormState();
}

class _RollFormState extends State<RollForm> {
  late final Lot _lot = BookScope.read(context).book.lotById(widget.lotId)!;
  late final Roll? _old = widget.rollId == null
      ? null
      : _lot.rollById(widget.rollId!);
  late final LengthUnit _lu = _lot.rules.lengthUnit;
  late final SizeUnit _su = _lot.rules.sizeUnit;

  late final _no = TextEditingController(text: _old?.rollNo);
  late final _length = TextEditingController(
    text: _old == null ? '' : formatLength(_old.lengthUm, _lu.um),
  );
  late final _width = TextEditingController(text: _initialWidth());
  late final _ticket = TextEditingController(
    text: (_old?.ticketLengthUm ?? 0) > 0
        ? formatLength(_old!.ticketLengthUm, _lu.um)
        : '',
  );
  late final _dyeLot = TextEditingController(text: _old?.dyeLot);
  late final _note = TextEditingController(text: _old?.note);

  /// The roll's own width, else the last roll's, else the ordered width.
  String _initialWidth() {
    final um =
        _old?.widthUm ??
        (_lot.rolls.isNotEmpty ? _lot.rolls.last.widthUm : _lot.specWidthUm);
    return um > 0 ? formatLength(um, _su.um) : '';
  }

  @override
  void dispose() {
    for (final c in [_no, _length, _width, _ticket, _dyeLot, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _positive(TextEditingController c, int unitUm) {
    final v = parseLength(c.text, unitUm);
    return v == null || v <= 0 ? null : v;
  }

  int? get _ticketUm =>
      _ticket.text.trim().isEmpty ? 0 : parseLength(_ticket.text, _lu.um);

  Future<void> _save() async {
    final store = BookScope.read(context);
    final length = _positive(_length, _lu.um);
    final width = _positive(_width, _su.um);
    final ticket = _ticketUm;
    if (length == null || width == null || ticket == null) return;
    final roll = Roll(
      id: _old?.id ?? store.newId('roll'),
      rollNo: _no.text.trim(),
      lengthUm: length,
      widthUm: width,
      ticketLengthUm: ticket,
      dyeLot: _dyeLot.text.trim(),
      note: _note.text.trim(),
    );
    final error = await store.apply((b) => b.saveRoll(widget.lotId, roll));
    if (!mounted) return;
    if (error != null) return showMessage(context, error);
    if (_old != null) {
      Navigator.pop(context);
    } else {
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => RollScreen(lotId: widget.lotId, rollId: roll.id),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    void changed(String _) => setState(() {});
    final lengthBad =
        _length.text.trim().isNotEmpty && _positive(_length, _lu.um) == null;
    final widthBad =
        _width.text.trim().isNotEmpty && _positive(_width, _su.um) == null;
    final ok =
        _no.text.trim().isNotEmpty &&
        _positive(_length, _lu.um) != null &&
        _positive(_width, _su.um) != null &&
        _ticketUm != null;
    const gap = SizedBox(height: 14);
    return Scaffold(
      appBar: AppBar(title: Text(_old == null ? 'Add roll' : 'Edit roll')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _no,
            autofocus: _old == null,
            decoration: const InputDecoration(labelText: 'Roll number *'),
            onChanged: changed,
          ),
          gap,
          NumberField(
            controller: _length,
            label: 'Inspected length, ${_lu.plural} *',
            helper: 'The length measured on the frame — the score uses it.',
            error: lengthBad ? 'A number like 102.5' : null,
            onChanged: changed,
          ),
          gap,
          NumberField(
            controller: _width,
            label: 'Cuttable width, ${_su.plural} *',
            helper: 'Usable width inside the selvedges, as measured.',
            error: widthBad ? 'A number like 58' : null,
            onChanged: changed,
          ),
          gap,
          NumberField(
            controller: _ticket,
            label: 'Ticket length, ${_lu.plural} (optional)',
            helper: "From the supplier's roll ticket, to show any shortage.",
            error: _ticketUm == null ? 'A number, or blank' : null,
            onChanged: changed,
          ),
          gap,
          TextField(
            controller: _dyeLot,
            decoration: const InputDecoration(labelText: 'Dye lot / shade'),
          ),
          gap,
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'Note'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: ok ? _save : null,
            child: Text(_old == null ? 'Start logging defects' : 'Save'),
          ),
        ],
      ),
    );
  }
}
