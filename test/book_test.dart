import 'dart:convert';

import 'package:fabric_inspection/domain/four_point.dart';
import 'package:fabric_inspection/domain/model.dart';
import 'package:fabric_inspection/domain/units.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

Matcher refused(String text) => throwsA(
  isA<InspectionException>().having((e) => e.message, 'message', text),
);

void main() {
  final lot = Lot(id: 'L', date: '2026-12-08', buyer: 'B', rollsInLot: 2);
  final roll = Roll(id: 'r', rollNo: '1', lengthUm: yd(50), widthUm: inch(58));
  Book withRoll() => Book.empty.saveLot(lot).saveRoll('L', roll);

  test('lot header is validated', () {
    expect(
      () => Book.empty.saveLot(lot.copyWith(buyer: ' ')),
      refused('Enter the buyer'),
    );
    expect(
      () => Book.empty.saveLot(lot.copyWith(date: '8/12/2026')),
      refused('Date must be yyyy-mm-dd'),
    );
    expect(
      () => Book.empty.saveLot(
        lot.copyWith(rules: Rules.standard.copyWith(samplePercent: 0)),
      ),
      refused('Sample must be 1 to 100% of rolls'),
    );
    final b = Book.empty.saveLot(lot);
    expect(b.lots.single.buyer, 'B');
    final edited = b.saveLot(b.lots.single.copyWith(buyer: 'C'));
    expect(edited.lots.single.buyer, 'C');
  });

  test('rolls: numbers unique, size required, lot size respected', () {
    final b = withRoll();
    expect(
      () => b.saveRoll('L', roll.copyWith().copyWithId('r2')),
      refused('Roll 1 is already in this lot'),
    );
    expect(
      () => b.saveRoll('L', roll.copyWithId('r2', rollNo: '2', widthUm: 0)),
      refused('Enter the cuttable width'),
    );
    final full = b.saveRoll('L', roll.copyWithId('r2', rollNo: '2'));
    expect(
      () => full.saveRoll('L', roll.copyWithId('r3', rollNo: '3')),
      refused('The lot has 2 rolls and all are inspected'),
    );
    expect(
      () => full.saveLot(full.lots.single.copyWith(rollsInLot: 1)),
      refused('2 rolls are already inspected; the lot cannot hold fewer'),
    );
  });

  test('defects must fit the roll and have a size', () {
    final b = withRoll();
    expect(
      () => b.addDefect('L', 'r', spot('d', 'Slub', 51, 2)),
      refused('That position is beyond the roll end'),
    );
    expect(
      () => b.addDefect('L', 'r', spot('d', 'Slub', 5, 0)),
      refused('Enter the defect size'),
    );
    expect(
      () => b.addDefect('L', 'r', spot('d', ' ', 5, 1)),
      refused('Pick or type the defect'),
    );
    expect(
      () => b.addDefect('L', 'r', running('d', 'Shade', 10, 10)),
      refused('A running defect must end after it starts'),
    );
    expect(
      () => b.addDefect('L', 'r', running('d', 'Shade', 40, 50.5)),
      refused('It cannot run past the roll end'),
    );
  });

  test('defects are kept in position order; removing one works', () {
    var b = withRoll();
    b = b.addDefect('L', 'r', spot('b', 'Slub', 30, 2));
    b = b.addDefect('L', 'r', hole('a', 3, 0.5));
    final ds = b.lots.single.rolls.single.defects;
    expect(ds.map((d) => d.id), ['a', 'b']);
    b = b.removeDefect('L', 'r', 'a');
    expect(b.lots.single.rolls.single.defects.single.id, 'b');
  });

  test('editing a roll keeps its defects and refuses cutting them off', () {
    var b = withRoll().addDefect('L', 'r', spot('d', 'Slub', 45, 2));
    b = b.saveRoll('L', roll.copyWith(rollNo: '1A', defects: const []));
    expect(b.lots.single.rolls.single.rollNo, '1A');
    expect(b.lots.single.rolls.single.defects, hasLength(1));
    expect(
      () => b.saveRoll('L', roll.copyWith(lengthUm: yd(40))),
      refused('A defect is logged beyond that length; remove it first'),
    );
  });

  test('removing rolls and lots', () {
    final b = withRoll();
    expect(b.removeRoll('L', 'r').lots.single.rolls, isEmpty);
    expect(b.removeLot('L').lots, isEmpty);
  });

  test('JSON round trip keeps every field', () {
    final b = Book(
      company: 'QC Co',
      inspector: 'Meena',
      defaults: Rules.standard.copyWith(
        sizeUnit: SizeUnit.cm,
        lotThresholdCenti: 2800,
        maxRejectedRolls: 1,
      ),
      lots: [exampleLot],
    );
    final back = Book.fromJson(jsonDecode(jsonEncode(b.toJson())));
    expect(jsonEncode(back.toJson()), jsonEncode(b.toJson()));
    expect(back.lots.single.rolls[0].defects[4].kind, DefectKind.running);
    expect(back.defaults.lotThresholdCenti, 2800);
  });

  test('a stored document that is not a book is a FormatException', () {
    expect(() => Book.fromJson('nope'), throwsFormatException);
    expect(() => Book.fromJson({'lots': 'nope'}), throwsFormatException);
  });
}

extension on Roll {
  Roll copyWithId(String id, {String? rollNo, int? widthUm}) => Roll(
    id: id,
    rollNo: rollNo ?? this.rollNo,
    lengthUm: lengthUm,
    widthUm: widthUm ?? this.widthUm,
  );
}
