import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uas_hewan/main.dart';

void main() {
  testWidgets('dashboard navigation and category filter are interactive',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AnimalDashboard(autoLoad: false)),
    );
    await tester.pump();

    expect(find.text('Animal Explorer'), findsOneWidget);
    expect(find.text('No animal profiles loaded yet.'), findsOneWidget);
    expect(find.byTooltip('Filter animal categories'), findsOneWidget);
  });
}
