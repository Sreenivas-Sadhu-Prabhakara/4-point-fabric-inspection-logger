import 'package:fabric_inspection/data/book_repository.dart';
import 'package:fabric_inspection/data/book_store.dart';
import 'package:fabric_inspection/domain/four_point.dart';
import 'package:fabric_inspection/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs the real widget tree over a book held in memory: open an inspection,
/// add a roll, log defects, and read the verdict.
Future<BookStore> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = BookStore(BookRepository.unavailable());
  await tester.pumpWidget(FabricInspectionApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

Future<void> tapText(WidgetTester tester, String text) async {
  final f = find.text(text);
  if (f.evaluate().isEmpty) {
    // Lazily built list: scroll until the item exists.
    await tester.scrollUntilVisible(
      f,
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

Future<void> enter(WidgetTester tester, String label, String value) async {
  final f = find.widgetWithText(TextField, label);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.enterText(f, value);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an empty book explains the first step', (tester) async {
    await pumpApp(tester);
    expect(find.text('Fabric inspection'), findsOneWidget);
    expect(find.text('No inspections yet.'), findsOneWidget);
    expect(find.textContaining('gave the app no storage'), findsOneWidget);
  });

  testWidgets('inspection → roll → defects → verdict', (tester) async {
    final store = await pumpApp(tester);

    await tapText(tester, 'New inspection');
    await enter(tester, 'Buyer *', 'Northwind Apparel');
    await enter(tester, 'Order / PO / style', 'PO-2207');
    await enter(tester, 'Rolls in the lot', '10');
    await tapText(tester, 'Start inspecting');
    expect(find.text('Northwind Apparel · PO-2207'), findsOneWidget);
    expect(find.text('IN PROGRESS'), findsOneWidget);

    await tapText(tester, 'Add roll');
    await enter(tester, 'Roll number *', 'R-01');
    await enter(tester, 'Inspected length, yards *', '50');
    await enter(tester, 'Cuttable width, inches *', '57');
    await tapText(tester, 'Start logging defects');
    expect(find.text('Roll R-01'), findsOneWidget);
    expect(find.text('PASS'), findsOneWidget);

    // A 1.5 in hole at 25 yd: 4 points.
    await tapText(tester, 'Log defect');
    await tapText(tester, 'Hole');
    await enter(tester, 'At, yd from start', '25');
    await enter(tester, 'Diameter, in', '1.5');
    expect(find.text('= 4 points'), findsOneWidget);
    await tapText(tester, 'Log it');

    // A crease running 10–17 yd: 7 yards × 4 = 28 points.
    await tapText(tester, 'Log defect');
    await tapText(tester, 'Crease mark');
    await enter(tester, 'From, yd', '10');
    await enter(tester, 'To, yd', '17');
    expect(find.text('= 28 points'), findsOneWidget);
    await tapText(tester, 'Log it');

    // 32 × 3600 / (50 × 57) = 40.42 → over a limit of 40.
    expect(find.text('40.42'), findsOneWidget);
    expect(find.text('FAIL'), findsOneWidget);
    final roll = store.book.lots.single.rolls.single;
    expect(roll.defects.map((d) => d.kind), [
      DefectKind.running,
      DefectKind.hole,
    ]);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('REJECTED'), findsOneWidget);
    expect(
      find.text('1 roll over 40 per 100 sq yd; at most 0 allowed'),
      findsOneWidget,
    );
    expect(find.text('Share inspection report'), findsOneWidget);
  });

  testWidgets('a defect past the roll end cannot be logged', (tester) async {
    await pumpApp(tester);
    await tapText(tester, 'New inspection');
    await enter(tester, 'Buyer *', 'B');
    await tapText(tester, 'Start inspecting');
    await tapText(tester, 'Add roll');
    await enter(tester, 'Roll number *', '1');
    await enter(tester, 'Inspected length, yards *', '20');
    await enter(tester, 'Cuttable width, inches *', '44');
    await tapText(tester, 'Start logging defects');
    await tapText(tester, 'Log defect');
    await tapText(tester, 'Slub');
    await enter(tester, 'At, yd from start', '25');
    await enter(tester, 'Length, in', '2');
    expect(find.text('That position is beyond the roll end'), findsOneWidget);
    final logIt = find.widgetWithText(FilledButton, 'Log it');
    expect(tester.widget<FilledButton>(logIt).onPressed, isNull);
  });
}
