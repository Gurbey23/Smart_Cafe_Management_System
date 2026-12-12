import 'package:dio/dio.dart';

import 'fake_backend.dart';
import 'test_app.dart';

Map<String, Object?> _allergen(int id, String code, String name) =>
    {'allergenId': id, 'name': name, 'badgeCode': code, 'severityNote': null, 'containsTrace': false};

final allergensJson = [
  _allergen(1, 'TREE_NUTS', 'Tree Nuts'),
  _allergen(2, 'PEANUTS', 'Peanuts'),
  _allergen(3, 'DAIRY', 'Dairy & Milk Products'),
  _allergen(4, 'GLUTEN', 'Gluten'),
  _allergen(5, 'SOY', 'Soy'),
  _allergen(6, 'EGGS', 'Eggs'),
];

Map<String, Object?> _addOn(int id, String name, String group, double price) =>
    {'addonId': id, 'name': name, 'addonGroup': group, 'extraPrice': price, 'isAvailable': true};

final _sml = [
  {'sizeId': 1, 'sizeCode': 'S', 'sizeLabel': 'Small', 'priceDelta': 0.0, 'isDefault': true},
  {'sizeId': 2, 'sizeCode': 'M', 'sizeLabel': 'Medium', 'priceDelta': 20.0, 'isDefault': false},
  {'sizeId': 3, 'sizeCode': 'L', 'sizeLabel': 'Large', 'priceDelta': 40.0, 'isDefault': false},
];

/// Gerçek seed'den 4 ürün: boyutlu kahve, Espresso (Single/Double),
/// boyutsuz soğuk içecek ve tükenmiş Almond Croissant.
final menuJson = <Map<String, Object?>>[
  {
    'itemId': 11, 'name': 'Almond Croissant', 'category': 'Bakery', 'price': 195.0,
    'description': 'Flaky butter croissant.', 'calories': 340, 'ingredients': '',
    'removableIngredients': ['Sliced Almonds'], 'stockQuantity': 0, 'lowStockThreshold': 5,
    'lowStock': true, 'isAvailable': false, 'imageUrl': null, 'sizes': [], 'addOns': [],
    'allergens': [allergensJson[0], allergensJson[2], allergensJson[3], allergensJson[5]],
  },
  {
    'itemId': 1, 'name': 'Espresso', 'category': 'Hot Coffee', 'price': 120.0,
    'description': 'Rich single-origin shot.', 'calories': 5, 'ingredients': '',
    'removableIngredients': [], 'stockQuantity': 40, 'lowStockThreshold': 5, 'lowStock': false,
    'isAvailable': true, 'imageUrl': null,
    'sizes': [
      {'sizeId': 20, 'sizeCode': 'S', 'sizeLabel': 'Single', 'priceDelta': 0.0, 'isDefault': true},
      {'sizeId': 21, 'sizeCode': 'M', 'sizeLabel': 'Double', 'priceDelta': 35.0, 'isDefault': false},
    ],
    'addOns': [_addOn(3, 'Extra Espresso Shot', 'Coffee', 50), _addOn(4, 'Vanilla Syrup', 'Syrups', 35)],
    'allergens': [],
  },
  {
    'itemId': 3, 'name': 'Cappuccino', 'category': 'Hot Coffee', 'price': 180.0,
    'description': 'Espresso with silky steamed milk.', 'calories': 150, 'ingredients': '',
    'removableIngredients': ['Cinnamon', 'Milk Foam'], 'stockQuantity': 24, 'lowStockThreshold': 5,
    'lowStock': false, 'isAvailable': true, 'imageUrl': null, 'sizes': _sml,
    'addOns': [
      _addOn(1, 'Almond Milk', 'Milk options', 45),
      _addOn(2, 'Oat Milk', 'Milk options', 45),
      _addOn(3, 'Extra Espresso Shot', 'Coffee', 50),
      _addOn(4, 'Vanilla Syrup', 'Syrups', 35),
    ],
    'allergens': [allergensJson[2]],
  },
  {
    'itemId': 9, 'name': 'Lemonade & Mint', 'category': 'Iced Drinks', 'price': 150.0,
    'description': 'Freshly squeezed lemonade.', 'calories': 110, 'ingredients': '',
    'removableIngredients': ['Ice', 'Mint Leaves'], 'stockQuantity': 20, 'lowStockThreshold': 5,
    'lowStock': false, 'isAvailable': true, 'imageUrl': null, 'sizes': [], 'addOns': [],
    'allergens': [],
  },
];

/// Yol bazlı sahte backend: masa, menü, AI.
FakeHandler cafeBackend({
  List<Map<String, Object?>> history = const [],
  void Function(RequestOptions)? onRequest,
}) =>
    (req) {
      onRequest?.call(req);
      final p = req.path;
      if (p == '/api/tables/enter' || p.startsWith('/api/tables/')) return (200, tableJson());
      if (p == '/api/menu/categories') return (200, ['Bakery', 'Hot Coffee', 'Iced Drinks']);
      if (p == '/api/menu/allergens') return (200, allergensJson);
      if (p == '/api/menu') {
        final ex = '${req.queryParameters['excludeAllergens'] ?? ''}'.split(',');
        return (
          200,
          menuJson
              .where((m) => !(m['allergens'] as List)
                  .any((a) => ex.contains((a as Map)['badgeCode'])))
              .toList(),
        );
      }
      if (p.startsWith('/api/menu/')) {
        final id = int.parse(p.split('/').last);
        return (200, menuJson.firstWhere((m) => m['itemId'] == id));
      }
      if (p == '/api/ai/history') return (200, history);
      if (p == '/api/ai/recommend') {
        return (200, {
          'logId': 7,
          'reply': 'Seçtiğiniz alerjenlere (DAIRY) karşı güvenli öneriler: Lemonade & Mint (150.00 TL).',
          'recommendedItemIds': [9],
          'recommendedItems': [
            {'itemId': 9, 'name': 'Lemonade & Mint', 'category': 'Iced Drinks', 'price': 150.0, 'calories': 110, 'imageUrl': null},
          ],
          'selectedAllergens': (req.data as Map)['selectedAllergens'],
          'allergenChecked': true,
          'provider': 'rule-based',
          'createdAt': '2026-12-12T12:00:00Z',
        });
      }
      return (404, apiError(404, 'not found'));
    };
