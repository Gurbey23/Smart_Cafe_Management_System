import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/core/api/api_exception.dart';
import 'package:smart_cafe_mobile/core/card_validation.dart';
import 'package:smart_cafe_mobile/core/server_clock.dart';
import 'package:smart_cafe_mobile/models/menu.dart';
import 'package:smart_cafe_mobile/models/order.dart';

import 'support/fixtures.dart';
import 'support/test_app.dart';

MenuItem item(int id) => MenuItem.fromJson(menuJson.firstWhere((m) => m['itemId'] == id));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('kart doğrulama', () {
    test('Luhn ve 16 hane', () {
      expect(luhnValid('4242 4242 4242 4242'), isTrue);
      expect(luhnValid('4242424242420000'), isTrue); // sunucu 402 ile reddeder
      expect(luhnValid('4242424242424241'), isFalse);
      expect(validateCardNumber('4242 4242 4242 4242'), isNull);
      expect(validateCardNumber('4242 4242'), isNotNull);
      expect(validateCardNumber('4242424242424241'), contains('not valid'));
    });

    test('son kullanma ve CVV', () {
      final now = DateTime.utc(2026, 12, 12);
      expect(validateExpiry('12/26', now), isNull);
      expect(validateExpiry('11/26', now), contains('expired'));
      expect(validateExpiry('13/29', now), contains('MM/YY'));
      expect(validateExpiry('1229', now), contains('MM/YY'));
      expect(validateCvv('123'), isNull);
      expect(validateCvv('12'), isNotNull);
    });

    test('yazarken biçimlendirme', () {
      TextEditingValue fmt(TextInputFormatter f, String oldText, String text) =>
          f.formatEditUpdate(TextEditingValue(text: oldText), TextEditingValue(text: text));
      expect(fmt(CardNumberFormatter(), '', '42424242424242429999').text, '4242 4242 4242 4242');
      expect(fmt(ExpiryFormatter(), '1', '12').text, '12/');
      expect(fmt(ExpiryFormatter(), '12/', '12/2').text, '12/2');
      expect(fmt(ExpiryFormatter(), '12/', '12').text, '12'); // silerken
    });
  });

  test('sunucu saati Date başlığından', () {
    final device = DateTime.utc(2026, 12, 12, 12, 0, 0);
    final c = ServerClock(deviceNow: () => device);
    c.observeDateHeader('Sat, 12 Dec 2026 12:03:00 GMT'); // sunucu 3 dk ileride
    expect(c.offset, const Duration(minutes: 3));
    expect(c.until(DateTime.utc(2026, 12, 12, 12, 8)), const Duration(minutes: 5));
    c.observeDateHeader('Sat, 12 Dec 2026 12:00:01 GMT'); // 1 sn fark yok sayılır
    expect(c.offset, Duration.zero);
    c.observeDateHeader('bozuk');
    expect(c.offset, Duration.zero);
  });

  group('sipariş durumu', () {
    test('sipariş: sepet satırları ve not gider; ödeme sonrası yalnız onlar düşer', () async {
      final backend = CafeBackend();
      final d = await buildDeps(backend.handle);
      await d.table.enterWithCode('2615');
      final cart = d.scope.cart
        ..addDefault(item(3))
        ..setNote('Less ice, please');

      final order = await d.scope.orders.placeOrder(note: cart.note);
      final body = backend.lastCreate!;
      expect(body['tableId'], 3);
      expect(body['customerNote'], 'Less ice, please');
      expect((body['items'] as List).single, {
        'itemId': 3, 'quantity': 1, 'sizeCode': 'S', 'addOnIds': [], 'removedIngredients': [],
      });
      expect(order.status, OrderStatus.underReview);
      expect(d.scope.orders.awaitingPayment?.orderId, order.orderId);

      // Ödeme beklerken sepete yeni ürün eklenir.
      cart.addDefault(item(9));

      await expectLater(
        d.scope.orders.pay(order: order, cardNumber: '4242424242420000', expiry: '12/29', cvv: '123'),
        throwsA(isA<ApiException>().having((e) => e.isPaymentDeclined, '402', isTrue)),
      );
      expect(cart.count, 2);

      await d.scope.orders.pay(order: order, cardNumber: '4242424242424242', expiry: '12/29', cvv: '123');
      expect(cart.lines.single.item.name, 'Lemonade & Mint');
      expect(cart.note, 'Less ice, please'); // sepet boşalmadı, not durur
      expect(d.scope.orders.awaitingPayment, isNull);
      expect(d.scope.orders.inProgress.single.status, OrderStatus.paid);
      d.scope.dispose();
    });

    test('sipariş verilirken yolda olan eski yoklama cevabı yeni siparişi silmez', () async {
      // Yoklama (GET /api/orders) sipariş oluşmadan ÖNCE hesaplanır ama
      // sipariş oluştuktan SONRA gelir: yeni sipariş kaybolmamalı.
      final backend = CafeBackend();
      final d = await buildDeps(
        backend.handle,
        delay: (req) => req.path == '/api/orders' && req.method == 'GET'
            ? const Duration(milliseconds: 200)
            : null,
      );
      await d.table.enterWithCode('2615');
      d.scope.cart.addDefault(item(3));

      final stalePoll = d.scope.orders.refresh(); // boş liste yolda
      final order = await d.scope.orders.placeOrder();
      await stalePoll;

      expect(d.scope.orders.byId(order.orderId), isNotNull);
      expect(d.scope.orders.awaitingPayment?.orderId, order.orderId);

      // Sonraki yoklama sunucunun güncel listesini olduğu gibi alır.
      backend.orders.single['status'] = 'CANCELLED';
      await d.scope.orders.refresh();
      expect(d.scope.orders.byId(order.orderId)!.status, OrderStatus.cancelled);
      d.scope.dispose();
    });

    test('iptal: sipariş CANCELLED, sepet olduğu gibi kalır', () async {
      final backend = CafeBackend();
      final d = await buildDeps(backend.handle);
      await d.table.enterWithCode('2615');
      d.scope.cart.addDefault(item(3));
      final o = await d.scope.orders.placeOrder();
      await d.scope.orders.cancel(o.orderId);
      expect(backend.lastCancelGuest, d.app.guestSessionId);
      expect(d.scope.orders.byId(o.orderId)!.status, OrderStatus.cancelled);
      expect(d.scope.cart.count, 1);
      d.scope.dispose();
    });

    test('yalnızca bu masadaki bu oturuşun siparişleri gösterilir', () async {
      final backend = CafeBackend()
        ..orders.addAll([
          orderJson(1, tableId: 3, createdAt: '2020-01-01T10:00:00Z'), // eski ziyaret
          orderJson(2, tableId: 5, createdAt: '2099-01-01T10:00:00Z'), // başka masa
          orderJson(3, tableId: 3, createdAt: '2099-01-01T10:00:00Z'),
        ]);
      final d = await buildDeps(backend.handle);
      await d.table.enterWithCode('2615');
      await d.scope.orders.refresh();
      expect(d.scope.orders.orders.map((o) => o.orderId), [3]);
      d.scope.dispose();
    });
  });
}
