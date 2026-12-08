import 'package:fabric_inspection/domain/four_point.dart';
import 'package:fabric_inspection/domain/model.dart';
import 'package:fabric_inspection/domain/units.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  group('point table', () {
    test('length boundaries are inclusive at 3, 6 and 9 inches', () {
      expect(pointsForLength(inch(0.25)), 1);
      expect(pointsForLength(inch(3)), 1);
      expect(pointsForLength(inch(3.01)), 2);
      expect(pointsForLength(inch(6)), 2);
      expect(pointsForLength(inch(6.01)), 3);
      expect(pointsForLength(inch(9)), 3);
      expect(pointsForLength(inch(9.01)), 4);
      expect(pointsForLength(inch(36)), 4);
    });

    test('centimetres grade exactly against the inch lines', () {
      // 3 in is exactly 7.62 cm.
      expect(pointsForLength(parseLength('7.62', umPerCm)!), 1);
      expect(pointsForLength(parseLength('7.63', umPerCm)!), 2);
      expect(pointsForLength(parseLength('22.86', umPerCm)!), 3);
      expect(pointsForLength(parseLength('22.87', umPerCm)!), 4);
    });

    test('holes: up to 1 inch is 2, over is 4', () {
      expect(pointsForHole(inch(0.1)), 2);
      expect(pointsForHole(inch(1)), 2);
      expect(pointsForHole(inch(1.01)), 4);
      expect(pointsForHole(parseLength('2.54', umPerCm)!), 2);
      expect(pointsForHole(parseLength('2.55', umPerCm)!), 4);
    });

    test('a running defect is 4 points per yard it touches', () {
      expect(rawPoints(running('x', 'Shade', 60, 62), umPerYard), 8);
      expect(rawPoints(running('x', 'Shade', 60, 62.01), umPerYard), 12);
      expect(rawPoints(running('x', 'Shade', 0.5, 0.75), umPerYard), 4);
      expect(rawPoints(running('x', 'Shade', 9.5, 10.5), umPerYard), 8);
      expect(windowsOf(running('x', 'Shade', 10, 17), umPerYard), [
        10, 11, 12, 13, 14, 15, 16, //
      ]);
    });
  });

  group('roll score', () {
    test('worked example roll 1: cap and score', () {
      final s = scoreRoll(roll1, Rules.standard);
      expect(s.rawPoints, 20);
      expect(s.points, 19);
      expect(s.capped.single.window, 30);
      expect(s.capped.single.raw, 5);
      // 19 × 3600 / (100 × 58) = 11.793…
      expect(s.scoreCenti, 1179);
      expect(s.pass, isTrue);
      expect(s.defectCount, 6);
    });

    test('worked example roll 2 fails a limit of 40', () {
      final s = scoreRoll(roll2, Rules.standard);
      expect(s.points, 32);
      // 32 × 3600 / (50 × 57) = 40.421…
      expect(s.scoreCenti, 4042);
      expect(s.pass, isFalse);
    });

    test('a roll with no defects scores 0 and passes', () {
      final s = scoreRoll(roll1.copyWith(defects: []), Rules.standard);
      expect(s.points, 0);
      expect(s.scoreCenti, 0);
      expect(s.pass, isTrue);
    });

    test('exactly at the limit passes; a hair over fails', () {
      // 100 yd × 36 in = 100 sq yd, so the score equals the points.
      final r = Roll(
        id: 'a',
        rollNo: 'A',
        lengthUm: yd(100),
        widthUm: inch(36),
        defects: [for (var i = 0; i < 10; i++) spot('s$i', 'Slub', i * 2, 12)],
      );
      final s = scoreRoll(r, Rules.standard);
      expect(s.points, 40);
      expect(s.scoreCenti, 4000);
      expect(s.pass, isTrue);
      // 40 points on 36 in less one hundredth of an inch: 40.011…
      final narrower = scoreRoll(
        r.copyWith(widthUm: inch(35.99)),
        Rules.standard,
      );
      expect(narrower.scoreCenti, 4001);
      expect(narrower.pass, isFalse);
      // Rounds to 40.00 on display but is still over: exact compare.
      final hair = scoreRoll(r.copyWith(widthUm: inch(36) - 1), Rules.standard);
      expect(hair.scoreCenti, 4000);
      expect(hair.pass, isFalse);
    });

    test('the cap can follow linear metres instead', () {
      final r = Roll(
        id: 'm',
        rollNo: 'M',
        lengthUm: yd(10),
        widthUm: inch(36),
        defects: [
          // 0.95 yd = 0.869 m and 1.05 yd = 0.960 m: two yards, one metre.
          spot('a', 'Slub', 0.95, 12),
          spot('b', 'Slub', 1.05, 12),
        ],
      );
      expect(scoreRoll(r, Rules.standard).points, 8);
      expect(
        scoreRoll(
          r,
          Rules.standard.copyWith(capWindow: LengthUnit.metre),
        ).points,
        4,
      );
    });

    test('per 100 m² basis', () {
      final r = Roll(
        id: 'q',
        rollNo: 'Q',
        lengthUm: 100 * umPerMetre,
        widthUm: 150 * umPerCm,
        defects: [
          for (var i = 0; i < 10; i++)
            Defect(
              id: 'q$i',
              type: 'Knot',
              kind: DefectKind.spot,
              atUm: i * 5 * umPerMetre,
              sizeUm: 10 * umPerCm, // 3.94 in → 2 points
            ),
        ],
      );
      final s = scoreRoll(
        r,
        Rules.standard.copyWith(basis: ScoreBasis.per100SqM),
      );
      expect(s.points, 20);
      // 20 points on 150 m² → 13.33 per 100 m².
      expect(s.scoreCenti, 1333);
    });

    test('score of zero area is zero, never a division error', () {
      expect(scoreCenti(5, BigInt.zero, ScoreBasis.per100SqYd), 0);
      expect(
        withinThreshold(5, BigInt.zero, ScoreBasis.per100SqYd, 4000),
        isFalse,
      );
    });
  });
}
