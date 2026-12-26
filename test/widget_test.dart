import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:responsive_app/app.dart';
import 'package:responsive_app/core/providers/app_providers.dart';

void main() {
  testWidgets('StepUp Shoes app boots and renders Home screen',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
        ],
        child: const StepUpShoesApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
        find.textContaining('STEPUP STUDIO', findRichText: true), findsOneWidget);
  });
}
