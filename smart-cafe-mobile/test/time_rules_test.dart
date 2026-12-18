import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/core/api/api_exception.dart';
import 'package:smart_cafe_mobile/core/format.dart';
import 'package:smart_cafe_mobile/core/table_timer.dart';
import 'package:smart_cafe_mobile/models/menu.dart';
import 'package:smart_cafe_mobile/models/order.dart';
import 'package:smart_cafe_mobile/models/table.dart';
import 'package:smart_cafe_mobile/state/orders_state.dart';
import 'package:smart_cafe_mobile/state/table_session.dart';

import 'support/fake_backend.dart';
import 'support/fixtures.dart';
import 'support/test_app.dart';

/// Sunucudaki masa: 5 dk, tek seferlik +3 dk (sunucu kuralıyla: süre
/// geçtiyse şimdiden, geçmediyse son andan itibaren). Sipariş/ödeme
/// istekleri [CafeBackend]'e gider.
class TableServer {
  TableServer(this.clock) : cafe = CafeBackend(now: () => clock().toUtc()) {
    expiresAt = clock().add(const Duration(minutes: 5));
  }

  final DateTime Function() clock;
  final CafeBackend cafe;
  late DateTime expiresAt;
  bool extended = false;
  int extendCalls = 0;

  void extendElsewhere() {
    final now = clock();
    final base = expiresAt.isBefore(now) ? now : expiresAt;
    expiresAt = base.add(const Duration(minutes: 3));
    extended = true;
  }

  Map<String, Object?> json() {
    final paid = cafe.orders.any((o) => o['status'] == 'PAID');
    final left = expiresAt.difference(clock()).inSeconds;
    return tableJson(
      remaining: paid ? null : (left < 0 ? 0 : left),
      extended: extended,
    );
  }

  (int, Object?) handle(RequestOptions req) {
    if (req.path.endsWith('/extend')) {
      extendCalls++;
      if (extended) {
        return (409, apiError(409, 'Table session can only be extended once.'));
      }
      extendElsewhere();
      return (200, json());
    }
    if (req.path.startsWith('/api/tables/')) return (200, json());
    return cafe.handle(req);
  }
}

