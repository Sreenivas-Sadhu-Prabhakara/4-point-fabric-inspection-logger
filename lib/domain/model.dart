/// The inspection book: lots (one buyer order / shipment each), the rolls
/// inspected in each, and the defects logged on each roll. Immutable values
/// with JSON; every change goes through [Book] and is validated there.
library;

import 'four_point.dart';
import 'units.dart';

class InspectionException implements Exception {
  const InspectionException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Where across the width a defect sits.
enum Zone {
  left('L', 'Left edge'),
  centre('C', 'Body'),
  right('R', 'Right edge');

  const Zone(this.code, this.label);
  final String code;
  final String label;
}

/// Common woven/knit defect names offered in the picker. Free text is allowed
/// too, so a buyer's own defect code can be used.
const List<String> defectTypes = <String>[
  'Slub',
  'Thick place',
  'Thin place',
  'Missing end',
  'Broken pick',
  'Float',
  'Knot',
  'Reed mark',
  'Starting mark',
  'Hole',
  'Cut / tear',
  'Stain / oil spot',
  'Shade variation',
  'Barre',
  'Crease mark',
  'Print defect',
  'Snag',
  'Other',
];

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

int _int(Object? v) => v is int ? v : 0;
String _str(Object? v) => v is String ? v : '';

/// One defect on one roll.
///
/// * [DefectKind.spot]: [sizeUm] is its longest dimension, in any direction.
/// * [DefectKind.hole]: [sizeUm] is its diameter.
/// * [DefectKind.running]: runs along the roll from [atUm] to [toUm];
///   [sizeUm] is unused.
///
/// [atUm] is how far from the start of the roll it is (the counter reading).
class Defect {
  const Defect({
    required this.id,
    required this.type,
    required this.kind,
    required this.atUm,
    this.sizeUm = 0,
    this.toUm = 0,
    this.zone = Zone.centre,
    this.note = '',
  });

  final String id;
  final String type;
  final DefectKind kind;
  final int sizeUm;
  final int atUm;
  final int toUm;
  final Zone zone;
  final String note;

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type,
    'kind': kind.name,
    'sizeUm': sizeUm,
    'atUm': atUm,
    'toUm': toUm,
    'zone': zone.name,
    'note': note,
  };

  factory Defect.fromJson(Map<String, Object?> j) => Defect(
    id: _str(j['id']),
    type: _str(j['type']),
    kind: _enumByName(DefectKind.values, j['kind'], DefectKind.spot),
    sizeUm: _int(j['sizeUm']),
    atUm: _int(j['atUm']),
    toUm: _int(j['toUm']),
    zone: _enumByName(Zone.values, j['zone'], Zone.centre),
    note: _str(j['note']),
  );
}

class Roll {
  const Roll({
    required this.id,
    required this.rollNo,
    required this.lengthUm,
    required this.widthUm,
    this.ticketLengthUm = 0,
    this.dyeLot = '',
    this.note = '',
    this.defects = const <Defect>[],
  });

  final String id;
  final String rollNo;

  /// Length actually measured on the inspection machine.
  final int lengthUm;

  /// Cuttable width as measured (the width the score is computed on).
  final int widthUm;

  /// Length on the supplier's ticket, or 0 if not recorded.
  final int ticketLengthUm;
  final String dyeLot;
  final String note;
  final List<Defect> defects;

  Roll copyWith({
    String? rollNo,
    int? lengthUm,
    int? widthUm,
    int? ticketLengthUm,
    String? dyeLot,
    String? note,
    List<Defect>? defects,
  }) => Roll(
    id: id,
    rollNo: rollNo ?? this.rollNo,
    lengthUm: lengthUm ?? this.lengthUm,
    widthUm: widthUm ?? this.widthUm,
    ticketLengthUm: ticketLengthUm ?? this.ticketLengthUm,
    dyeLot: dyeLot ?? this.dyeLot,
    note: note ?? this.note,
    defects: defects ?? this.defects,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'rollNo': rollNo,
    'lengthUm': lengthUm,
    'widthUm': widthUm,
    'ticketLengthUm': ticketLengthUm,
    'dyeLot': dyeLot,
    'note': note,
    'defects': [for (final d in defects) d.toJson()],
  };

