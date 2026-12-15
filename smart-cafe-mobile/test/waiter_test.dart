import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/core/api/api_exception.dart';
import 'package:smart_cafe_mobile/core/theme.dart';
import 'package:smart_cafe_mobile/state/waiter_state.dart';
import 'package:smart_cafe_mobile/state/waiter_tabs.dart';

import 'support/fixtures.dart';
import 'support/test_app.dart';

void main() {
  setUp(() {
    AppTheme.useGoogleFonts = false;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('garson durumu', () {
    test('harita, uyarılar, hazır siparişler ve boşaltma kuralları', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final backend = WaiterBackend();
      final d = await buildDeps(backend.handle);
      await d.app.loginWaiter('Mefe@smartcafe.com', 'waiter123');
      final w = d.scope.waiter;
      await w.refresh();

      expect(w.tables.length, 12);
      expect(w.tables.where((t) => t.capacity == 2).length, 4);
      expect(w.alerts.single.tableNumber, 'T03');
      expect(w.readyOrders.single.orderCode, 'SC-R501');
      expect(w.occupiedCount, 3);

      final t3 = w.tableById(3)!, t5 = w.tableById(5)!, t8 = w.tableById(8)!, t1 = w.tableById(1)!;
      expect(w.activeOrderOf(t5), ActiveOrderState.ready);
      expect(w.canVacate(t5), isFalse); // READY sipariş var
      expect(w.canVacate(t1), isFalse); // zaten boş
      expect(w.canVacate(t8), isTrue); // harita PREPARING'i göstermiyor

      // 409 => açıklama için hata iletilir, masa bir süre pasif kalır
      await expectLater(w.vacate(8),
          throwsA(isA<ApiException>().having((e) => e.isConflict, '409', isTrue)));
      expect(w.canVacate(w.tableById(8)!), isFalse);
      expect(w.activeOrderOf(w.tableById(8)!), ActiveOrderState.active);

      // Uyarılı masa boşaltılır, uyarı kalkar
      expect(w.canVacate(t3), isTrue);
      await w.vacate(3);
      expect(backend.vacated, [3]);
      expect(w.alerts, isEmpty);

      // READY -> SERVED, sonra masa boşaltılabilir
      await w.serve(501);
      expect(backend.served, [501]);
      await w.refresh();
      expect(w.readyOrders, isEmpty);
      expect(w.canVacate(w.tableById(5)!), isTrue);

      d.scope.dispose();
    });

    test('ödeme yapılmış (sayacı kalkmış) masanın eski uyarısı gösterilmez', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final backend = WaiterBackend();
      backend.tables[3]!['sessionExpiresAt'] = null; // ilk PAID sonrası
      final d = await buildDeps(backend.handle);
      await d.app.loginWaiter('Mefe@smartcafe.com', 'waiter123');
      await d.scope.waiter.refresh();
      expect(d.scope.waiter.alerts, isEmpty);
      expect(d.scope.waiter.hasAlert(3), isFalse);
      d.scope.dispose();
    });

    test('backend hasActiveOrder gönderirse doğrudan kullanılır', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final backend = WaiterBackend();
      backend.tables[8]!['hasActiveOrder'] = true;
      final d = await buildDeps(backend.handle);
      await d.app.loginWaiter('Mefe@smartcafe.com', 'waiter123');
      await d.scope.waiter.refresh();
      expect(d.scope.waiter.canVacate(d.scope.waiter.tableById(8)!), isFalse);
      d.scope.dispose();
    });

    test('çıkışta yoklama durur ve veriler temizlenir', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final d = await buildDeps(WaiterBackend().handle);
      await d.app.loginWaiter('Mefe@smartcafe.com', 'waiter123');
      await d.scope.waiter.refresh();
      expect(d.scope.waiter.tables, isNotEmpty);
      await d.app.logoutWaiter();
      expect(d.scope.waiter.tables, isEmpty);
      d.scope.dispose();
    });
  });

  Future<(TestDeps, WaiterBackend)> openWaiter(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final backend = WaiterBackend();
    final d = await pumpApp(tester, backend.handle);
    await tester.runAsync(() async {
      await d.app.loginWaiter('Mefe@smartcafe.com', 'waiter123');
      await d.scope.waiter.refresh();
    });
    await settle(tester);
    return (d, backend);
  }

  Future<void> finish(WidgetTester tester, TestDeps d) async {
    d.scope.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('Overview: kırmızı 8 dk uyarı kartı en üstte', (tester) async {
    final (d, _) = await openWaiter(tester);

    expect(find.text('Floor service'), findsOneWidget);
    final card = find.byKey(const Key('alert-3'));
    expect(card, findsOneWidget);
    expect(find.text('Table T03 · 8 min without a paid order'), findsOneWidget);
    final box = tester.widget<Container>(card).decoration as BoxDecoration;
    expect(box.color, AppColors.alertBg);
    final title = tester.widget<Text>(find.text('Table T03 · 8 min without a paid order'));
    expect(title.style?.color, AppColors.alertFg);
    final icon = tester.widget<Icon>(find.descendant(of: card, matching: find.byIcon(Icons.warning_amber_rounded)));
    expect(icon.color, AppColors.alertFg);

    // Kart, özet ve "Ready for delivery" bölümünden önce gelir
    expect(tester.getTopLeft(card).dy, lessThan(tester.getTopLeft(find.text('Ready orders').first).dy));

    await tester.tap(find.text('Dismiss'));
    await tester.pump();
    expect(find.byKey(const Key('alert-3')), findsNothing);

    await finish(tester, d);
  });

  testWidgets('Harita: aktif siparişli masada pasif buton, 409 açıklaması', (tester) async {
    final (d, _) = await openWaiter(tester);
    d.scope.waiterTabs.go(WaiterTab.tables);
    await settle(tester);

    expect(find.text('Live table map'), findsOneWidget);
    expect(find.text('Occupied 3'), findsOneWidget);
    expect(find.text('Vacant 9'), findsOneWidget);

    // T05: READY sipariş => soluk, tıklanamaz "Mark Vacant"
    await tester.tap(find.byKey(const Key('table-5')));
    await tester.pump();
    final passive = find.byKey(const Key('vacant-disabled-5'));
    expect(passive, findsOneWidget);
    final pbox = tester.widget<Container>(passive).decoration as BoxDecoration;
    expect(pbox.color, AppColors.sand);
    expect((pbox.border as Border).top.color, AppColors.sandDark);
    expect(tester.widget<Text>(find.descendant(of: passive, matching: find.text('Mark Vacant'))).style?.color,
        AppColors.stone);
    expect(find.text('Cannot vacate until active orders are served.'), findsOneWidget);

    // T08: harita bilmiyor => açık; 409 gelince açıklayıcı uyarı ve pasif
    await tester.tap(find.byKey(const Key('table-8')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('vacant-8')));
    await settle(tester);
    await tester.tap(find.text('Confirm vacant'));
    await waitFor(tester, find.text('Table 08 still has an active order'));
    expect(find.text('Table 08 still has an active order'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await settle(tester);
    expect(find.byKey(const Key('vacant-disabled-8')), findsOneWidget);

    await finish(tester, d);
  });

  testWidgets('Hazır sipariş: detay ve teslim (READY -> SERVED)', (tester) async {
    final (d, backend) = await openWaiter(tester);
    d.scope.waiterTabs.go(WaiterTab.orders);
    await settle(tester);

    expect(find.text('1 order waiting for delivery'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ready-501')).last);
    await settle(tester);
    expect(find.text('Note: Extra napkins'), findsOneWidget);
    expect(find.text('Oat Milk · No Cinnamon'), findsOneWidget);

    await tester.tap(find.byKey(const Key('mark-delivered')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('confirm-delivery')));
    await waitFor(tester, find.text('SC-R501 delivered to Table 05.'));
    expect(backend.served, [501]);
    await settle(tester);
    expect(find.text('Nothing waiting for delivery'), findsOneWidget);

    await finish(tester, d);
  });
}