MenuItem item(int id) =>
    MenuItem.fromJson(menuJson.firstWhere((m) => m['itemId'] == id));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  DateTime clock() => now;
  late TableServer server;
  late TestDeps d;
  late List<String> notices;
  StreamSubscription<String>? sub;

  setUp(() async {
    // Oturuş anı sunucu saatinden (gerçek saat) alınır; sahte saat oradan
    // başlar ki siparişler bu oturuşa ait sayılsın.
    now = DateTime.now();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    server = TableServer(clock);
    d = await buildDeps(server.handle, clock: clock);
    notices = [];
    sub = d.table.notices.listen(notices.add);
    await d.table.enterWithCode('2615');
  });

  tearDown(() async {
    await sub?.cancel();
    d.scope.dispose();
  });

  TableSession table() => d.table;
  OrdersState orders() => d.scope.orders;

  group('masa süresi', () {
    test(
      'ilk 5 dk dolunca +3 dk kendiliğinden eklenir ve bir kez duyurulur',
      () async {
        expect(table().remaining, const Duration(minutes: 5));
        expect(formatRemaining(table().remaining!), '05:00');

        now = now.add(const Duration(minutes: 5));
        await table().checkTimeUp();
        await pumpEventQueue();

        expect(server.extendCalls, 1);
        expect(table().table!.sessionExtended, isTrue);
        expect(table().remaining, const Duration(minutes: 3));
        expect(formatRemaining(table().remaining!), '03:00');
        expect(table().timeUp, isFalse);
        expect(notices, [TableSession.autoExtendNotice]);

        // İkinci kontrol yeniden uzatmaz, yeniden duyurmaz.
        await table().checkTimeUp();
        await pumpEventQueue();
        expect(server.extendCalls, 1);
        expect(notices, hasLength(1));

        // 3 dk da bitince sipariş kapanır; bir daha uzatılmaz.
        now = now.add(const Duration(minutes: 3));
        await table().checkTimeUp();
        expect(table().timeUp, isTrue);
        expect(table().phase, TimerPhase.expired);
        expect(server.extendCalls, 1);
      },
    );

    test(
      'masadaki başka cihaz önce uzattıysa (409) bu cihazda da duyurulur',
      () async {
        now = now.add(const Duration(minutes: 5));
        server.extendElsewhere();

        await table().checkTimeUp();
        await pumpEventQueue();

        expect(server.extendCalls, 1); // bizimki 409 aldı
        expect(table().table!.sessionExtended, isTrue);
        expect(table().remaining, const Duration(minutes: 3));
        expect(notices, [TableSession.autoExtendNotice]);
      },
    );

    test(
      'başka cihazın otomatik uzatması yoklamada son andan biraz önce görünse de duyurulur',
      () async {
        // Bu cihazın saati 2 sn geride: diğer cihaz 5. dk'da uzattı, bizde
        // henüz 4:58.
        now = now.add(const Duration(minutes: 4, seconds: 58));
        server.expiresAt = now.add(const Duration(seconds: 2, minutes: 3));
        server.extended = true;

        await table().refresh();
        await pumpEventQueue();
        expect(notices, [TableSession.autoExtendNotice]);
      },
    );

    test(
      'elle +3 dk duyurulmaz; süre bitince otomatik uzatma olmaz, sipariş kapanır',
      () async {
        now = now.add(const Duration(minutes: 2));
        await table().extend();
        await pumpEventQueue();
        expect(notices, isEmpty);
        expect(table().remaining, const Duration(minutes: 6));

        now = now.add(const Duration(minutes: 6));
        await table().checkTimeUp();
        expect(server.extendCalls, 1); // yalnız elle yapılan
        expect(table().timeUp, isTrue);
        expect(notices, isEmpty);

        d.scope.cart.addDefault(item(3));
        await expectLater(
          orders().placeOrder(),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'message',
              OrdersState.tableTimeUpMessage,
            ),
          ),
        );
        expect(server.cafe.lastCreate, isNull);
      },
    );

    test(
      'ilk 5 dk bitip otomatik uzatma henüz yapılmadıysa sipariş kapanmış sayılmaz',
      () async {
        now = now.add(const Duration(minutes: 5, seconds: 1));
        expect(table().phase, TimerPhase.expired);
        expect(table().timeUp, isFalse); // +3 dk gelecek
      },
    );
  });

  group('ödeme süresi', () {
    test('ödeme sayacı tam 05:00 ile başlar', () async {
      d.scope.cart.addDefault(item(3));
      final o = await orders().placeOrder();
      final limit = orders().payLimit(o.orderId)!;
      expect(limit.byTable, isFalse);
      expect(formatRemaining(limit.until.difference(now)), '05:00');
    });

    test(
      'masa süresi önce biterse ödeme masa süresiyle kapanır ve sipariş iptal edilir',
      () async {
        // 4. dk'da elle uzatıldı: masa 8. dk'da biter. Sipariş 4. dk'da verildi,
        // kendi süresi 9. dk'da biterdi.
        now = now.add(const Duration(minutes: 4));
        await table().extend();
        d.scope.cart.addDefault(item(3));
        final o = await orders().placeOrder();

        final limit = orders().payLimit(o.orderId)!;
        expect(limit.byTable, isTrue);
        expect(limit.until.difference(now), const Duration(minutes: 4));

        now = now.add(const Duration(minutes: 4));
        await expectLater(
          orders().pay(
            order: o,
            cardNumber: '4242424242424242',
            expiry: '12/29',
            cvv: '123',
          ),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'message',
              OrdersState.tableTimeUpMessage,
            ),
          ),
        );
        expect(
          server.cafe.orders.single['status'],
          'UNDER_REVIEW',
        ); // ödeme gitmedi

        // Süre bitişi dinleyicilere ulaşınca sipariş iptal edilir (stok döner).
        await table().checkTimeUp();
        await pumpEventQueue();
        expect(server.cafe.orders.single['status'], 'CANCELLED');
        expect(orders().awaitingPayment, isNull);
      },
    );

    test(
      'uzatılmamış masada ödeme sınırı otomatik +3 dk ile hesaplanır',
      () async {
        now = now.add(const Duration(minutes: 4));
        d.scope.cart.addDefault(item(3));
        final o = await orders().placeOrder();
        final limit = orders().payLimit(o.orderId)!;
        // Masa 5 + 3 = 8. dk'da biter, sipariş 9. dk'da biterdi.
        expect(limit.byTable, isTrue);
        expect(limit.until.difference(now), const Duration(minutes: 4));
      },
    );

    test(
      '409 "Current status: CANCELLED": yoklama eski olsa da sipariş iptal sayılır',
      () async {
        d.scope.cart.addDefault(item(3));
        final o = await orders().placeOrder();
        server.cafe.frozenList = [
          for (final x in server.cafe.orders) {...x},
        ];
        server.cafe.orders.single['status'] = 'CANCELLED';

        try {
          await orders().pay(
            order: o,
            cardNumber: '4242424242424242',
            expiry: '12/29',
            cvv: '123',
          );
          fail('409 bekleniyordu');
        } on ApiException catch (e) {
          expect(e.isConflict, isTrue);
          final synced = await orders().syncAfterConflict(o.orderId, e);
          expect(synced!.status, OrderStatus.cancelled);
        }
        expect(orders().awaitingPayment, isNull);
      },
    );

    test('stok bitti: 409 açıkça tanınır', () async {
      server.cafe.soldOut.add(3);
      d.scope.cart.addDefault(item(3));
      try {
        await orders().placeOrder();
        fail('409 bekleniyordu');
      } on ApiException catch (e) {
        expect(e.isOutOfStock, isTrue);
        expect(
          e.outOfStockItem,
          menuJson.firstWhere((m) => m['itemId'] == 3)['name'],
        );
      }
    });
  });

  test(
    'garson: otomatik uzatılan masanın erken düşmüş uyarısı gösterilmez',
    () {
      CafeTable t(int? remaining) => CafeTable.fromJson({
        ...tableJson(remaining: remaining, extended: true),
        'waiterAlertSent': true,
      });
      expect(t(170).isOverdue, isFalse);
      expect(t(0).isOverdue, isTrue);
      expect(t(null).isOverdue, isFalse); // ödendi, sayaç kalktı
    },
  );

  test('masaya yeniden oturunca menü (stok) yeniden yüklenir', () async {
    await d.scope.menu.load(); // menü ekranının ilk yüklemesi
    await d.table.leave();
    final before = d.backend.requests.where((r) => r.path == '/api/menu').length;
    await d.table.enterWithCode('2615');
    await pumpEventQueue();
    final after = d.backend.requests.where((r) => r.path == '/api/menu').length;
    expect(after, before + 1);
  });

  test('kategori adı: Savory & Snacks -> Savory Bites', () {
    expect(categoryLabel('Savory & Snacks'), 'Savory Bites');
    expect(categoryLabel('Hot Coffee'), 'Hot Coffee');
  });
}