  factory Roll.fromJson(Map<String, Object?> j) => Roll(
    id: _str(j['id']),
    rollNo: _str(j['rollNo']),
    lengthUm: _int(j['lengthUm']),
    widthUm: _int(j['widthUm']),
    ticketLengthUm: _int(j['ticketLengthUm']),
    dyeLot: _str(j['dyeLot']),
    note: _str(j['note']),
    defects: [
      for (final d in (j['defects'] as List?) ?? const <Object?>[])
        Defect.fromJson((d as Map).cast<String, Object?>()),
    ],
  );
}

/// The buyer's acceptance rules, copied onto each lot when it is opened so a
/// later change to the defaults never regrades an old report.
class Rules {
  const Rules({
    this.lengthUnit = LengthUnit.yard,
    this.sizeUnit = SizeUnit.inch,
    this.capWindow = LengthUnit.yard,
    this.basis = ScoreBasis.per100SqYd,
    this.rollThresholdCenti = 4000,
    this.lotThresholdCenti = 0,
    this.samplePercent = 10,
    this.maxRejectedRolls = 0,
  });

  final LengthUnit lengthUnit;
  final SizeUnit sizeUnit;

  /// At most 4 points are counted in any one linear yard (or metre, if the
  /// buyer's manual says so).
  final LengthUnit capWindow;
  final ScoreBasis basis;

  /// A roll passes when its score is at or below this, in hundredths.
  final int rollThresholdCenti;

  /// The lot's area-weighted average must be at or below this; 0 = not used.
  final int lotThresholdCenti;

  /// Share of the lot's rolls to inspect, rounded up.
  final int samplePercent;

  /// Most rejected rolls in the sample for the lot to pass (acceptance number).
  final int maxRejectedRolls;

  static const Rules standard = Rules();

  Rules copyWith({
    LengthUnit? lengthUnit,
    SizeUnit? sizeUnit,
    LengthUnit? capWindow,
    ScoreBasis? basis,
    int? rollThresholdCenti,
    int? lotThresholdCenti,
    int? samplePercent,
    int? maxRejectedRolls,
  }) => Rules(
    lengthUnit: lengthUnit ?? this.lengthUnit,
    sizeUnit: sizeUnit ?? this.sizeUnit,
    capWindow: capWindow ?? this.capWindow,
    basis: basis ?? this.basis,
    rollThresholdCenti: rollThresholdCenti ?? this.rollThresholdCenti,
    lotThresholdCenti: lotThresholdCenti ?? this.lotThresholdCenti,
    samplePercent: samplePercent ?? this.samplePercent,
    maxRejectedRolls: maxRejectedRolls ?? this.maxRejectedRolls,
  );

  /// Why these rules cannot be used, or null.
  String? problem() {
    if (rollThresholdCenti <= 0) return 'Roll threshold must be above 0';
    if (lotThresholdCenti < 0) return 'Lot threshold cannot be negative';
    if (samplePercent < 1 || samplePercent > 100) {
      return 'Sample must be 1 to 100% of rolls';
    }
    if (maxRejectedRolls < 0) return 'Rejected-roll allowance cannot be < 0';
    return null;
  }

  Map<String, Object?> toJson() => {
    'lengthUnit': lengthUnit.name,
    'sizeUnit': sizeUnit.name,
    'capWindow': capWindow.name,
    'basis': basis.name,
    'rollThresholdCenti': rollThresholdCenti,
    'lotThresholdCenti': lotThresholdCenti,
    'samplePercent': samplePercent,
    'maxRejectedRolls': maxRejectedRolls,
  };

