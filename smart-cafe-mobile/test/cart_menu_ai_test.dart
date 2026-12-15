import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/core/format.dart';
import 'package:smart_cafe_mobile/models/menu.dart';
import 'package:smart_cafe_mobile/state/cart.dart';
import 'package:smart_cafe_mobile/state/customer_tabs.dart';

import 'support/fixtures.dart';
import 'support/test_app.dart';

MenuItem item(int id) => MenuItem.fromJson(menuJson.firstWhere((m) => m['itemId'] == id));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('fiyat ve sepet', () {
    test('boyut farkı + ekstralar birim fiyata eklenir', () {
      final cap = item(3);
      final line = CartLine(
        item: cap,
        size: cap.sizes[1], // Medium +20
        addOns: [cap.addOns[1], cap.addOns[2]], // Oat Milk 45 + Extra shot 50
        removed: ['Cinnamon'],
        quantity: 2,
      );
      expect(line.unitPrice, 295);
      expect(line.lineTotal, 590);
      expect(line.optionsSummary, 'Medium · Oat Milk · Extra Espresso Shot · No Cinnamon');

      final req = line.toRequest().toJson();
      expect(req, {
        'itemId': 3,
        'quantity': 2,
        'sizeCode': 'M',
        'addOnIds': [2, 3],
        'removedIngredients': ['Cinnamon'],
      });
    });

    test('Espresso varsayılanı Single, Double +35', () {
      final e = item(1);
      expect(e.defaultSize?.sizeLabel, 'Single');
      expect(e.sizes.map((s) => s.sizeLabel), ['Single', 'Double']);
      expect(CartLine(item: e, size: e.sizes[1], addOns: const [], removed: const [], quantity: 1).unitPrice, 155);
    });

    test('aynı seçenekler birleşir, farklılar ayrı satır olur; adet 1-20', () {
      final cart = Cart();
      final cap = item(3);
      CartLine make(MenuItemSize s, int q) =>
          CartLine(item: cap, size: s, addOns: const [], removed: const [], quantity: q);

      cart.add(make(cap.sizes[0], 1));
      cart.add(make(cap.sizes[0], 2));
      cart.add(make(cap.sizes[2], 1));
      expect(cart.lines.length, 2);
      expect(cart.count, 4);
      expect(cart.total, 180 * 3 + 220.0);

      cart.setQuantity(cart.lines.first, 99);
      expect(cart.lines.first.quantity, 20);
      cart.setQuantity(cart.lines.first, 0);
      expect(cart.lines.length, 1);
    });

    test('tek dokunuşla ekleme varsayılan boyutu kullanır', () {
      final cart = Cart()..addDefault(item(3));
      expect(cart.lines.single.size?.sizeCode, 'S');
      expect(cart.total, 180);
    });

    test('fiyat biçimi', () {
      expect(formatPrice(180), '₺180');
      expect(formatPrice(182.5), '₺182.50');
      expect(formatDelta(20), '+₺20');
    });
  });

  group('menü durumu', () {
    test('19 ürünlük liste gibi: kategori ve arama yerelde, alerjen sunucuda', () async {
      final d = await buildDeps(cafeBackend());
      final menu = d.scope.menu;
      await menu.load();
      expect(menu.allItems.length, 4);
      expect(menu.allergens.length, 6);
      expect(menu.byId(11)!.soldOut, isTrue);

      menu.setCategory('Hot Coffee');
      expect(menu.visibleItems.map((m) => m.name), ['Espresso', 'Cappuccino']);
      menu.setQuery('capp');
      expect(menu.visibleItems.map((m) => m.name), ['Cappuccino']);
      menu.setCategory(null);
      menu.setQuery('');

      await menu.setExcluded({'DAIRY', 'GLUTEN'});
      expect(d.backend.requests.last.queryParameters['excludeAllergens'], 'DAIRY,GLUTEN');
      expect(menu.allItems.map((m) => m.name), ['Espresso', 'Lemonade & Mint']);
    });
  });

  group('AI', () {
    test('geçmiş eskiden yeniye, öneri recommendedItemIds ile gelir', () async {
      final d = await buildDeps(cafeBackend(history: [
        {'logId': 2, 'userQuery': 'second', 'aiResponse': 'b', 'selectedAllergens': [], 'createdAt': '2026-12-12T11:00:00Z'},
        {'logId': 1, 'userQuery': 'first', 'aiResponse': 'a', 'selectedAllergens': [], 'createdAt': '2026-12-12T10:00:00Z'},
      ]));
      final chat = d.scope.chat;
      await chat.loadHistory(3, 'g');
      expect(chat.messages.map((m) => m.text), ['first', 'a', 'second', 'b']);

      await chat.send(tableId: 3, guestSessionId: 'g', query: 'something cold', allergens: ['DAIRY']);
      final body = d.backend.requests.last.data as Map;
      expect(body['selectedAllergens'], ['DAIRY']);
      expect(body['tableId'], 3);
      expect(chat.messages.last.recommendedIds, [9]);
      expect(chat.messages.last.allergenChecked, isTrue);
    });
  });

  test('masadan çıkınca sepet, sohbet ve filtreler temizlenir', () async {
    final d = await buildDeps(cafeBackend());
    await d.table.enterWithCode('2615');
    d.scope.cart.addDefault(item(3));
    await d.scope.menu.setExcluded({'DAIRY'});
    d.scope.tabs.go(CustomerTab.cart);

    await d.table.leave();
    expect(d.scope.cart.isEmpty, isTrue);
    expect(d.scope.menu.excluded, isEmpty);
    expect(d.scope.tabs.current, CustomerTab.menu);
  });
}
