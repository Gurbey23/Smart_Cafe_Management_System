import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/core/theme.dart';
import 'package:smart_cafe_mobile/models/menu.dart';
import 'package:smart_cafe_mobile/state/customer_tabs.dart';
import 'package:smart_cafe_mobile/state/orders_state.dart';
import 'package:smart_cafe_mobile/state/table_session.dart';

import 'support/fake_backend.dart';
import 'support/fixtures.dart';
import 'support/test_app.dart';

MenuItem item(int id) =>
    MenuItem.fromJson(menuJson.firstWhere((m) => m['itemId'] == id));

void main() {
  setUp(() {
    AppTheme.useGoogleFonts = false;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  void tallView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> close(WidgetTester tester, TestDeps d) async {
    d.scope.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  /// İlk 5 dk'sı dolmuş, henüz uzatılmamış masa; uzatınca 3 dk.
  FakeHandler expiringTable() {
    var extended = false;
    return (req) {
      if (req.path.endsWith('/extend')) {
        extended = true;
        return (200, tableJson(remaining: 180, extended: true));
      }
      return (
        200,
        tableJson(remaining: extended ? 180 : 0, extended: extended),
      );
    };
  }

  testWidgets(
    'otomatik +3 dk: hangi sekmede olursa olsun üstten bildirim, 5 sn sonra solar',
    (tester) async {
      final d = await pumpApp(tester, expiringTable());
      d.scope.tabs.go(CustomerTab.cart);
      await tester.runAsync(() => d.table.enterWithCode('2615'));

      final notice = find.byKey(const Key('table-notice'));
      await waitFor(tester, notice);
      expect(find.text(TableSession.autoExtendNotice), findsOneWidget);
      expect(find.text('Cart (0)'), findsOneWidget); // sepet sekmesinde
      expect(
        find.textContaining('T03 · 0'),
        findsOneWidget,
      ); // 03:00 ya da 02:59

      // Kayarak gelir, 5 sn durur...
      await tester.pump(const Duration(seconds: 4));
      expect(notice, findsOneWidget);
      // ...sonra solarak kaybolur.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(notice, findsNothing);

      await close(tester, d);
    },
  );

  testWidgets('otomatik +3 dk bildirimi: sağ üstteki çarpı hemen kapatır', (
    tester,
  ) async {
    final d = await pumpApp(tester, expiringTable());
    await tester.runAsync(() => d.table.enterWithCode('2615'));

    final notice = find.byKey(const Key('table-notice'));
    await waitFor(tester, notice);
    await tester.pump(const Duration(milliseconds: 400)); // kayma bitti
    await tester.tap(find.byKey(const Key('table-notice-close')));
    // Tek pump tek kare çizer; solma animasyonu ilk karede başlar.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(notice, findsNothing);

    await close(tester, d);
  });

  testWidgets('masa süresi bitince sepet siparişe kapanır, şerit görünür', (
    tester,
  ) async {
    tallView(tester);
    final d = await pumpApp(
      tester,
      (req) => (200, tableJson(remaining: 0, extended: true)),
    );
    await tester.runAsync(() => d.table.enterWithCode('2615'));
    d.scope.cart.addDefault(item(3));
    d.scope.tabs.go(CustomerTab.cart);
    await settle(tester);

    expect(find.byKey(const Key('expired-banner')), findsOneWidget);
    expect(find.text(OrdersState.tableTimeUpMessage), findsOneWidget);
    final checkout = tester.widget<FilledButton>(
      find.byKey(const Key('checkout')),
    );
    expect(checkout.onPressed, isNull);

    await close(tester, d);
  });

  testWidgets('masa süresi bitince AI asistana yeni soru sorulamaz', (
    tester,
  ) async {
    tallView(tester);
    var asked = 0;
    var left = 300;
    final d = await pumpApp(tester, (req) {
      if (req.path == '/api/ai/recommend') asked++;
      if (req.path.startsWith('/api/tables/')) {
        return (200, tableJson(remaining: left, extended: true));
      }
      return cafeBackend()(req);
    });
    await tester.runAsync(() => d.table.enterWithCode('2615'));
    d.scope.tabs.go(CustomerTab.assistant);
    await settle(tester);

    // Süre varken soru gider, cevap gelir.
    final input = find.byKey(const Key('ai-input'));
    await tester.enterText(input, 'Something cold');
    await tester.tap(find.byKey(const Key('ai-send')));
    await waitFor(tester, find.byKey(const Key('ai-add-9')));
    expect(asked, 1);

    // Yazarken süre biter: alan ve gönder düğmesi kapanır, sohbet kalır.
    await tester.enterText(input, 'Another one');
    left = 0;
    await tester.runAsync(d.table.refresh);
    await settle(tester);
    expect(tester.widget<TextField>(input).enabled, isFalse);
    expect(
      tester.widget<IconButton>(find.byKey(const Key('ai-send'))).onPressed,
      isNull,
    );
    expect(find.text('Something cold'), findsOneWidget);
    // Klavyedeki gönder tuşu da istek atmaz.
    tester.widget<TextField>(input).onSubmitted!('Another one');
    await settle(tester);
    expect(asked, 1);

    await close(tester, d);
  });

  testWidgets('stok bitti: ham hata yerine "Out of stock" uyarısı', (
    tester,
  ) async {
    tallView(tester);
    final backend = CafeBackend()..soldOut.add(3);
    final d = await pumpApp(tester, backend.handle);
    await tester.runAsync(() => d.table.enterWithCode('2615'));
    d.scope.cart.addDefault(item(3));
    d.scope.tabs.go(CustomerTab.cart);
    await settle(tester);

    await tester.tap(find.byKey(const Key('checkout')));
    await waitFor(tester, find.byKey(const Key('out-of-stock-dialog')));
    final name = menuJson.firstWhere((m) => m['itemId'] == 3)['name'] as String;
    expect(find.text('Out of stock'), findsOneWidget);
    expect(find.textContaining(name), findsWidgets);
    expect(find.byKey(const Key('payment-timer')), findsNothing);
    await tester.tap(find.text('OK'));
    await settle(tester);

    await close(tester, d);
  });

  testWidgets(
    'başka yerde iptal edilen sipariş: Pay ödeme almaz, Cancel geri döner',
    (tester) async {
      tallView(tester);
      final backend = CafeBackend();
      final d = await pumpApp(tester, backend.handle);
      await tester.runAsync(() => d.table.enterWithCode('2615'));
      d.scope.cart.addDefault(item(3));
      d.scope.tabs.go(CustomerTab.cart);
      await settle(tester);

      await tester.tap(find.byKey(const Key('checkout')));
      await waitFor(tester, find.byKey(const Key('payment-timer')));
      await settle(tester);
      expect(find.text('Expiration date'), findsOneWidget);
      expect(find.text('05:00'), findsOneWidget);

      // Sunucuda iptal edildi; yoklama hâlâ eski (UNDER_REVIEW) görüntüyü veriyor.
      backend.frozenList = [
        for (final o in backend.orders) {...o},
      ];
      backend.orders.single['status'] = 'CANCELLED';

      await tester.tap(find.byKey(const Key('cancel-order')));
      await settle(tester);
      await tester.tap(find.text('Cancel order').last);
      await waitFor(tester, find.text('Proceed to checkout'));
      await settle(tester);
      expect(find.byKey(const Key('payment-timer')), findsNothing);
      expect(find.textContaining('Current status'), findsNothing);

      await close(tester, d);
    },
  );

  testWidgets(
    'ödenirken sipariş iptal çıkarsa "Order unavailable" ve geri dönüş',
    (tester) async {
      tallView(tester);
      final backend = CafeBackend();
      final d = await pumpApp(tester, backend.handle);
      await tester.runAsync(() => d.table.enterWithCode('2615'));
      d.scope.cart.addDefault(item(3));
      d.scope.tabs.go(CustomerTab.cart);
      await settle(tester);
      await tester.tap(find.byKey(const Key('checkout')));
      await waitFor(tester, find.byKey(const Key('payment-timer')));
      await settle(tester);

      backend.frozenList = [
        for (final o in backend.orders) {...o},
      ];
      backend.orders.single['status'] = 'CANCELLED';

      await tester.enterText(
        find.byKey(const Key('card-number')),
        '4242424242424242',
      );
      await tester.enterText(find.byKey(const Key('card-expiry')), '1229');
      await tester.enterText(find.byKey(const Key('card-cvv')), '123');
      await tester.tap(find.byKey(const Key('pay-button')));
      await waitFor(tester, find.text('Order unavailable'));
      expect(find.textContaining('Current status'), findsNothing);
      expect(find.byKey(const Key('pay-button')), findsNothing);

      await tester.tap(find.text('Return to cart'));
      await waitFor(tester, find.text('Proceed to checkout'));

      await close(tester, d);
    },
  );
}
