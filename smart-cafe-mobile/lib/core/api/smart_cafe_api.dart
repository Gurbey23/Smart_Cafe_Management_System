import '../../models/ai.dart';
import '../../models/auth.dart';
import '../../models/json.dart';
import '../../models/menu.dart';
import '../../models/order.dart';
import '../../models/payment.dart';
import '../../models/table.dart';
import '../server_clock.dart';
import 'api_client.dart';

/// openapi.json'daki müşteri ve garson uç noktaları.
class SmartCafeApi {
  SmartCafeApi(this._c);

  final ApiClient _c;

  ServerClock get clock => _c.clock;

  Json _obj(dynamic d) => (d as Map).cast<String, dynamic>();
  List<T> _list<T>(dynamic d, T Function(Json) f) => toList(d, f);

  // ---- Kimlik doğrulama --------------------------------------------------

  Future<StaffSession> login(String email, String password) async =>
      StaffSession.fromJson(
        _obj(
          await _c.post(
            '/api/auth/login',
            body: {'email': email.trim(), 'password': password},
          ),
        ),
      );

  // ---- Masalar (misafir) -------------------------------------------------

  /// QR token ya da 4 haneli kodla masaya gir. [guestSessionId] verilirse
  /// aynı misafir oturumu sürdürülür.
  Future<CafeTable> enterTable({
    String? qrToken,
    String? fallbackCode,
    required String guestSessionId,
  }) async => CafeTable.fromJson(
    _obj(
      await _c.post(
        '/api/tables/enter',
        body: {
          'qrToken': ?qrToken,
          'fallbackCode': ?fallbackCode,
          'guestSessionId': guestSessionId,
        },
      ),
    ),
  );

  /// Ortak sayaca bir defaya mahsus +3 dk.
  Future<CafeTable> extendTable(int tableId) async =>
      CafeTable.fromJson(_obj(await _c.post('/api/tables/$tableId/extend')));

  Future<CafeTable> getTable(int tableId) async =>
      CafeTable.fromJson(_obj(await _c.get('/api/tables/$tableId')));

  Future<List<CafeTable>> getTableMap() async =>
      _list(await _c.get('/api/tables/map'), CafeTable.fromJson);

  // ---- Menü --------------------------------------------------------------

  Future<List<MenuItem>> getMenu({
    String? category,
    List<String> excludeAllergens = const [],
  }) async => _list(
    await _c.get(
      '/api/menu',
      query: {
        'category': ?category,
        if (excludeAllergens.isNotEmpty)
          'excludeAllergens': excludeAllergens.join(','),
      },
    ),
    MenuItem.fromJson,
  );

  Future<MenuItem> getMenuItem(int id) async =>
      MenuItem.fromJson(_obj(await _c.get('/api/menu/$id')));

  Future<List<String>> getCategories() async =>
      toStringList(await _c.get('/api/menu/categories'));

  Future<List<Allergen>> getAllergens() async =>
      _list(await _c.get('/api/menu/allergens'), Allergen.fromJson);

  // ---- Siparişler (misafir) ----------------------------------------------

  Future<Order> createOrder({
    required int tableId,
    required String guestSessionId,
    required List<OrderItemRequest> items,
    String? guestLabel,
    String? customerNote,
  }) async => Order.fromJson(
    _obj(
      await _c.post(
        '/api/orders',
        body: {
          'tableId': tableId,
          'guestSessionId': guestSessionId,
          if (guestLabel != null && guestLabel.isNotEmpty)
            'guestLabel': guestLabel,
          if (customerNote != null && customerNote.isNotEmpty)
            'customerNote': customerNote,
          'items': items.map((e) => e.toJson()).toList(),
        },
      ),
    ),
  );

  Future<Order> getOrder(int orderId) async =>
      Order.fromJson(_obj(await _c.get('/api/orders/$orderId')));

  Future<List<Order>> getGuestOrders(String guestSessionId) async => _list(
    await _c.get('/api/orders', query: {'guestSessionId': guestSessionId}),
    Order.fromJson,
  );

  Future<Order> cancelOrder(int orderId, String guestSessionId) async =>
      Order.fromJson(
        _obj(
          await _c.post(
            '/api/orders/$orderId/cancel',
            query: {'guestSessionId': guestSessionId},
          ),
        ),
      );

  // ---- Ödeme -------------------------------------------------------------

  /// 402 => kart reddedildi, [ApiException.isPaymentDeclined] ile tekrar denenir.
  Future<PaymentReceipt> simulatePayment({
    required int orderId,
    required String guestSessionId,
    required String cardNumber,
    required String expiry,
    required String cvv,
    String? cardHolderName,
  }) async => PaymentReceipt.fromJson(
    _obj(
      await _c.post(
        '/api/payments/simulate',
        body: {
          'orderId': orderId,
          'guestSessionId': guestSessionId,
          if (cardHolderName != null && cardHolderName.isNotEmpty)
            'cardHolderName': cardHolderName,
          'cardNumber': cardNumber,
          'expiry': expiry,
          'cvv': cvv,
        },
      ),
    ),
  );

  // ---- AI asistanı -------------------------------------------------------

  Future<AiRecommendation> recommend({
    required int tableId,
    required String guestSessionId,
    required String query,
    List<String> selectedAllergens = const [],
  }) async => AiRecommendation.fromJson(
    _obj(
      await _c.post(
        '/api/ai/recommend',
        body: {
          'tableId': tableId,
          'guestSessionId': guestSessionId,
          'query': query,
          'selectedAllergens': selectedAllergens,
        },
      ),
    ),
  );

  Future<List<AiChatHistoryItem>> aiHistory(
    int tableId,
    String guestSessionId,
  ) async => _list(
    await _c.get(
      '/api/ai/history',
      query: {'tableId': tableId, 'guestSessionId': guestSessionId},
    ),
    AiChatHistoryItem.fromJson,
  );

  // ---- Garson (JWT) ------------------------------------------------------

  Future<List<Order>> getReadyOrders() async =>
      _list(await _c.get('/api/waiter/orders/ready'), Order.fromJson);

  Future<Order> serveOrder(int orderId) async =>
      Order.fromJson(_obj(await _c.patch('/api/waiter/orders/$orderId/serve')));

  Future<List<CafeTable>> getWaiterAlerts() async =>
      _list(await _c.get('/api/waiter/alerts'), CafeTable.fromJson);

  /// 409 => masada aktif sipariş var.
  Future<CafeTable> markTableVacant(int tableId) async => CafeTable.fromJson(
    _obj(await _c.patch('/api/waiter/tables/$tableId/vacant')),
  );
}
