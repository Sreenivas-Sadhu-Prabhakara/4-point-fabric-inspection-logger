/// Lengths, held as whole micrometres (µm) in an `int`.
///
/// Inches, centimetres, yards and metres are all exact whole numbers of
/// micrometres, and so is one hundredth of each — so a defect typed in
/// centimetres and graded against inch boundaries is compared exactly, with
/// no binary-float rounding at the 3-, 6- and 9-inch lines.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

const int umPerInch = 25400;
const int umPerCm = 10000;
const int umPerYard = 914400;
const int umPerMetre = 1000000;

/// Longest roll (or position along it) accepted: 10 km. Far beyond any roll,
/// small enough that length × width stays exact even on the web.
const int maxLengthUm = 10000000000;

/// Unit for roll length and for where a defect sits along the roll.
enum LengthUnit {
  yard('yd', 'yards', umPerYard),
  metre('m', 'metres', umPerMetre);

  const LengthUnit(this.symbol, this.plural, this.um);
  final String symbol;
  final String plural;
  final int um;
}

/// Unit for a defect's size and for fabric width.
enum SizeUnit {
  inch('in', 'inches', umPerInch),
  cm('cm', 'centimetres', umPerCm);

  const SizeUnit(this.symbol, this.plural, this.um);
  final String symbol;
  final String plural;
  final int um;
}

/// Reads a non-negative decimal with at most two decimals (`58`, `57.5`,
/// `102.25`) as hundredths, or `null`. A longer fraction is refused, never
/// silently rounded.
int? parseCenti(String raw, {int maxWhole = 100000000}) {
  final s = raw.trim().replaceAll(',', '');
  final m = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  final whole = int.parse(m.group(1)!);
  if (whole > maxWhole) return null;
  final frac = int.parse((m.group(2) ?? '').padRight(2, '0'));
  return whole * 100 + frac;
}

/// `57.5` in a unit of [unitUm] micrometres → micrometres, or `null` when it
/// is not a number or longer than [maxLengthUm].
int? parseLength(String raw, int unitUm) {
  final centi = parseCenti(raw);
  if (centi == null) return null;
  // Every unit is a multiple of 100 µm, so this division is exact.
  final um = centi * (unitUm ~/ 100);
  return um > maxLengthUm ? null : um;
}

/// Hundredths as `12`, `12.5` or `12.41` — trailing zeros dropped.
String formatCenti(int centi) {
  final negative = centi < 0;
  final abs = negative ? -centi : centi;
  final whole = abs ~/ 100;
  final frac = abs % 100;
  final sign = negative ? '-' : '';
  if (frac == 0) return '$sign$whole';
  final f = frac.toString().padLeft(2, '0');
  return '$sign$whole.${f.endsWith('0') ? f[0] : f}';
}

/// Micrometres in a unit, to the nearest hundredth (half-up), as hundredths.
int toCenti(int um, int unitUm) {
  final negative = um < 0;
  final abs = negative ? -um : um;
  final c = (abs * 100 + unitUm ~/ 2) ~/ unitUm;
  return negative ? -c : c;
}

/// `102.5` for 93,726,000 µm in yards. No unit symbol.
String formatLength(int um, int unitUm) => formatCenti(toCenti(um, unitUm));
