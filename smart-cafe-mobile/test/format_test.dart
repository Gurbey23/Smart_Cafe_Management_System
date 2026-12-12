import 'package:flutter_test/flutter_test.dart';
import 'package:smart_cafe_mobile/core/format.dart';
import 'package:smart_cafe_mobile/models/menu.dart';

import 'support/fixtures.dart';

void main() {
  test('sipariş kalemindeki boyut kodu menü etiketine çevrilir', () {
    final espresso = MenuItem.fromJson(menuJson[1]);
    final cappuccino = MenuItem.fromJson(menuJson[2]);
    expect(sizeLabel('M', espresso), 'Double');
    expect(sizeLabel('S', espresso), 'Single');
    expect(sizeLabel('M', cappuccino), 'Medium');
    expect(sizeLabel('Large', cappuccino), 'Large'); // etiket gelirse aynen
    expect(sizeLabel('L', null), 'Large'); // menü yüklenmemişse
    expect(sizeLabel(null, cappuccino), '');
  });
}
