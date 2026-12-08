import 'package:fabric_inspection/domain/lot_result.dart';
import 'package:fabric_inspection/domain/model.dart';
import 'package:fabric_inspection/domain/units.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  test('sample size: percent of the lot, rounded up, at least one', () {
    expect(requiredSample(20, 10), 2);
    expect(requiredSample(21, 10), 3);
    expect(requiredSample(5, 10), 1);
    expect(requiredSample(1, 10), 1);
    expect(requiredSample(7, 100), 7);
    expect(requiredSample(0, 10), 0);
  });

  test('worked example: one roll over the limit rejects the lot', () {
    final res = evaluateLot(exampleLot);
    expect(res.inspected, 2);
    expect(res.required, 2);
    expect(res.rejected, 1);
    expect(res.points, 51);
    expect(res.lengthUm, yd(150));
    // 51 × 3600 / (100 × 58 + 50 × 57) = 21.225…
    expect(res.avgScoreCenti, 2123);
    expect(res.verdict, LotVerdict.fail);
    expect(
      res.reasons.first,
      '1 roll over 40 per 100 sq yd; at most 0 allowed',
    );
  });

  test('a lot fails on rejections before the sample is complete', () {
    final lot = exampleLot.copyWith(rollsInLot: 100);
    final res = evaluateLot(lot);
    expect(res.required, 10);
    expect(res.verdict, LotVerdict.fail);
  });

  test('allowance for one rejected roll lets the example pass', () {
    final lot = exampleLot.copyWith(
      rules: Rules.standard.copyWith(maxRejectedRolls: 1),
    );
    final res = evaluateLot(lot);
    expect(res.verdict, LotVerdict.pass);
    expect(res.reasons.single, '1 rejected roll, within the allowance of 1');
  });

  test('incomplete until the sample is inspected', () {
    final lot = exampleLot.copyWith(rolls: [roll1], rollsInLot: 30);
    final res = evaluateLot(lot);
    expect(res.verdict, LotVerdict.incomplete);
    expect(res.reasons.single, contains('Inspect 2 more of the 30 rolls'));
  });

  test('empty lot is in progress', () {
    final res = evaluateLot(exampleLot.copyWith(rolls: []));
    expect(res.verdict, LotVerdict.incomplete);
    expect(res.avgScoreCenti, 0);
  });

  test('lot average limit rejects even when every roll passes', () {
    final lot = exampleLot.copyWith(
      rolls: [roll1],
      rollsInLot: 1,
      rules: Rules.standard.copyWith(lotThresholdCenti: 1100),
    );
    final res = evaluateLot(lot);
    expect(res.rejected, 0);
    expect(res.avgWithin, isFalse);
    expect(res.verdict, LotVerdict.fail);
    expect(res.reasons.single, 'Lot average over 11 per 100 sq yd');

    final ok = evaluateLot(
      lot.copyWith(rules: lot.rules.copyWith(lotThresholdCenti: 1200)),
    );
    expect(ok.verdict, LotVerdict.pass);
  });

  test('unknown lot size: graded, with the sample flagged unchecked', () {
    final res = evaluateLot(exampleLot.copyWith(rolls: [roll1], rollsInLot: 0));
    expect(res.verdict, LotVerdict.pass);
    expect(res.reasons.last, contains('sample size is unchecked'));
  });

  test('defects by type: most points first, before the cap', () {
    final res = evaluateLot(exampleLot);
    expect(res.byType.first.type, 'Crease mark');
    expect(res.byType.first.points, 28);
    final hole = res.byType.firstWhere((t) => t.type == 'Hole');
    expect(hole.count, 2);
    expect(hole.points, 6);
    expect(res.byType.fold<int>(0, (a, t) => a + t.points), 52);
  });

  test('length against ticket, width against order', () {
    final c1 = checkRoll(roll1, exampleLot);
    expect(c1.lengthDiffUm, 0);
    expect(c1.widthShortUm, isNull);
    final c2 = checkRoll(roll2, exampleLot);
    expect(c2.lengthDiffUm, -yd(2));
    expect(c2.widthShortUm, inch(1));
    final none = checkRoll(
      roll2.copyWith(ticketLengthUm: 0),
      exampleLot.copyWith(specWidthUm: 0),
    );
    expect(none.lengthDiffUm, isNull);
    expect(none.widthShortUm, isNull);
    expect(formatLength(c2.lengthDiffUm!, umPerYard), '-2');
  });
}
