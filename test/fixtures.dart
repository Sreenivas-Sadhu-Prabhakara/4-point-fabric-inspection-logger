import 'package:fabric_inspection/domain/four_point.dart';
import 'package:fabric_inspection/domain/model.dart';
import 'package:fabric_inspection/domain/units.dart';

/// The worked example used in the README and on the explainer page.
/// Names are made up.
int yd(num v) => (v * 100).round() * (umPerYard ~/ 100);
int inch(num v) => (v * 100).round() * (umPerInch ~/ 100);

Defect spot(String id, String type, num atYd, num sizeIn) => Defect(
  id: id,
  type: type,
  kind: DefectKind.spot,
  atUm: yd(atYd),
  sizeUm: inch(sizeIn),
);

Defect hole(String id, num atYd, num diaIn) => Defect(
  id: id,
  type: 'Hole',
  kind: DefectKind.hole,
  atUm: yd(atYd),
  sizeUm: inch(diaIn),
);

Defect running(String id, String type, num fromYd, num toYd) => Defect(
  id: id,
  type: type,
  kind: DefectKind.running,
  atUm: yd(fromYd),
  toUm: yd(toYd),
);

/// 100 yd × 58 in. 20 points before the cap, 19 after: 11.79 / 100 sq yd.
final Roll roll1 = Roll(
  id: 'r1',
  rollNo: 'R-01',
  lengthUm: yd(100),
  widthUm: inch(58),
  ticketLengthUm: yd(100),
  dyeLot: 'D7',
  defects: [
    spot('d1', 'Slub', 5, 2), // 1
    spot('d2', 'Float', 12.5, 5), // 2
    hole('d3', 30, 0.5), // 2 ┐ same yard: 5 → 4
    spot('d4', 'Stain / oil spot', 30.6, 8), // 3 ┘
    running('d5', 'Shade variation', 60, 62), // 2 yards × 4
    spot('d6', 'Thick place', 88, 12), // 4
  ],
);

/// 50 yd × 57 in, ticketed 52 yd. 32 points: 40.42 — fails a limit of 40.
final Roll roll2 = Roll(
  id: 'r2',
  rollNo: 'R-02',
  lengthUm: yd(50),
  widthUm: inch(57),
  ticketLengthUm: yd(52),
  defects: [
    running('e1', 'Crease mark', 10, 17), // 7 yards × 4
    hole('e2', 25, 1.5), // 4
  ],
);

final Lot exampleLot = Lot(
  id: 'lot1',
  date: '2026-12-08',
  buyer: 'Northwind Apparel',
  orderRef: 'PO-2207',
  supplier: 'Sri Lakshmi Mills',
  fabric: 'Cotton poplin 40s x 40s',
  colour: 'Navy',
  oekoTex: 'TEST-0000',
  inspector: 'Meena',
  rollsInLot: 20,
  specWidthUm: inch(58),
  rolls: [roll1, roll2],
);
