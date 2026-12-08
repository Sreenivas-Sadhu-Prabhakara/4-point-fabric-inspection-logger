import 'package:flutter/material.dart';

import '../domain/model.dart';
import '../domain/units.dart';
import 'app_scope.dart';
import 'common.dart';
import 'lot_screen.dart';
import 'rules_editor.dart';

/// Opens a new inspection lot, or edits the header and rules of [lot].
class LotForm extends StatefulWidget {
  const LotForm({this.lot, super.key});

  final Lot? lot;

  @override
  State<LotForm> createState() => _LotFormState();
}

class _LotFormState extends State<LotForm> {
  late final Book _book = BookScope.read(context).book;
  late final Lot? _old = widget.lot;
  late Rules? _rules = _old?.rules ?? _book.defaults;
  late final _date = TextEditingController(text: _old?.date ?? today());
  late final _buyer = TextEditingController(text: _old?.buyer);
  late final _order = TextEditingController(text: _old?.orderRef);
  late final _supplier = TextEditingController(text: _old?.supplier);
  late final _fabric = TextEditingController(text: _old?.fabric);
  late final _colour = TextEditingController(text: _old?.colour);
  late final _oeko = TextEditingController(text: _old?.oekoTex);
  late final _inspector = TextEditingController(
    text: _old?.inspector ?? _book.inspector,
  );
  late final _rollsInLot = TextEditingController(
    text: (_old?.rollsInLot ?? 0) > 0 ? '${_old!.rollsInLot}' : '',
  );
  late final _width = TextEditingController(
    text: (_old?.specWidthUm ?? 0) > 0
        ? formatLength(_old!.specWidthUm, _old.rules.sizeUnit.um)
        : '',
  );

  @override
  void dispose() {
    for (final c in [
      _date,
      _buyer,
      _order,
      _supplier,
      _fabric,
      _colour,
      _oeko,
      _inspector,
      _rollsInLot,
      _width,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _rollsN {
    final t = _rollsInLot.text.trim();
    if (t.isEmpty) return 0;
    final v = int.tryParse(t);
    return v == null || v < 0 || v > 100000 ? null : v;
  }

  int? get _widthUm {
    if (_width.text.trim().isEmpty) return 0;
    final rules = _rules ?? _book.defaults;
    return parseLength(_width.text, rules.sizeUnit.um);
  }

  Future<void> _save() async {
    final store = BookScope.read(context);
    final rules = _rules, rolls = _rollsN, width = _widthUm;
    if (rules == null || rolls == null || width == null) return;
    final base = _old ?? Lot(id: store.newId('lot'), date: '', buyer: '');
    final lot = base.copyWith(
      date: _date.text.trim(),
      buyer: _buyer.text.trim(),
      orderRef: _order.text.trim(),
      supplier: _supplier.text.trim(),
      fabric: _fabric.text.trim(),
      colour: _colour.text.trim(),
      oekoTex: _oeko.text.trim(),
      inspector: _inspector.text.trim(),
      rollsInLot: rolls,
      specWidthUm: width,
      rules: rules,
    );
    final error = await store.apply((b) => b.saveLot(lot));
    if (!mounted) return;
    if (error != null) return showMessage(context, error);
    if (_old != null) {
      Navigator.pop(context);
    } else {
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(builder: (_) => LotScreen(lotId: lot.id)),
      );
    }
  }

  Widget _field(TextEditingController c, String label, {String? helper}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          helperMaxLines: 2,
        ),
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unit = (_rules ?? _book.defaults).sizeUnit;
    final ok =
        _rules != null &&
        _rollsN != null &&
        _widthUm != null &&
        _buyer.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(_old == null ? 'New inspection' : 'Edit inspection'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _field(_buyer, 'Buyer *'),
          _field(_order, 'Order / PO / style'),
          _field(_supplier, 'Supplier / mill'),
          _field(_fabric, 'Fabric (quality, construction)'),
          _field(_colour, 'Colour / shade'),
          _field(
            _oeko,
            'OEKO-TEX certificate no. (if the buyer asks)',
            helper: 'Recorded on the report as declared; not checked.',
          ),
          _field(_inspector, 'Inspector'),
          _field(_date, 'Date (yyyy-mm-dd)'),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: NumberField(
              controller: _rollsInLot,
              label: 'Rolls in the lot',
              helper: 'Used to work out how many to inspect. Blank = unknown.',
              error: _rollsN == null ? 'A whole number' : null,
              onChanged: (_) => setState(() {}),
            ),
          ),
          NumberField(
            controller: _width,
            label: 'Ordered cuttable width, ${unit.plural} (optional)',
            helper: 'Rolls narrower than this are flagged.',
            error: _widthUm == null ? 'A number like 58 or 147.5' : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),
          RulesEditor(
            initial: _rules ?? _book.defaults,
            onChanged: (r) => setState(() => _rules = r),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: ok ? _save : null,
            child: Text(_old == null ? 'Start inspecting' : 'Save'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
