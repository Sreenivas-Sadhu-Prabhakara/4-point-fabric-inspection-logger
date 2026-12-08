import 'package:fabric_inspection/domain/units.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseCenti takes up to two decimals and nothing else', () {
    expect(parseCenti('58'), 5800);
    expect(parseCenti(' 57.5 '), 5750);
    expect(parseCenti('1,250.25'), 125025);
    expect(parseCenti('0.05'), 5);
    expect(parseCenti('1.255'), isNull);
    expect(parseCenti('-3'), isNull);
    expect(parseCenti('abc'), isNull);
    expect(parseCenti(''), isNull);
    expect(parseCenti('.5'), isNull);
  });

  test('every unit and its hundredth is a whole number of micrometres', () {
    expect(parseLength('1', umPerInch), 25400);
    expect(parseLength('0.01', umPerInch), 254);
    expect(parseLength('2.54', umPerCm), 25400);
    expect(parseLength('1', umPerYard), 914400);
    expect(parseLength('0.01', umPerYard), 9144);
    expect(parseLength('1', umPerMetre), 1000000);
    expect(parseLength('100000', umPerMetre), isNull); // over 10 km
  });

  test('formatting rounds half-up to hundredths and trims zeros', () {
    expect(formatLength(914400 * 100, umPerYard), '100');
    expect(formatLength(914400 * 1025 ~/ 10, umPerYard), '102.5');
    expect(formatLength(umPerMetre, umPerYard), '1.09'); // 1.0936…
    expect(formatLength(umPerYard, umPerMetre), '0.91'); // 0.9144
    expect(formatLength(-umPerYard * 2, umPerYard), '-2');
    expect(formatCenti(4042), '40.42');
    expect(formatCenti(4000), '40');
    expect(formatCenti(4050), '40.5');
    expect(formatCenti(7), '0.07');
    expect(toCenti(127, umPerInch), 1); // 0.005 in rounds up
    expect(toCenti(126, umPerInch), 0);
  });
}
