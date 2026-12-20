import 'package:field/ui/log_visit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the form blocks saving until shop name and outcome are set',
      (tester) async {
    final saved = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: LogVisitScreen(
        onSave: (shopName, outcome, note) async =>
            saved.add('$shopName|${outcome.name}|$note'),
      ),
    ));

    await tester.tap(find.text('Save visit'));
    await tester.pump();

    expect(find.text('Enter the shop name'), findsOneWidget);
    expect(find.text('Choose an outcome'), findsOneWidget);
    expect(saved, isEmpty);

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Shop name'), 'Gupta Kirana');
    await tester.tap(find.text('Shop closed'));
    await tester.tap(find.text('Save visit'));
    await tester.pump();

    expect(saved, ['Gupta Kirana|shopClosed|']);
  });
}