  factory Rules.fromJson(Map<String, Object?> j) => Rules(
    lengthUnit: _enumByName(
      LengthUnit.values,
      j['lengthUnit'],
      LengthUnit.yard,
    ),
    sizeUnit: _enumByName(SizeUnit.values, j['sizeUnit'], SizeUnit.inch),
    capWindow: _enumByName(LengthUnit.values, j['capWindow'], LengthUnit.yard),
    basis: _enumByName(ScoreBasis.values, j['basis'], ScoreBasis.per100SqYd),
    rollThresholdCenti: j['rollThresholdCenti'] is int
        ? j['rollThresholdCenti']! as int
        : 4000,
    lotThresholdCenti: _int(j['lotThresholdCenti']),
    samplePercent: j['samplePercent'] is int ? j['samplePercent']! as int : 10,
    maxRejectedRolls: _int(j['maxRejectedRolls']),
  );
}

/// One inspection: a buyer's order or a supplier's delivery of one fabric.
class Lot {
  const Lot({
    required this.id,
    required this.date,
    required this.buyer,
    this.supplier = '',
    this.orderRef = '',
    this.fabric = '',
    this.colour = '',
    this.oekoTex = '',
    this.inspector = '',
    this.rollsInLot = 0,
    this.specWidthUm = 0,
    this.rules = Rules.standard,
    this.rolls = const <Roll>[],
  });

  final String id;

  /// `yyyy-mm-dd`.
  final String date;
  final String buyer;
  final String supplier;
  final String orderRef;
  final String fabric;
  final String colour;

  /// OEKO-TEX certificate or label number, as printed — recorded on the
  /// report when the buyer asks for it; never checked by the app.
  final String oekoTex;
  final String inspector;

  /// How many rolls the lot holds; 0 = not entered (no sample check).
  final int rollsInLot;

  /// The cuttable width ordered; 0 = not entered.
  final int specWidthUm;
  final Rules rules;
  final List<Roll> rolls;

  String get title {
    final ref = orderRef.isEmpty ? '' : ' · $orderRef';
    return '$buyer$ref';
  }

  Roll? rollById(String id) {
    for (final r in rolls) {
      if (r.id == id) return r;
    }
    return null;
  }

  Lot copyWith({
    String? date,
    String? buyer,
    String? supplier,
    String? orderRef,
    String? fabric,
    String? colour,
    String? oekoTex,
    String? inspector,
    int? rollsInLot,
    int? specWidthUm,
    Rules? rules,
    List<Roll>? rolls,
  }) => Lot(
    id: id,
    date: date ?? this.date,
    buyer: buyer ?? this.buyer,
    supplier: supplier ?? this.supplier,
    orderRef: orderRef ?? this.orderRef,
    fabric: fabric ?? this.fabric,
    colour: colour ?? this.colour,
    oekoTex: oekoTex ?? this.oekoTex,
    inspector: inspector ?? this.inspector,
    rollsInLot: rollsInLot ?? this.rollsInLot,
    specWidthUm: specWidthUm ?? this.specWidthUm,
    rules: rules ?? this.rules,
    rolls: rolls ?? this.rolls,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'date': date,
    'buyer': buyer,
    'supplier': supplier,
    'orderRef': orderRef,
    'fabric': fabric,
    'colour': colour,
    'oekoTex': oekoTex,
    'inspector': inspector,
    'rollsInLot': rollsInLot,
    'specWidthUm': specWidthUm,
    'rules': rules.toJson(),
    'rolls': [for (final r in rolls) r.toJson()],
  };

  factory Lot.fromJson(Map<String, Object?> j) => Lot(
    id: _str(j['id']),
    date: _str(j['date']),
    buyer: _str(j['buyer']),
    supplier: _str(j['supplier']),
    orderRef: _str(j['orderRef']),
    fabric: _str(j['fabric']),
    colour: _str(j['colour']),
    oekoTex: _str(j['oekoTex']),
    inspector: _str(j['inspector']),
    rollsInLot: _int(j['rollsInLot']),
    specWidthUm: _int(j['specWidthUm']),
    rules: j['rules'] is Map
        ? Rules.fromJson((j['rules']! as Map).cast<String, Object?>())
        : Rules.standard,
    rolls: [
      for (final r in (j['rolls'] as List?) ?? const <Object?>[])
        Roll.fromJson((r as Map).cast<String, Object?>()),
    ],
  );
}

