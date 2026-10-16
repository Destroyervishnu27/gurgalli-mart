import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

void main() {
  const green = Color(0xFF0F7A4A);

  Future<void> pump(WidgetTester tester, Widget splash) =>
      tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: splash));

  testWidgets('fills the screen with the app\'s colour while loading', (
    tester,
  ) async {
    await pump(
      tester,
      const BrandSplash(color: green, tagline: 'Deliver with Gurgalli Mart'),
    );

    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      green,
    );
    expect(find.text('Deliver with Gurgalli Mart'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('offers a retry when loading failed', (tester) async {
    var retries = 0;
    await pump(
      tester,
      BrandSplash(color: green, failed: true, onRetry: () => retries++),
    );

    expect(find.textContaining('We could not connect'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.tap(find.text('Try again'));
    expect(retries, 1);
  });

  testWidgets('the logo falls back to a stand-in without the app\'s artwork', (
    tester,
  ) async {
    await pump(tester, const Center(child: BrandLogo(size: 64)));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(BrandLogo), findsOneWidget);
  });
}
