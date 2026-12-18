/// Tests for the duplicate dialog, both from the Duplicate button and as the
/// follow-on offer made when a bill moves to Past.
///
// Runs without a live Pod: only the dialog widget is exercised.
//
// Run: flutter test test/duplicate_count_dialog_test.dart

library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:billipod/models/bill.dart';
import 'package:billipod/widgets/duplicate_count_dialog.dart';

final _bill = Bill(title: 'Power', frequency: BillFrequency.monthly);

Future<void> _pump(WidgetTester tester, {bool offer = false}) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DuplicateCountDialog(bill: _bill, offer: offer),
        ),
      ),
    );

void main() {
  testWidgets('the Duplicate button asks for copies', (tester) async {
    await _pump(tester);

    expect(find.text('Duplicate bill'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.textContaining('There is no bill'), findsNothing);
  });

  testWidgets('the follow-on offer explains why it appeared', (tester) async {
    await _pump(tester, offer: true);

    expect(find.text('Create the next bill?'), findsOneWidget);
    expect(
      find.text(
        'There is no bill for the next monthly cycle of "Power". '
        'Create it now?',
      ),
      findsOneWidget,
    );
    expect(find.text('Not now'), findsOneWidget);
    expect(find.text('Create 1 copy'), findsOneWidget);
  });
}
