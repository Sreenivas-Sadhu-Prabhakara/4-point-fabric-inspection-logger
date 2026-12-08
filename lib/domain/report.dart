/// The inspection report (plain text, for the buyer or the supplier) and the
/// CSV exports (one row per roll; one row per defect).
library;

import 'four_point.dart';
import 'lot_result.dart';
import 'model.dart';
import 'units.dart';

String _pad(String s, int w) => s.length >= w ? s : s.padRight(w);
String _lpad(String s, int w) => s.length >= w ? s : s.padLeft(w);

/// How a defect is described on the report and in the list: `spot 2.5 in`,
/// `hole 0.75 in`, `running 10–12.5 yd`.
String describeDefect(Defect d, Rules r) => switch (d.kind) {
  DefectKind.spot =>
    'spot ${formatLength(d.sizeUm, r.sizeUnit.um)} '
        '${r.sizeUnit.symbol}',
  DefectKind.hole =>
    'hole ${formatLength(d.sizeUm, r.sizeUnit.um)} '
        '${r.sizeUnit.symbol}',
  DefectKind.running =>
    'running ${formatLength(d.atUm, r.lengthUnit.um)}'
        '–${formatLength(d.toUm, r.lengthUnit.um)} ${r.lengthUnit.symbol}',
};

/// The full report for [lot], ready to share or print.
String lotReport(Lot lot, {String company = ''}) {
  final r = lot.rules;
  final res = evaluateLot(lot);
  final lu = r.lengthUnit;
  final su = r.sizeUnit;
  final b = StringBuffer();
  void line([String s = '']) => b.writeln(s);
  const rule = '------------------------------------------------------------';

  line('4-POINT FABRIC INSPECTION REPORT');
  if (company.isNotEmpty) line(company);
  line('Date: ${lot.date}');
  line('Buyer: ${lot.buyer}');
  if (lot.orderRef.isNotEmpty) line('Order / PO: ${lot.orderRef}');
  if (lot.supplier.isNotEmpty) line('Supplier: ${lot.supplier}');
  if (lot.fabric.isNotEmpty) line('Fabric: ${lot.fabric}');
  if (lot.colour.isNotEmpty) line('Colour: ${lot.colour}');
  if (lot.oekoTex.isNotEmpty) {
    line('OEKO-TEX certificate (as declared): ${lot.oekoTex}');
  }
  if (lot.specWidthUm > 0) {
    line(
      'Ordered cuttable width: ${formatLength(lot.specWidthUm, su.um)} '
      '${su.symbol}',
    );
  }
  if (lot.inspector.isNotEmpty) line('Inspector: ${lot.inspector}');
  line(rule);
  line(
    'Rules: 4-point system, max $capPerWindow points per linear '
    '${r.capWindow.name}; score in ${r.basis.label}',
  );
  line(
    'Roll limit: ${formatCenti(r.rollThresholdCenti)}'
    '${r.lotThresholdCenti > 0 ? ' · lot average limit: ${formatCenti(r.lotThresholdCenti)}' : ''}',
  );
  line(
    'Sample: ${r.samplePercent}% of rolls · rejected rolls allowed: '
    '${r.maxRejectedRolls}',
  );
  line(
    'Rolls in lot: ${lot.rollsInLot > 0 ? lot.rollsInLot : 'not entered'}'
    '${res.required > 0 ? ' · sample: ${res.required}' : ''}'
    ' · inspected: ${res.inspected}',
  );
  line(rule);
  line(
    '${_pad('Roll', 10)}${_lpad('Len ${lu.symbol}', 10)}'
    '${_lpad('Wid ${su.symbol}', 9)}${_lpad('Def', 5)}${_lpad('Pts', 5)}'
    '${_lpad('Score', 8)}  Result',
  );
  for (final roll in lot.rolls) {
    final s = res.scores[roll.id]!;
    line(
      '${_pad(roll.rollNo, 10)}'
      '${_lpad(formatLength(roll.lengthUm, lu.um), 10)}'
      '${_lpad(formatLength(roll.widthUm, su.um), 9)}'
      '${_lpad('${s.defectCount}', 5)}${_lpad('${s.points}', 5)}'
      '${_lpad(formatCenti(s.scoreCenti), 8)}  ${s.pass ? 'PASS' : 'FAIL'}',
    );
  }
  line(rule);
  line(
    'Total: ${res.inspected} rolls, ${formatLength(res.lengthUm, lu.um)} '
    '${lu.symbol}, ${res.points} points',
  );
  line(
    'Lot average: ${formatCenti(res.avgScoreCenti)} ${r.basis.short} · '
    'rejected rolls: ${res.rejected}',
  );
  line('LOT RESULT: ${res.verdict.label}');
  for (final reason in res.reasons) {
    line('  - $reason');
  }

  if (res.byType.isNotEmpty) {
    line(rule);
    line('Defects by type (points before the per-${r.capWindow.name} cap)');
    for (final t in res.byType) {
      line(
        '${_pad(t.type, 22)}${_lpad('${t.count}', 5)}x'
        '${_lpad('${t.points}', 6)} pt${t.points == 1 ? '' : 's'}',
      );
    }
  }

  for (final roll in lot.rolls) {
    final s = res.scores[roll.id]!;
    final checks = checkRoll(roll, lot);
    line(rule);
    line(
      'Roll ${roll.rollNo}${roll.dyeLot.isEmpty ? '' : ' · dye lot ${roll.dyeLot}'}'
      ' · ${s.points} pts · ${formatCenti(s.scoreCenti)} · '
      '${s.pass ? 'PASS' : 'FAIL'}',
    );
    final diff = checks.lengthDiffUm;
    if (diff != null) {
      line(
        '  Ticket ${formatLength(roll.ticketLengthUm, lu.um)} ${lu.symbol}, '
        'measured ${formatLength(roll.lengthUm, lu.um)} ${lu.symbol} '
        '(${diff >= 0 ? '+' : ''}${formatLength(diff, lu.um)})',
      );
    }
    final short = checks.widthShortUm;
    if (short != null) {
      line(
        '  Width ${formatLength(short, su.um)} ${su.symbol} under the '
        'ordered width',
      );
    }
    for (final c in s.capped) {
      line(
        '  ${r.capWindow.symbol} ${c.window}–${c.window + 1}: ${c.raw} points '
        'counted as $capPerWindow',
      );
    }
    if (roll.defects.isEmpty) line('  No defects');
    for (final d in roll.defects) {
      final p = rawPoints(d, r.capWindow.um);
      line(
        '  @ ${_lpad(formatLength(d.atUm, lu.um), 7)} ${lu.symbol}  '
        '${d.zone.code}  ${_pad(d.type, 18)} ${_pad(describeDefect(d, r), 22)}'
        '${_lpad('$p', 3)} pt${p == 1 ? '' : 's'}'
        '${d.note.isEmpty ? '' : '  (${d.note})'}',
      );
    }
    if (roll.note.isNotEmpty) line('  Note: ${roll.note}');
  }
  line(rule);
  line('Position @ = distance from roll start. L/C/R = left edge, body,');
  line('right edge. Points per ASTM D5430 4-point table; limits are the');
  line("buyer's own.");
  line();
  line('Inspected by: ____________    Approved by: ____________');
  return b.toString();
}

