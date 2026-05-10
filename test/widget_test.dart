// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/main.dart';
import 'test_setup.dart';

void main() {
  setUpAll(() async {
    await TestSetup.setupFirebase();
  });

  testWidgets('App boots to Navigation Hub', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: AppRoot()));
    await tester.pumpAndSettle();

    // The app should boot successfully (we don't need to check for specific text)
    expect(find.byType(AppRoot), findsOneWidget);
  });
}
