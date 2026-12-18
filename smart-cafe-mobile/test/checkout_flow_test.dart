import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/core/theme.dart';
import 'package:smart_cafe_mobile/models/menu.dart';
import 'package:smart_cafe_mobile/state/customer_tabs.dart';

import 'support/fixtures.dart';
import 'support/test_app.dart';

void main() {
  setUp(() {
    AppTheme.useGoogleFonts = false;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('sepet notu 200 karakterde durur, ödeme reddi ve tekrar, canlı takip', (tester) async {
    tester.view.physicalSize = const Size(1170, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final backend = CafeBackend();
    final d = await pumpApp(tester, backend.handle);
    await tester.runAsync(() => d.table.enterWithCode('2615'));
    d.scope.cart.addDefault(MenuItem.fromJson(menuJson[2])); // Cappuccino ₺180
    d.scope.tabs.go(CustomerTab.cart);
    await settle(tester);

    // Not: canlı sayaç ve 200 sınırı
    expect(find.text('0/200'), findsOneWidget);
    final noteHeight = tester.getSize(find.byKey(const Key('note-input'))).height;
    await tester.enterText(find.byKey(const Key('note-input')), 'a' * 205);
    await tester.pump();
    // Not uzasa da alanın yüksekliği değişmez.
    expect(tester.getSize(find.byKey(const Key('note-input'))).height, noteHeight);
    expect(find.text('200/200'), findsOneWidget);
    expect(d.scope.cart.note.length, 200);
    await tester.enterText(find.byKey(const Key('note-input')), 'Less ice');
    await tester.pump();
    expect(find.text('8/200'), findsOneWidget);
    final counter = tester.widget<Text>(find.byKey(const Key('note-counter')));
    expect(counter.style?.color, AppColors.stone);

    // Sipariş -> ödeme ekranı, amber 5 dk sayaç
    await tester.tap(find.byKey(const Key('checkout')));
    await waitFor(tester, find.byKey(const Key('payment-timer')));
    await settle(tester);
    expect(backend.lastCreate!['customerNote'], 'Less ice');
    final timer = tester.widget<Container>(find.byKey(const Key('payment-timer')));
    expect((timer.decoration as BoxDecoration).color, AppColors.amberBg);
    // 5 dk'dan geri sayıyor (gerçek saatle birkaç sn geçmiş olabilir).
    expect(
      find.byWidgetPredicate((w) => w is Text && RegExp(r'^(05:00|04:[0-5]\d)$').hasMatch(w.data ?? '')),
      findsOneWidget,
    );
    expect(find.text('Pay ₺180'), findsOneWidget);

    // Geçersiz (Luhn) kart istemcide yakalanır, istek gitmez
    await tester.enterText(find.byKey(const Key('card-number')), '4242424242424241');
    await tester.enterText(find.byKey(const Key('card-expiry')), '1229');
    await tester.enterText(find.byKey(const Key('card-cvv')), '123');
    await tester.tap(find.byKey(const Key('pay-button')));
    await tester.pump();
    expect(find.text('This card number is not valid.'), findsOneWidget);

    // Sonu 0000 => 402 => kırmızı kart ve "Retry payment"
    await tester.enterText(find.byKey(const Key('card-number')), '4242424242420000');
    await tester.tap(find.byKey(const Key('pay-button')));
    await waitFor(tester, find.byKey(const Key('payment-declined')));
    expect(find.text('Payment unsuccessful'), findsOneWidget);
    expect(find.text('Retry payment'), findsOneWidget);

    // Doğru kart => onay
    await tester.enterText(find.byKey(const Key('card-number')), '4242424242424242');
    await tester.tap(find.byKey(const Key('pay-button')));
    await waitFor(tester, find.text('Payment successful'));
    await settle(tester);
    expect(find.text('Paid · **** **** **** 4242'), findsOneWidget);
    expect(d.scope.cart.isEmpty, isTrue);

    // Canlı takip: barista hazırlamaya başlayınca ekran güncellenir
    await tester.tap(find.byKey(const Key('track-order')));
    await settle(tester);
    expect(find.text('Track your order'), findsOneWidget);
    backend.orders.single['status'] = 'PREPARING';
    await tester.runAsync(d.scope.orders.refresh);
    await tester.pump();
    expect(find.text('Now'), findsOneWidget);
    expect(find.text('The barista is preparing your order'), findsOneWidget);

    backend.orders.single['status'] = 'READY';
    await tester.runAsync(d.scope.orders.refresh);
    await tester.pump();
    expect(find.textContaining('A waiter is bringing it'), findsOneWidget);

    d.scope.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('Orders sekmesi: ödeme bekleyen sipariş geri sayımla, devam et', (tester) async {
    tester.view.physicalSize = const Size(1170, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final backend = CafeBackend();
    final d = await pumpApp(tester, backend.handle);
    await tester.runAsync(() async {
      await d.table.enterWithCode('2615');
      d.scope.cart.addDefault(MenuItem.fromJson(menuJson[2]));
      await d.scope.orders.placeOrder();
    });
    d.scope.tabs.go(CustomerTab.orders);
    await settle(tester);

    expect(find.text('My Orders'), findsOneWidget);
    expect(find.text('Awaiting payment'), findsOneWidget);
    expect(find.text('Pay within'), findsOneWidget);
    await tester.tap(find.text('Continue to payment'));
    await settle(tester);
    expect(find.byKey(const Key('payment-timer')), findsOneWidget);

    d.scope.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
