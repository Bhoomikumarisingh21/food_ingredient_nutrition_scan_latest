import 'package:flutter_test/flutter_test.dart';

import 'package:food_ingredient_nutrition_scan/app.dart';

void main() {
  testWidgets('App smoke test — renders without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const App());
    // App starts on SplashScreen; just verify it renders.
    expect(find.byType(App), findsOneWidget);
  });
}