/// RFC 4180 quoting, plus a leading `'` on cells a spreadsheet would run as a
/// formula.
String csvCell(String v) {
  var s = v;
  if (s.isNotEmpty && '=+-@'.contains(s[0]) && double.tryParse(s) == null) {
    s = "'$s";
  }
  if (s.contains(RegExp(r'[",\r\n]'))) s = '"${s.replaceAll('"', '""')}"';
  return s;
}

String _csv(List<List<String>> rows) =>
    '${rows.map((r) => r.map(csvCell).join(',')).join('\r\n')}\r\n';

/// One row per roll. Lengths and widths are in the lot's own units, named in
/// the header.
String rollsCsv(Lot lot) {
  final r = lot.rules;
  final res = evaluateLot(lot);
  final lu = r.lengthUnit.symbol;
  final su = r.sizeUnit.symbol;
  final rows = <List<String>>[
    [
      'date',
      'buyer',
      'order',
      'supplier',
      'fabric',
      'colour',
      'roll',
      'dye_lot',
      'ticket_length_$lu',
      'length_$lu',
      'cuttable_width_$su',
      'defects',
      'points_before_cap',
      'points',
      'score_${r.basis.name}',
      'roll_limit',
      'result',
    ],
  ];
  for (final roll in lot.rolls) {
    final s = res.scores[roll.id]!;
    rows.add([
      lot.date,
      lot.buyer,
      lot.orderRef,
      lot.supplier,
      lot.fabric,
      lot.colour,
      roll.rollNo,
      roll.dyeLot,
      roll.ticketLengthUm > 0
          ? formatLength(roll.ticketLengthUm, r.lengthUnit.um)
          : '',
      formatLength(roll.lengthUm, r.lengthUnit.um),
      formatLength(roll.widthUm, r.sizeUnit.um),
      '${s.defectCount}',
      '${s.rawPoints}',
      '${s.points}',
      formatCenti(s.scoreCenti),
      formatCenti(r.rollThresholdCenti),
      s.pass ? 'PASS' : 'FAIL',
    ]);
  }
  return _csv(rows);
}

/// One row per defect, in roll order then position.
String defectsCsv(Lot lot) {
  final r = lot.rules;
  final lu = r.lengthUnit.symbol;
  final su = r.sizeUnit.symbol;
  final rows = <List<String>>[
    [
      'roll',
      'at_$lu',
      'to_$lu',
      'zone',
      'type',
      'kind',
      'size_$su',
      'points',
      'note',
    ],
  ];
  for (final roll in lot.rolls) {
    for (final d in roll.defects) {
      rows.add([
        roll.rollNo,
        formatLength(d.atUm, r.lengthUnit.um),
        d.kind == DefectKind.running
            ? formatLength(d.toUm, r.lengthUnit.um)
            : '',
        d.zone.code,
        d.type,
        d.kind.name,
        d.kind == DefectKind.running
            ? ''
            : formatLength(d.sizeUm, r.sizeUnit.um),
        '${rawPoints(d, r.capWindow.um)}',
        d.note,
      ]);
    }
  }
  return _csv(rows);
}
