/// Lot-level verdict: how many rolls to inspect, how many failed, the
/// area-weighted average score, and which defects cost the most points.
library;

import 'four_point.dart';
import 'model.dart';
import 'units.dart';

/// Rolls to inspect out of [rollsInLot] at [percent]%, rounded up, at least
/// one. 0 when the lot size is not known.
int requiredSample(int rollsInLot, int percent) {
  if (rollsInLot <= 0) return 0;
  final n = (rollsInLot * percent + 99) ~/ 100;
  return n < 1 ? 1 : (n > rollsInLot ? rollsInLot : n);
}

enum LotVerdict {
  incomplete('IN PROGRESS'),
  pass('ACCEPTED'),
  fail('REJECTED');

  const LotVerdict(this.label);
  final String label;
}

/// Points and count for one defect type, across a lot, before the cap.
class TypeTotal {
  const TypeTotal(this.type, this.count, this.points);
  final String type;
  final int count;
  final int points;
}

class LotResult {
  const LotResult({
    required this.scores,
    required this.inspected,
    required this.required,
    required this.rejected,
    required this.points,
    required this.lengthUm,
    required this.areaUm2,
    required this.avgScoreCenti,
    required this.avgWithin,
    required this.verdict,
    required this.reasons,
    required this.byType,
  });

  /// Roll id → its score.
  final Map<String, RollScore> scores;
  final int inspected;

  /// Sample size the rules ask for; 0 when the lot size is not entered.
  final int required;
  final int rejected;

  /// Capped points across every inspected roll.
  final int points;
  final int lengthUm;
  final BigInt areaUm2;

  /// Total points over total area — not a mean of roll scores, so a short
  /// roll cannot pull the average about.
  final int avgScoreCenti;

  /// Average at or below the lot threshold (true when none is set).
  final bool avgWithin;
  final LotVerdict verdict;
  final List<String> reasons;

  /// Most points first.
  final List<TypeTotal> byType;
}

LotResult evaluateLot(Lot lot) {
  final rules = lot.rules;
  final scores = <String, RollScore>{};
  var points = 0;
  var lengthUm = 0;
  var area = BigInt.zero;
  var rejected = 0;
  final count = <String, int>{};
  final typePoints = <String, int>{};
  for (final roll in lot.rolls) {
    final s = scoreRoll(roll, rules);
    scores[roll.id] = s;
    points += s.points;
    lengthUm += roll.lengthUm;
    area += s.areaUm2;
    if (!s.pass) rejected++;
    for (final d in roll.defects) {
      count[d.type] = (count[d.type] ?? 0) + 1;
      typePoints[d.type] =
          (typePoints[d.type] ?? 0) + rawPoints(d, rules.capWindow.um);
    }
  }
  final byType =
      [for (final t in count.keys) TypeTotal(t, count[t]!, typePoints[t]!)]
        ..sort((a, b) {
          final c = b.points.compareTo(a.points);
          return c != 0 ? c : a.type.compareTo(b.type);
        });

  final inspected = lot.rolls.length;
  final required = requiredSample(lot.rollsInLot, rules.samplePercent);
  final avgWithin =
      rules.lotThresholdCenti <= 0 ||
      withinThreshold(points, area, rules.basis, rules.lotThresholdCenti);
  final threshold = formatCenti(rules.rollThresholdCenti);
  final reasons = <String>[];
  LotVerdict verdict;
  if (inspected == 0) {
    verdict = LotVerdict.incomplete;
    reasons.add('No rolls inspected yet');
  } else if (rejected > rules.maxRejectedRolls) {
    // More failures than allowed: further rolls cannot save the lot.
    verdict = LotVerdict.fail;
    reasons.add(
      '$rejected roll${rejected == 1 ? '' : 's'} over $threshold '
      '${rules.basis.short}; at most ${rules.maxRejectedRolls} allowed',
    );
    if (!avgWithin) reasons.add(_avgReason(rules));
  } else if (inspected < required) {
    verdict = LotVerdict.incomplete;
    reasons.add(
      'Inspect ${required - inspected} more of the ${lot.rollsInLot} rolls '
      '($required = ${rules.samplePercent}%, rounded up)',
    );
  } else if (!avgWithin) {
    verdict = LotVerdict.fail;
    reasons.add(_avgReason(rules));
  } else {
    verdict = LotVerdict.pass;
    reasons.add(
      rejected == 0
          ? 'Every roll at or under $threshold ${rules.basis.short}'
          : '$rejected rejected roll${rejected == 1 ? '' : 's'}, within the '
                'allowance of ${rules.maxRejectedRolls}',
    );
    if (lot.rollsInLot == 0) {
      reasons.add('Rolls in lot not entered, so the sample size is unchecked');
    }
  }
  return LotResult(
    scores: scores,
    inspected: inspected,
    required: required,
    rejected: rejected,
    points: points,
    lengthUm: lengthUm,
    areaUm2: area,
    avgScoreCenti: scoreCenti(points, area, rules.basis),
    avgWithin: avgWithin,
    verdict: verdict,
    reasons: reasons,
    byType: byType,
  );
}

String _avgReason(Rules r) =>
    'Lot average over ${formatCenti(r.lotThresholdCenti)} ${r.basis.short}';

/// How the measured length and width compare with the ticket and the order.
class RollChecks {
  const RollChecks({this.lengthDiffUm, this.widthShortUm});

  /// Measured − ticket; null when no ticket length was entered.
  final int? lengthDiffUm;

  /// How far the roll is narrower than the ordered width; null when it is
  /// not narrower or no width was ordered.
  final int? widthShortUm;
}

RollChecks checkRoll(Roll roll, Lot lot) => RollChecks(
  lengthDiffUm: roll.ticketLengthUm > 0
      ? roll.lengthUm - roll.ticketLengthUm
      : null,
  widthShortUm: lot.specWidthUm > 0 && roll.widthUm < lot.specWidthUm
      ? lot.specWidthUm - roll.widthUm
      : null,
);
