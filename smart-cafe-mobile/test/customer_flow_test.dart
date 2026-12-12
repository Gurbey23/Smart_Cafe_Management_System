import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/core/theme.dart';

import 'support/fixtures.dart';
import 'support/test_app.dart';

void main() {
  setUp(() {
    AppTheme.useGoogleFonts = false;
    SharedPreferences.setMockInitialValues({'app_mode': 'customer', 'table_id': 3});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<TestDeps> openShell(WidgetTester tester) async {
    // Test yazı tipi gerçekte olduğundan geniş; 390 pt genişlik, uzun ekran.
    tester.view.physicalSize = const Size(1170, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final d = await pumpApp(tester, cafeBackend());
    await waitFor(tester, find.text('Espresso'));
    return d;
  }

  Future<void> finish(WidgetTester tester, TestDeps d) async {
    d.table.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('menü: tükenen ürün pasif, ürün detayından seçeneklerle sepete', (tester) async {
    final d = await openShell(tester);

    expect(find.text('Sold out'), findsOneWidget);
    expect(find.text('Unavailable'), findsOneWidget);

    // Test yazı tipi geniş olduğu için kart ekranın altında kalabilir.
    await tester.ensureVisible(find.text('Cappuccino', skipOffstage: false));
    await tester.pump();
    await tester.tap(find.text('Cappuccino'));
    await settle(tester);
    expect(find.text('Medium +₺20'), findsOneWidget);
    expect(find.text('Oat milk +₺45'), findsOneWidget);
    expect(find.text('No Cinnamon'), findsOneWidget);

    await tester.ensureVisible(find.text('Medium +₺20'));
    await tester.tap(find.text('Medium +₺20'));
    await tester.ensureVisible(find.text('Oat milk +₺45'));
    await tester.tap(find.text('Oat milk +₺45'));
    await tester.ensureVisible(find.text('No Cinnamon'));
    await tester.tap(find.text('No Cinnamon'));
    await tester.pump();
    expect(find.text('₺245', skipOffstage: false), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('add-to-cart')));
    await tester.ensureVisible(find.byTooltip('Increase'));
    await tester.tap(find.byTooltip('Increase'));
    await tester.pump();
    expect(find.text('Add to cart · ₺490'), findsOneWidget);
    await tester.tap(find.byKey(const Key('add-to-cart')));
    await settle(tester);

    expect(d.scope.cart.count, 2);
    await tester.tap(find.text('Cart'));
    await settle(tester);
    expect(find.text('Your cart'), findsOneWidget);
    expect(find.text('Medium · Oat Milk · No Cinnamon', skipOffstage: false), findsOneWidget);
    expect(find.text('₺490'), findsWidgets);

    await finish(tester, d);
  });

  testWidgets('alerjen filtresi menüyü sunucudan yeniden çeker', (tester) async {
    final d = await openShell(tester);

    await tester.tap(find.byKey(const Key('allergen-filters-chip')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('allergen-DAIRY')));
    await tester.tap(find.text('Apply filters'));
    await waitFor(tester, find.text('No milk'));
    await settle(tester);

    expect(find.text('Cappuccino', skipOffstage: false), findsNothing);
    expect(find.text('Espresso', skipOffstage: false), findsOneWidget);
    expect(find.text('Filters active · Check with staff'), findsOneWidget);

    await finish(tester, d);
  });

  testWidgets('AI: öneri kartından tek dokunuşla sepete', (tester) async {
    final d = await openShell(tester);

    await tester.tap(find.text('AI Assistant'));
    await settle(tester);
    expect(find.text('Hello! What are you in the mood for?'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('ai-input')), 'Something cold');
    await tester.tap(find.byKey(const Key('ai-send')));
    await waitFor(tester, find.byKey(const Key('ai-add-9')));
    expect(find.textContaining('güvenli öneriler'), findsOneWidget);
    expect(find.text('Lemonade & Mint'), findsWidgets);

    await tester.ensureVisible(find.byKey(const Key('ai-add-9')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ai-add-9')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(d.scope.cart.count, 1);
    expect(d.scope.cart.lines.single.item.name, 'Lemonade & Mint');

    await finish(tester, d);
  });
}
