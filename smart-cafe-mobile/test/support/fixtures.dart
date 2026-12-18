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

/// Sipariş ve ödemeyi de taklit eden durumlu sahte backend.
class CafeBackend {
  CafeBackend({DateTime Function()? now}) : _now = now ?? (() => DateTime.now().toUtc());

  final DateTime Function() _now;
  final List<Map<String, Object?>> orders = [];
  Map<String, Object?>? lastCreate;
  String? lastCancelGuest;
  int _nextId = 100;

  /// Bu ürünler sipariş anında stokta yok (başka misafir son adetleri aldı).
  final Set<int> soldOut = {};

  /// Doluysa GET /api/orders bu eski görüntüyü döndürür (gecikmiş yoklama).
  List<Map<String, Object?>>? frozenList;

  Map<String, Object?>? _byId(int id) => orders.where((o) => o['orderId'] == id).firstOrNull;

  (int, Object?) handle(RequestOptions req) {
    final p = req.path;
    final m = req.method;
    if (p == '/api/orders' && m == 'POST') {
      final body = (req.data as Map).cast<String, Object?>();
      lastCreate = body;
      final guest = body['guestSessionId'];
      if (orders.any((o) => o['guestSessionId'] == guest && o['status'] == 'UNDER_REVIEW')) {
        return (409, apiError(409, 'Bu misafir oturumunun zaten ödeme bekleyen bir siparişi var.'));
      }
      for (final raw in body['items'] as List) {
        final id = (raw as Map)['itemId'];
        if (soldOut.contains(id)) {
          final name = menuJson.firstWhere((x) => x['itemId'] == id)['name'];
          return (409, apiError(409, 'Item is out of stock or unavailable: $name'));
        }
      }
      final items = [
        for (final raw in body['items'] as List)
          () {
            final i = (raw as Map).cast<String, Object?>();
            final menu = menuJson.firstWhere((x) => x['itemId'] == i['itemId']);
            final price = menu['price'] as double;
            return {
              'itemId': i['itemId'],
              'itemName': menu['name'],
              'quantity': i['quantity'],
              'selectedSize': null,
              'unitPrice': price,
              'lineTotal': price * (i['quantity'] as int),
              'selectedAddOns': [],
              'removedIngredients': i['removedIngredients'],
            };
          }(),
      ];
      final now = _now();
      final order = <String, Object?>{
        'orderId': _nextId++,
        'orderCode': 'SC-${_nextId - 1}',
        'tableId': body['tableId'],
        'tableNumber': 'T03',
        'guestSessionId': guest,
        'status': 'UNDER_REVIEW',
        'totalAmount': items.fold<double>(0, (s, i) => s + (i['lineTotal'] as double)),
        'customerNote': body['customerNote'],
        'createdAt': now.toIso8601String(),
        'expiresAt': now.add(const Duration(minutes: 5)).toIso8601String(),
        'remainingSeconds': 300,
        'items': items,
      };
      orders.add(order);
      return (200, order);
    }
    if (p == '/api/orders' && m == 'GET') {
      if (frozenList != null) return (200, frozenList);
      return (200, orders.where((o) => o['guestSessionId'] == req.queryParameters['guestSessionId'] || o['guestSessionId'] == null).toList());
    }
    final cancel = RegExp(r'^/api/orders/(\d+)/cancel$').firstMatch(p);
    if (cancel != null) {
      final o = _byId(int.parse(cancel.group(1)!))!;
      lastCancelGuest = '${req.queryParameters['guestSessionId']}';
      if (o['status'] != 'UNDER_REVIEW') {
        return (409, apiError(409, 'Only UNDER_REVIEW orders can be cancelled. Current status: ${o['status']}'));
      }
      o['status'] = 'CANCELLED';
      return (200, o);
    }
    final get = RegExp(r'^/api/orders/(\d+)$').firstMatch(p);
    if (get != null) {
      final o = _byId(int.parse(get.group(1)!));
      return o == null ? (404, apiError(404, 'Sipariş bulunamadı')) : (200, o);
    }
    if (p == '/api/payments/simulate') {
      final body = (req.data as Map).cast<String, Object?>();
      final o = _byId(body['orderId'] as int)!;
      if (o['status'] != 'UNDER_REVIEW') {
        return (409, apiError(409, 'Only UNDER_REVIEW orders can be paid. Current status: ${o['status']}'));
      }
      final card = '${body['cardNumber']}';
      if (card.endsWith('0000')) {
        return (402, apiError(402, 'Kart banka tarafından reddedildi.', {
          'orderId': o['orderId'], 'txStatus': 'DECLINED', 'retryAllowed': true,
        }));
      }
      o['status'] = 'PAID';
      o['paidAt'] = _now().toIso8601String();
      return (200, {
        'paymentId': 1,
        'txStatus': 'APPROVED',
        'maskedCard': '**** **** **** ${card.substring(card.length - 4)}',
        'amount': o['totalAmount'],
        'paidAt': o['paidAt'],
        'orderId': o['orderId'],
        'orderCode': o['orderCode'],
        'orderStatus': 'PAID',
        'tableId': o['tableId'],
        'tableNumber': o['tableNumber'],
        'items': o['items'],
      });
    }
    if (p.startsWith('/api/tables/')) {
      final paid = orders.any((o) => o['status'] != 'UNDER_REVIEW' && o['status'] != 'CANCELLED' && o['status'] != 'EXPIRED');
      return (200, tableJson(remaining: paid ? null : 300));
    }
    return cafeBackend()(req);
  }
}

