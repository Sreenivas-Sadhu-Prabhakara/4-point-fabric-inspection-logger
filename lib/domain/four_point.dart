/// The 4-point system for grading woven and knitted fabric (as written in
/// ASTM D5430 and in most buyers' quality manuals):
///
/// | defect                         | points |
/// |--------------------------------|--------|
/// | up to 3 in long                | 1      |
/// | over 3 in, up to 6 in          | 2      |
/// | over 6 in, up to 9 in          | 3      |
/// | over 9 in                      | 4      |
/// | hole/opening up to 1 in across | 2      |
/// | hole/opening over 1 in         | 4      |
/// | running defect                 | 4 per linear yard it touches |
///
/// No more than 4 points are counted in any one linear yard. The roll's score
/// is points per 100 square yards of the inspected length × cuttable width:
///
///     points × 3600 / (yards inspected × cuttable width in inches)
///
/// All arithmetic here is on integers; the score ratio is held exactly in
/// [BigInt] and only rounded (half-up, to hundredths) for display.
library;

import 'model.dart';
import 'units.dart';

enum DefectKind {
  spot('Spot / line', 'length'),
  hole('Hole', 'diameter'),
  running('Running', 'from–to');

  const DefectKind(this.label, this.measure);
  final String label;
  final String measure;
}

/// The area the score is expressed per.
enum ScoreBasis {
  per100SqYd('points / 100 sq yd', 'per 100 sq yd'),
  per100SqM('points / 100 m²', 'per 100 m²');

  const ScoreBasis(this.label, this.short);
  final String label;
  final String short;

  /// The basis area in square micrometres.
  BigInt get areaUm2 => switch (this) {
    per100SqYd => BigInt.from(100) * _yd * _yd,
    per100SqM => BigInt.from(100) * _m * _m,
  };
}

final BigInt _yd = BigInt.from(umPerYard);
final BigInt _m = BigInt.from(umPerMetre);

/// The most points any one linear yard (or metre) can carry.
const int capPerWindow = 4;

/// Points for a spot or line defect [lengthUm] long, measured in any
/// direction.
int pointsForLength(int lengthUm) {
  if (lengthUm <= 3 * umPerInch) return 1;
  if (lengthUm <= 6 * umPerInch) return 2;
  if (lengthUm <= 9 * umPerInch) return 3;
  return 4;
}

/// Points for a hole or opening [diameterUm] across.
int pointsForHole(int diameterUm) => diameterUm <= umPerInch ? 2 : 4;

/// The linear yards (or metres), counted from 0 at the start of the roll,
/// that defect [d] falls in.
List<int> windowsOf(Defect d, int windowUm) {
  final first = d.atUm ~/ windowUm;
  if (d.kind != DefectKind.running) return [first];
  // A run ending exactly on a yard mark does not reach into the next yard.
  final last = (d.toUm - 1) ~/ windowUm;
  return [for (var w = first; w <= (last < first ? first : last); w++) w];
}

/// Points for [d] before the per-yard cap.
int rawPoints(Defect d, int windowUm) => switch (d.kind) {
  DefectKind.spot => pointsForLength(d.sizeUm),
  DefectKind.hole => pointsForHole(d.sizeUm),
  DefectKind.running => capPerWindow * windowsOf(d, windowUm).length,
};

/// A linear yard where the defects added up to more than the cap.
class CappedWindow {
  const CappedWindow(this.window, this.raw);

  /// 0 = the first yard of the roll.
  final int window;
  final int raw;
}

/// Totals for one roll.
class RollScore {
  const RollScore({
    required this.rawPoints,
    required this.points,
    required this.areaUm2,
    required this.scoreCenti,
    required this.pass,
    required this.capped,
    required this.defectCount,
  });

  /// Before the per-yard cap.
  final int rawPoints;

  /// After the cap — the figure the score uses.
  final int points;
  final BigInt areaUm2;

  /// Points per basis area, in hundredths, rounded half-up.
  final int scoreCenti;

  /// Exact comparison of the unrounded score with the threshold.
  final bool pass;
  final List<CappedWindow> capped;
  final int defectCount;
}

/// [points] over [areaUm2], per basis area, in hundredths (half-up).
/// 0 when there is no area.
int scoreCenti(int points, BigInt areaUm2, ScoreBasis basis) {
  if (areaUm2 <= BigInt.zero) return 0;
  final num = BigInt.from(points) * basis.areaUm2 * BigInt.from(100);
  return ((num * BigInt.two + areaUm2) ~/ (areaUm2 * BigInt.two)).toInt();
}

/// Whether [points] over [areaUm2] is at or below [thresholdCenti] —
/// compared exactly, so 40.004 does not pass a threshold of 40.
bool withinThreshold(
  int points,
  BigInt areaUm2,
  ScoreBasis basis,
  int thresholdCenti,
) {
  if (areaUm2 <= BigInt.zero) return points == 0;
  return BigInt.from(points) * basis.areaUm2 * BigInt.from(100) <=
      BigInt.from(thresholdCenti) * areaUm2;
}

/// Points, cap and verdict for [roll] under [rules].
RollScore scoreRoll(Roll roll, Rules rules) {
  final windowUm = rules.capWindow.um;
  final perWindow = <int, int>{};
  var raw = 0;
  for (final d in roll.defects) {
    if (d.kind == DefectKind.running) {
      for (final w in windowsOf(d, windowUm)) {
        perWindow[w] = (perWindow[w] ?? 0) + capPerWindow;
      }
    } else {
      final w = d.atUm ~/ windowUm;
      perWindow[w] = (perWindow[w] ?? 0) + rawPoints(d, windowUm);
    }
    raw += rawPoints(d, windowUm);
  }
  var points = 0;
  final capped = <CappedWindow>[];
  for (final w in perWindow.keys.toList()..sort()) {
    final p = perWindow[w]!;
    if (p > capPerWindow) capped.add(CappedWindow(w, p));
    points += p > capPerWindow ? capPerWindow : p;
  }
  final area = BigInt.from(roll.lengthUm) * BigInt.from(roll.widthUm);
  return RollScore(
    rawPoints: raw,
    points: points,
    areaUm2: area,
    scoreCenti: scoreCenti(points, area, rules.basis),
    pass: withinThreshold(points, area, rules.basis, rules.rollThresholdCenti),
    capped: capped,
    defectCount: roll.defects.length,
  );
}
