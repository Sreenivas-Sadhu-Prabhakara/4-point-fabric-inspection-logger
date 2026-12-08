# 4-Point Fabric Inspection Logger

An offline Android app for fabric QC at garment exporters, mills and buying-house vendors. Log
each defect on each roll as it goes over the inspection frame — what it is, how big, where along
the roll and across the width — and the app scores it on the **4-point system**, caps each linear
yard at 4 points, works out **points per 100 square yards**, grades every roll against the
buyer's limit, decides the lot, and hands you a report and CSVs to send. It replaces the paper
inspection sheet and the calculator.

Part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/) · explainer site:
<https://sreenivas-sadhu-prabhakara.github.io/4-point-fabric-inspection-logger/>

## What it does

- **Inspections (lots)** — one per buyer order or delivery: buyer, PO/style, supplier, fabric,
  colour, OEKO-TEX certificate number (recorded as declared), inspector, rolls in the lot, and
  the ordered cuttable width.
- **Rolls** — roll number, dye lot, ticket length, inspected length and cuttable width. Shows the
  length shortage against the ticket and flags rolls narrower than ordered.
- **Defects** — 18 common woven/knit defect names (or the buyer's own), kind (spot/line, hole,
  running), size or from–to, position along the roll, and zone across the width (left edge /
  body / right edge). The points are shown before you save.
- **4-point scoring** — 1/2/3/4 points by length (3/6/9 in boundaries, inclusive), 2 or 4 for
  holes (1 in boundary), 4 per linear yard for running defects, and at most 4 points in any one
  linear yard. Sizes typed in centimetres are compared exactly against the inch boundaries.
- **Score and verdict per roll** — `points × 3600 / (yards × cuttable width in inches)`, held as
  an exact fraction (integer micrometres, `BigInt`), rounded half-up to two decimals only for
  display. A roll passes when the exact score is at or below the limit.
- **Lot verdict** — sample size from the percentage you set (rounded up), rejected rolls against
  the acceptance number, and optionally the lot's area-weighted average against a lot limit. The
  lot is *In progress* until the sample is done, *Rejected* as soon as rejections exceed the
  allowance, otherwise *Accepted* — with the reason written out.
- **Pareto** — points and counts by defect type across the lot.
- **Export** — a plain-text inspection report (header, rules, roll table, verdict, defect log
  with positions, signature lines) and two CSVs (one row per roll; one row per defect), sent
  through the phone's share sheet.
- **Metric if you want it** — enter in metres/centimetres, cap per linear metre, or score per
  100 m², each a per-lot setting.

Worked example (also on the explainer page and in `test/fixtures.dart`): roll R-01, 100 yd ×
58 in, six defects worth 20 points of which two fall in the same yard (5 → 4), so 19 points →
**11.79** per 100 sq yd, PASS. Roll R-02, 50 yd × 57 in, a crease running 10–17 yd (7 × 4 = 28)
and a 1.5 in hole (4) → 32 points → **40.42**, FAIL against 40. With 20 rolls in the lot, a 10%
sample is 2 rolls; one rejected roll with an allowance of 0 **rejects the lot** (lot average
51 × 3600 / 8650 = 21.23).

## Who it's for

Fabric QC staff at garment exporters and their fabric suppliers, and buying-house vendors in
India and the Philippines who must show a buyer a 4-point inspection for every shipment. Built
for a phone at the inspection frame: large type, big buttons, no account.

## The named rules it implements

| Rule / standard | What the app does with it | What is left to you |
| --- | --- | --- |
| **4-point system** for visually inspecting and grading fabric (ASTM D5430) | Point table by defect length and hole size, 4 points per yard for running defects, 4-points-per-linear-yard cap, points per 100 sq yd | Measuring defects correctly on the frame; checking your buyer's manual matches the table |
| **Buyer's acceptance limit** (points per 100 sq yd per roll, optional lot average) | Grades each roll and the lot exactly against the figures you enter (default 40 per roll, no lot limit) | The buyer's actual figures — **check the buyer's manual** |
| **Sampling and acceptance number** (buyer's plan, often based on ISO 2859-1) | Sample size = your % of rolls, rounded up; lot rejected when failed rolls exceed your acceptance number | The %, and the acceptance number from the buyer's plan — the ISO 2859-1 tables are **not** built in |
| **OEKO-TEX® STANDARD 100**, where the buyer specifies it | Records the certificate number on the report as declared | Verifying the certificate with OEKO-TEX |

No limit, sample size or acceptance number is presented as law: every one is a parameter.

## Install and run

Flutter 3.44 or newer with Dart 3.12.

```sh
flutter pub get
flutter run                 # on a connected Android phone or emulator

flutter test                # point table, cap, score, lot verdict, report, widget flow
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release
```

Layout:

```
lib/domain/   pure Dart, no Flutter imports (a test enforces it)
  units.dart       lengths in integer micrometres; parsing and formatting
  four_point.dart  point table, per-yard cap, exact score and threshold compare
  lot_result.dart  sample size, lot verdict, defect Pareto, ticket/width checks
  model.dart       lots, rolls, defects, rules; validation; JSON
  report.dart      text report, rolls CSV, defects CSV
lib/data/     one JSON document in shared_preferences
lib/ui/       screens
test/         unit tests per rule + widget test of the whole flow
docs/         explainer site (GitHub Pages)
```

Dependencies: `shared_preferences` (keep the book on the phone) and `share_plus` (hand the
report or CSV to your own email, chat or printer app). Nothing else at runtime.

## Scope and accuracy — what it does NOT do

- **No cloud, no sync, no backup.** Inspections live on one phone. Share each report; if the
  phone is lost, so is the book. A corrupt stored document is set aside under a separate key
  rather than overwritten.
- **No built-in buyer rules.** The 40-point roll limit and 10% sample are starting values, not
  any buyer's standard. Buyer-specific extras — ignoring defects within an inch of the
  selvedge, different limits by fabric type, rejecting a roll for any single hole, shade
  grading against a standard, bow and skew, GSM — are not modelled; note them on the roll.
- **No ISO 2859-1 tables.** The app does not pick a code letter or an Ac/Re from an AQL; enter
  the sample % and acceptance number your buyer's plan gives you.
- **Width and length are flagged, not graded.** A roll narrower than ordered or shorter than its
  ticket is reported but does not by itself fail the roll.
- **Running defects** score 4 points for every linear yard (or metre) they touch; a run ending
  exactly on a yard mark does not reach into the next yard.
- **Positions** are distances from the start of the roll as read off the frame's counter, to
  0.01 of the unit. Sizes take two decimals.
- **No direct printing or PDF.** The report is plain text for the share sheet.
- **Changing a lot's rules regrades it.** Each lot keeps its own copy of the rules, so changing
  the defaults in Settings never touches old lots; editing a lot's own rules does.
- **English interface, Android only** (iOS was not built or tested). Names in the worked example
  are made up.
- Calls made while building: the point table follows ASTM D5430's 4-point system as commonly
  reproduced in buyer manuals; the edition was not checked, so compare it with your buyer's
  manual. The lot average is total points over total area, not a mean of roll scores.

MIT licensed.
