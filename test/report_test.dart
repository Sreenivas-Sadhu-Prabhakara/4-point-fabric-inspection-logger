import 'package:fabric_inspection/domain/model.dart';
import 'package:fabric_inspection/domain/report.dart';
import 'package:fabric_inspection/domain/units.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

void main() {
  test('report carries header, roll table, verdict and defect log', () {
    final text = lotReport(exampleLot, company: 'QC Co');
    // Printed for the README / explainer.
    // ignore: avoid_print
    if (const bool.fromEnvironment('SHOW')) print(text);
    expect(text, startsWith('4-POINT FABRIC INSPECTION REPORT\nQC Co\n'));
    expect(text, contains('Order / PO: PO-2207'));
    expect(text, contains('OEKO-TEX certificate (as declared): TEST-0000'));
    expect(text, contains('Ordered cuttable width: 58 in'));
    expect(
      text,
      contains('R-01             100       58    6   19   11.79  PASS'),
    );
    expect(
      text,
      contains('R-02              50       57    2   32   40.42  FAIL'),
    );
    expect(text, contains('Lot average: 21.23 per 100 sq yd'));
    expect(text, contains('LOT RESULT: REJECTED'));
    expect(text, contains('yd 30–31: 5 points counted as 4'));
    expect(text, contains('Ticket 52 yd, measured 50 yd (-2)'));
    expect(text, contains('Width 1 in under the ordered width'));
    expect(text, contains('running 60–62 yd'));
    expect(text, contains('Inspected by:'));
  });

  test('describeDefect uses the lot units', () {
    final metric = Rules.standard.copyWith(
      lengthUnit: LengthUnit.metre,
      sizeUnit: SizeUnit.cm,
    );
    expect(describeDefect(spot('a', 'Slub', 1, 3), metric), 'spot 7.62 cm');
    expect(
      describeDefect(running('a', 'Shade', 10, 20), metric),
      'running 9.14–18.29 m',
    );
  });

  test('rolls CSV: one row per roll, units in the header', () {
    final lines = rollsCsv(exampleLot).split('\r\n');
    expect(lines.first, startsWith('date,buyer,order'));
    expect(lines.first, contains('length_yd,cuttable_width_in'));
    expect(lines[1], endsWith('R-01,D7,100,100,58,6,20,19,11.79,40,PASS'));
    expect(lines[2], endsWith('R-02,,52,50,57,2,32,32,40.42,40,FAIL'));
    expect(lines, hasLength(4)); // header, 2 rolls, trailing empty
  });

  test('defects CSV: one row per defect with points', () {
    final lines = defectsCsv(exampleLot).split('\r\n');
    expect(lines.first, 'roll,at_yd,to_yd,zone,type,kind,size_in,points,note');
    expect(lines[1], 'R-01,5,,C,Slub,spot,2,1,');
    expect(lines[5], 'R-01,60,62,C,Shade variation,running,,8,');
    expect(lines[7], 'R-02,10,17,C,Crease mark,running,,28,');
    expect(lines, hasLength(10));
  });

  test('CSV cells are quoted and formula-safe', () {
    expect(csvCell('a,b'), '"a,b"');
    expect(csvCell('say "hi"'), '"say ""hi"""');
    expect(csvCell('=SUM(A1)'), "'=SUM(A1)");
    expect(csvCell('-2'), '-2');
  });
}