/// Everything the app keeps: the lots, plus defaults for the next lot.
class Book {
  const Book({
    this.lots = const <Lot>[],
    this.defaults = Rules.standard,
    this.company = '',
    this.inspector = '',
  });

  final List<Lot> lots;
  final Rules defaults;

  /// Printed at the top of every report.
  final String company;

  /// Pre-filled on each new lot.
  final String inspector;

  static const Book empty = Book();

  Lot? lotById(String id) {
    for (final l in lots) {
      if (l.id == id) return l;
    }
    return null;
  }

  Book copyWith({
    List<Lot>? lots,
    Rules? defaults,
    String? company,
    String? inspector,
  }) => Book(
    lots: lots ?? this.lots,
    defaults: defaults ?? this.defaults,
    company: company ?? this.company,
    inspector: inspector ?? this.inspector,
  );

  Book withSettings({
    required Rules defaults,
    required String company,
    required String inspector,
  }) {
    final p = defaults.problem();
    if (p != null) throw InspectionException(p);
    return copyWith(
      defaults: defaults,
      company: company.trim(),
      inspector: inspector.trim(),
    );
  }

  /// Adds [lot], or replaces the lot with the same id. Rolls are kept as
  /// they are; header and rules are validated.
  Book saveLot(Lot lot) {
    if (lot.buyer.trim().isEmpty) {
      throw const InspectionException('Enter the buyer');
    }
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(lot.date)) {
      throw const InspectionException('Date must be yyyy-mm-dd');
    }
    if (lot.rollsInLot < 0) {
      throw const InspectionException('Rolls in lot cannot be negative');
    }
    if (lot.rollsInLot > 0 && lot.rolls.length > lot.rollsInLot) {
      throw InspectionException(
        '${lot.rolls.length} rolls are already inspected; the lot cannot '
        'hold fewer',
      );
    }
    final p = lot.rules.problem();
    if (p != null) throw InspectionException(p);
    final exists = lotById(lot.id) != null;
    return copyWith(
      lots: exists
          ? [for (final l in lots) l.id == lot.id ? lot : l]
          : [lot, ...lots],
    );
  }

  Book removeLot(String lotId) => copyWith(
    lots: [
      for (final l in lots)
        if (l.id != lotId) l,
    ],
  );

  Lot _lot(String lotId) {
    final l = lotById(lotId);
    if (l == null) throw const InspectionException('That lot is gone');
    return l;
  }

  Book _replaceLot(Lot lot) =>
      copyWith(lots: [for (final l in lots) l.id == lot.id ? lot : l]);

  /// Adds [roll] to the lot, or replaces the roll with the same id (keeping
  /// its defects, which must still fit on the roll).
  Book saveRoll(String lotId, Roll roll) {
    final lot = _lot(lotId);
    final no = roll.rollNo.trim();
    if (no.isEmpty) throw const InspectionException('Enter the roll number');
    for (final r in lot.rolls) {
      if (r.id != roll.id &&
          r.rollNo.trim().toLowerCase() == no.toLowerCase()) {
        throw InspectionException('Roll $no is already in this lot');
      }
    }
    if (roll.lengthUm <= 0) {
      throw const InspectionException('Enter the inspected length');
    }
    if (roll.widthUm <= 0) {
      throw const InspectionException('Enter the cuttable width');
    }
    if (roll.ticketLengthUm < 0) {
      throw const InspectionException('Ticket length cannot be negative');
    }
    final existing = lot.rollById(roll.id);
    final kept = roll.copyWith(
      rollNo: no,
      defects: existing?.defects ?? roll.defects,
    );
    for (final d in kept.defects) {
      final end = d.kind == DefectKind.running ? d.toUm : d.atUm;
      if (end > kept.lengthUm) {
        throw const InspectionException(
          'A defect is logged beyond that length; remove it first',
        );
      }
    }
    if (existing == null &&
        lot.rollsInLot > 0 &&
        lot.rolls.length >= lot.rollsInLot) {
      throw InspectionException(
        'The lot has ${lot.rollsInLot} rolls and all are inspected',
      );
    }
    return _replaceLot(
      lot.copyWith(
        rolls: existing == null
            ? [...lot.rolls, kept]
            : [for (final r in lot.rolls) r.id == kept.id ? kept : r],
      ),
    );
  }

  Book removeRoll(String lotId, String rollId) {
    final lot = _lot(lotId);
    return _replaceLot(
      lot.copyWith(
        rolls: [
          for (final r in lot.rolls)
            if (r.id != rollId) r,
        ],
      ),
    );
  }

  /// Logs [d] on a roll. Refused if it does not fit the roll or has no size.
  Book addDefect(String lotId, String rollId, Defect d) {
    final lot = _lot(lotId);
    final roll = lot.rollById(rollId);
    if (roll == null) throw const InspectionException('That roll is gone');
    final problem = defectProblem(d, roll.lengthUm);
    if (problem != null) throw InspectionException(problem);
    final defects = [...roll.defects, d.copyTrimmed()]
      ..sort((a, b) => a.atUm.compareTo(b.atUm));
    return _replaceLot(
      lot.copyWith(
        rolls: [
          for (final r in lot.rolls)
            r.id == rollId ? r.copyWith(defects: defects) : r,
        ],
      ),
    );
  }

  Book removeDefect(String lotId, String rollId, String defectId) {
    final lot = _lot(lotId);
    return _replaceLot(
      lot.copyWith(
        rolls: [
          for (final r in lot.rolls)
            r.id == rollId
                ? r.copyWith(
                    defects: [
                      for (final d in r.defects)
                        if (d.id != defectId) d,
                    ],
                  )
                : r,
        ],
      ),
    );
  }

  Map<String, Object?> toJson() => {
    'version': 1,
    'company': company,
    'inspector': inspector,
    'defaults': defaults.toJson(),
    'lots': [for (final l in lots) l.toJson()],
  };

  /// Throws [FormatException] for anything that is not a book.
  factory Book.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('not a book');
    final j = json.cast<String, Object?>();
    try {
      return Book(
        company: _str(j['company']),
        inspector: _str(j['inspector']),
        defaults: j['defaults'] is Map
            ? Rules.fromJson((j['defaults']! as Map).cast<String, Object?>())
            : Rules.standard,
        lots: [
          for (final l in (j['lots'] as List?) ?? const <Object?>[])
            Lot.fromJson((l as Map).cast<String, Object?>()),
        ],
      );
    } on TypeError {
      throw const FormatException('not a book');
    }
  }
}

/// Why [d] cannot be logged on a roll [rollLengthUm] long, or null.
String? defectProblem(Defect d, int rollLengthUm) {
  if (d.type.trim().isEmpty) return 'Pick or type the defect';
  if (d.atUm < 0) return 'Position cannot be negative';
  if (d.atUm > rollLengthUm) return 'That position is beyond the roll end';
  switch (d.kind) {
    case DefectKind.spot:
    case DefectKind.hole:
      if (d.sizeUm <= 0) return 'Enter the defect size';
    case DefectKind.running:
      if (d.toUm <= d.atUm) return 'A running defect must end after it starts';
      if (d.toUm > rollLengthUm) return 'It cannot run past the roll end';
  }
  return null;
}

extension on Defect {
  Defect copyTrimmed() => Defect(
    id: id,
    type: type.trim(),
    kind: kind,
    sizeUm: kind == DefectKind.running ? 0 : sizeUm,
    atUm: atUm,
    toUm: kind == DefectKind.running ? toUm : 0,
    zone: zone,
    note: note.trim(),
  );
}
