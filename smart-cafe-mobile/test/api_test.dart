import 'package:flutter_test/flutter_test.dart';
import 'package:smart_cafe_mobile/core/api/api_client.dart';
import 'package:smart_cafe_mobile/core/api/api_exception.dart';
import 'package:smart_cafe_mobile/core/api/smart_cafe_api.dart';
import 'package:smart_cafe_mobile/models/order.dart';
import 'package:smart_cafe_mobile/models/table.dart';

import 'support/fake_backend.dart';

void main() {
  late FakeBackend backend;
  late SmartCafeApi api;
  String? token;
  var unauthorizedCalls = 0;

  void setUpWith(FakeHandler h) {
    backend = FakeBackend(h);
    api = SmartCafeApi(ApiClient(
      readToken: () => token,
      onUnauthorized: () => unauthorizedCalls++,
      dio: backend.dio(),
    ));
  }

  setUp(() {
    token = 'jwt-123';
    unauthorizedCalls = 0;
  });

  test('JWT yalnızca personel uç noktalarına eklenir', () async {
    setUpWith((req) => (200, <Object>[]));
    await api.getTableMap();
    await api.getReadyOrders();

    expect(backend.requests[0].headers['Authorization'], isNull);
    expect(backend.requests[1].headers['Authorization'], 'Bearer jwt-123');
  });

  test('masaya giriş: gövde ve cevap ayrıştırma', () async {
    setUpWith((req) => (200, {
          'tableId': 3,
          'tableNumber': 'T03',
          'capacity': 4,
          'zone': 'Main seating',
          'status': 'OCCUPIED',
          'active': true,
          'sessionExpiresAt': '2026-12-12T10:05:00Z',
          'remainingSeconds': 300,
          'sessionExtended': false,
          'waiterAlertSent': false,
          'updatedAt': '2026-12-12T10:00:00Z',
          'guestSessionId': 'abc',
        }));

    final t = await api.enterTable(fallbackCode: '2615', guestSessionId: 'abc');

    expect(backend.requests.single.path, '/api/tables/enter');
    expect(backend.requests.single.data,
        {'fallbackCode': '2615', 'guestSessionId': 'abc'});
    expect(t.status, TableStatus.occupied);
    expect(t.sessionExpiresAt, DateTime.utc(2026, 12, 12, 10, 5));
    expect(t.sessionExtended, isFalse);
    expect(t.hasRunningTimer, isTrue);
  });

  test('alerjen filtresi virgülle ayrılmış tek parametre olarak gider', () async {
    setUpWith((req) => (200, <Object>[]));
    await api.getMenu(excludeAllergens: ['DAIRY', 'GLUTEN']);
    expect(backend.requests.single.queryParameters,
        {'excludeAllergens': 'DAIRY,GLUTEN'});
  });

  test('402 ödeme reddi ayrıntılarıyla birlikte ApiException olur', () async {
    setUpWith((req) => (402, apiError(402, 'Kart banka tarafından reddedildi.', {
          'orderId': 7,
          'txStatus': 'DECLINED',
          'retryAllowed': true,
        })));

    final f = api.simulatePayment(
        orderId: 7,
        guestSessionId: 'abc',
        cardNumber: '4242424242420000',
        expiry: '12/29',
        cvv: '123');

    await expectLater(
      f,
      throwsA(isA<ApiException>()
          .having((e) => e.isPaymentDeclined, 'declined', isTrue)
          .having((e) => e.message, 'message', 'Kart banka tarafından reddedildi.')
          .having((e) => e.details['retryAllowed'], 'retry', true)),
    );
  });

  test('409 masa boşaltma çatışması', () async {
    setUpWith((req) => (409, apiError(409, 'Masada aktif sipariş var.')));
    await expectLater(api.markTableVacant(4),
        throwsA(isA<ApiException>().having((e) => e.isConflict, 'conflict', isTrue)));
  });

  test('personel isteğinde 401 oturumu kapatma geri çağrısını tetikler', () async {
    setUpWith((req) => (401, apiError(401, 'Kimlik doğrulama gerekli.')));
    await expectLater(api.getWaiterAlerts(), throwsA(isA<ApiException>()));
    expect(unauthorizedCalls, 1);

    // Misafir uç noktasındaki 401 garson oturumunu etkilemez.
    await expectLater(api.getTableMap(), throwsA(isA<ApiException>()));
    expect(unauthorizedCalls, 1);
  });

  test('bağlantı hatası statusCode 0 ile döner', () async {
    setUpWith((req) => (0, null));
    await expectLater(api.getMenu(),
        throwsA(isA<ApiException>().having((e) => e.isNetwork, 'network', isTrue)));
  });

  test('sipariş cevabı durum ve kalemleriyle ayrıştırılır', () async {
    setUpWith((req) => (200, {
          'orderId': 11,
          'orderCode': 'SC-0011',
          'tableId': 3,
          'tableNumber': 'T03',
          'status': 'UNDER_REVIEW',
          'totalAmount': 245.0,
          'expiresAt': '2026-12-12T10:05:00Z',
          'items': [
            {
              'itemId': 2,
              'itemName': 'Classic Latte',
              'quantity': 1,
              'selectedSize': 'Medium',
              'unitPrice': 245.00,
              'lineTotal': 245.00,
              'selectedAddOns': ['Oat Milk'],
              'removedIngredients': [],
            }
          ],
        }));

    final o = await api.getOrder(11);
    expect(o.status, OrderStatus.underReview);
    expect(o.status.blocksVacant, isTrue);
    expect(o.items.single.selectedAddOns, ['Oat Milk']);
    expect(o.totalAmount, 245.0);
  });
}
