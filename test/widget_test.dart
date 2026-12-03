import 'package:flutter_test/flutter_test.dart';

import 'package:solaterra/main.dart';

void main() {
  testWidgets('SOLATERRA app loads successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const SolaterraApp());

    expect(find.byType(SolaterraApp), findsOneWidget);
  });
}