Map<String, Object?> orderJson(int id, {required int tableId, required String createdAt}) => {
      'orderId': id,
      'orderCode': 'SC-$id',
      'tableId': tableId,
      'tableNumber': 'T0$tableId',
      'status': 'SERVED',
      'totalAmount': 120.0,
      'createdAt': createdAt,
      'items': [],
    };

/// Garson uç noktalarını taklit eden durumlu sahte backend.
/// T03 dolu + uyarılı (süre doldu), T05 dolu + READY sipariş, T08 dolu
/// (sunucuda PREPARING sipariş var ama harita bunu göstermiyor), diğerleri boş.
class WaiterBackend {
  final Map<int, Map<String, Object?>> tables = {
    for (var i = 1; i <= 12; i++)
      i: {
        'tableId': i,
        'tableNumber': 'T${i.toString().padLeft(2, '0')}',
        'capacity': const [1, 2, 6, 9].contains(i) ? 2 : 4,
        'zone': 'Main seating',
        'status': const [3, 5, 8].contains(i) ? 'OCCUPIED' : 'VACANT',
        'active': true,
        'sessionExpiresAt': i == 3 ? '2026-12-12T10:00:00Z' : null,
        'remainingSeconds': i == 3 ? 0 : null,
        'sessionExtended': i == 3,
        'waiterAlertSent': i == 3,
      },
  };

  /// Masada aktif (bloklayan) sipariş: T05 READY, T08 PREPARING.
  final Map<int, String> activeOrders = {5: 'READY', 8: 'PREPARING'};
  final List<int> served = [];
  final List<int> vacated = [];

  Map<String, Object?> get readyOrder => {
        'orderId': 501,
        'orderCode': 'SC-R501',
        'tableId': 5,
        'tableNumber': 'T05',
        'status': 'READY',
        'totalAmount': 425.0,
        'customerNote': 'Extra napkins',
        'readyAt': DateTime.now().toUtc().subtract(const Duration(minutes: 2)).toIso8601String(),
        'items': [
          {'itemId': 3, 'itemName': 'Cappuccino', 'quantity': 1, 'selectedSize': 'Medium', 'unitPrice': 245.0,
           'lineTotal': 245.0, 'selectedAddOns': ['Oat Milk'], 'removedIngredients': ['Cinnamon']},
          {'itemId': 10, 'itemName': 'San Sebastian Cheesecake', 'quantity': 1, 'selectedSize': null,
           'unitPrice': 180.0, 'lineTotal': 180.0, 'selectedAddOns': [], 'removedIngredients': []},
        ],
      };

  (int, Object?) handle(RequestOptions req) {
    final p = req.path;
    if (p == '/api/auth/login') {
      return (200, {
        'accessToken': 'jwt', 'expiresAt': '2099-01-01T00:00:00Z', 'userId': 4,
        'fullName': 'Mehmet Efe', 'email': 'Mefe@smartcafe.com', 'role': 'WAITER',
      });
    }
    if (p == '/api/tables/map') return (200, tables.values.toList());
    if (p == '/api/waiter/alerts') {
      return (200, tables.values.where((t) => t['waiterAlertSent'] == true && t['status'] == 'OCCUPIED').toList());
    }
    if (p == '/api/waiter/orders/ready') {
      return (200, activeOrders[5] == 'READY' ? [readyOrder] : []);
    }
    final serve = RegExp(r'^/api/waiter/orders/(\d+)/serve$').firstMatch(p);
    if (serve != null) {
      served.add(int.parse(serve.group(1)!));
      activeOrders.remove(5);
      return (200, {...readyOrder, 'status': 'SERVED'});
    }
    final vacant = RegExp(r'^/api/waiter/tables/(\d+)/vacant$').firstMatch(p);
    if (vacant != null) {
      final id = int.parse(vacant.group(1)!);
      if (activeOrders.containsKey(id)) {
        return (409, apiError(409, 'Masada aktif veya ödeme bekleyen sipariş varken masa boşaltılamaz.'));
      }
      vacated.add(id);
      tables[id]!..['status'] = 'VACANT'..['waiterAlertSent'] = false..['sessionExpiresAt'] = null;
      return (200, tables[id]);
    }
    return (404, apiError(404, 'not found'));
  }
}
