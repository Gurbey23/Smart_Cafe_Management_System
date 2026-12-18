import 'package:flutter_test/flutter_test.dart';
import 'package:smart_cafe_mobile/core/menu_search.dart';
import 'package:smart_cafe_mobile/models/menu.dart';

import 'support/fixtures.dart';

void main() {
  MenuItem item(String name, String category) =>
      MenuItem.fromJson({...menuJson.first, 'name': name, 'category': category});

  final items = [
    item('White Chocolate Mocha', 'Hot Coffee'),
    item('Espresso', 'Hot Coffee'),
    item('Iced Oat Latte', 'Iced Drinks'),
    item('Hazelnut Brownie', 'Desserts'),
    item('Cinnamon Roll', 'Bakery'),
    item('Soy Glazed Veggie Wrap', 'Savory & Snacks'),
  ];
  List<String> search(String q) => searchMenu(items, q).map((m) => m.name).toList();

  test('harf kelime başından aranır: W -> White Chocolate Mocha, Brownie değil', () {
    expect(search('W'), ['White Chocolate Mocha', 'Soy Glazed Veggie Wrap']);
    expect(search('wh'), ['White Chocolate Mocha']);
    expect(search('b'), ['Hazelnut Brownie']);
    expect(search('rownie'), isEmpty);
  });

  test('addaki her kelimenin başı aranabilir, birden çok kelime yazılabilir', () {
    expect(search('mocha'), ['White Chocolate Mocha']);
    expect(search('iced lat'), ['Iced Oat Latte']);
    expect(search('iced mocha'), isEmpty);
  });

  test('ürün adı uyarsa kategori karışmaz, uymazsa kategori aranır', () {
    expect(search('c'), ['White Chocolate Mocha', 'Cinnamon Roll']); // Espresso yok
    expect(search('coffee'), ['White Chocolate Mocha', 'Espresso']);
    expect(search('snacks'), ['Soy Glazed Veggie Wrap']);
    expect(search('bites'), ['Soy Glazed Veggie Wrap']);
  });

  test('boş arama hepsini gösterir; Türkçe klavye I harfi çalışır', () {
    expect(search('  '), hasLength(items.length));
    expect(search('İced'), ['Iced Oat Latte']);
    expect(search('ıced'), ['Iced Oat Latte']);
  });
}
