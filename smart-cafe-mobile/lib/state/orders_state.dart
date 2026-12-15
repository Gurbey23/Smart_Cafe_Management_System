import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api/api_exception.dart';
import '../core/api/smart_cafe_api.dart';
import '../models/order.dart';
import '../models/payment.dart';
import 'app_session.dart';
import 'cart.dart';
import 'table_session.dart';

/// Müşterinin bu oturuştaki siparişleri.
///
/// - Sepetten sipariş: POST /api/orders (UNDER_REVIEW, 5 dk ödeme süresi)
/// - İptal: POST /api/orders/{id}/cancel
/// - Ödeme: POST /api/payments/simulate (402 => tekrar denenebilir)
/// - Canlı takip: GET /api/orders?guestSessionId= birkaç saniyede bir
class OrdersState extends ChangeNotifier {
  OrdersState({
    required SmartCafeApi api,
    required AppSession app,
    required TableSession table,
    required Cart cart,
    this.pollEvery = const Duration(seconds: 4),
  }) : _api = api,
       _app = app,
       _table = table,
       _cart = cart;

  final SmartCafeApi _api;
  final AppSession _app;
  final TableSession _table;
  final Cart _cart;
  final Duration pollEvery;

  List<Order> _orders = const [];
  Timer? _poll;
  bool _placing = false;

  /// Siparişe giren sepet satırları: ödeme onaylanınca yalnızca bunlar
  /// sepetten düşer (bu arada sepete eklenenler kalır).
  final Map<int, List<CartLine>> _orderedLines = {};
  ApiException? _error;

  bool get placing => _placing;
  ApiException? get error => _error;

  /// Bu masadaki bu oturuşa ait siparişler, yeniden eskiye.
  List<Order> get orders {
    final tableId = _table.tableId;
    final since = _table.enteredAt?.subtract(const Duration(minutes: 1));
    return _orders.where((o) {
      if (tableId != null && o.tableId != tableId) return false;
      if (since != null && o.createdAt != null && o.createdAt!.isBefore(since)) {
        return false;
      }
      return true;
    }).toList()..sort(
      (a, b) =>
          (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
    );
  }

  /// Ödeme bekleyen sipariş (backend misafir başına en fazla 1 tane izin verir).
  Order? get awaitingPayment =>
      orders.where((o) => o.status == OrderStatus.underReview).firstOrNull;

  /// Hazırlanan / teslim bekleyen siparişler (sepet bu sırada da açık).
  List<Order> get inProgress => orders
      .where(
        (o) =>
            o.status == OrderStatus.paid ||
            o.status == OrderStatus.preparing ||
            o.status == OrderStatus.ready,
      )
      .toList();

  Order? byId(int id) => _orders.where((o) => o.orderId == id).firstOrNull;

  // ---- Yaşam döngüsü ------------------------------------------------------

  void start() {
    _poll?.cancel();
    _poll = Timer.periodic(pollEvery, (_) => refresh());
    refresh();
  }

  void stop() {
    _poll?.cancel();
    _poll = null;
  }

  void reset() {
    stop();
    _orders = const [];
    _touchedAt.clear();
    _orderedLines.clear();
    _error = null;
    _placing = false;
    notifyListeners();
  }

  /// Yerel değişiklik sayacı: yolda olan yoklama cevabı, istek gittikten
  /// sonra yerelde eklenen/değişen siparişleri (ör. az önce verilen
  /// sipariş) ezmesin diye.
  int _seq = 0;
  final Map<int, int> _touchedAt = {};

  Future<void> refresh() async {
    final guest = _app.guestSessionId;
    if (guest.isEmpty) return;
    final startedAt = _seq;
    try {
      final fromServer = await _api.getGuestOrders(guest);
      final newer = {
        for (final e in _touchedAt.entries)
          if (e.value > startedAt) e.key,
      };
      _orders = [
        ..._orders.where((o) => newer.contains(o.orderId)),
        ...fromServer.where((o) => !newer.contains(o.orderId)),
      ];
      // Bu istekten önceki değişiklikleri sunucu artık içeriyor.
      _touchedAt.removeWhere((_, seq) => seq <= startedAt);
      _error = null;
      notifyListeners();
    } on ApiException catch (e) {
      // Yoklama hatası sessiz: bir sonraki turda tekrar denenir.
      _error = e;
    }
  }

  void _upsert(Order o) {
    _touchedAt[o.orderId] = ++_seq;
    _orders = [o, ..._orders.where((x) => x.orderId != o.orderId)];
    notifyListeners();
  }

  // ---- Sipariş -------------------------------------------------------------

  /// Sepetten sipariş oluşturur. Başarılıysa sepet, ödeme tamamlanana kadar
  /// korunur (süre dolarsa ya da iptal edilirse yeniden denenebilsin).
  Future<Order> placeOrder({String? note}) async {
    final tableId = _table.tableId;
    if (tableId == null) {
      throw ApiException(
        statusCode: 409,
        message: 'You are not seated at a table.',
      );
    }
    if (_cart.isEmpty) {
      throw ApiException(statusCode: 400, message: 'Your cart is empty.');
    }
    _placing = true;
    notifyListeners();
    try {
      final order = await _api.createOrder(
        tableId: tableId,
        guestSessionId: _app.guestSessionId,
        customerNote: note?.trim(),
        items: _cart.lines.map((l) => l.toRequest()).toList(),
      );
      _orderedLines[order.orderId] = _cart.lines;
      _upsert(order);
      return order;
    } finally {
      _placing = false;
      notifyListeners();
    }
  }

  Future<Order> cancel(int orderId) async {
    final o = await _api.cancelOrder(orderId, _app.guestSessionId);
    _upsert(o);
    return o;
  }

  /// 200 => siparişe giren satırlar sepetten düşer, masa sayacı (ilk PAID) hemen yenilenir.
  /// 402 => [ApiException.isPaymentDeclined]; sipariş UNDER_REVIEW kalır.
  Future<PaymentReceipt> pay({
    required Order order,
    required String cardNumber,
    required String expiry,
    required String cvv,
    String? cardHolderName,
  }) async {
    final receipt = await _api.simulatePayment(
      orderId: order.orderId,
      guestSessionId: _app.guestSessionId,
      cardNumber: cardNumber,
      expiry: expiry,
      cvv: cvv,
      cardHolderName: cardHolderName,
    );
    for (final line
        in _orderedLines.remove(order.orderId) ?? const <CartLine>[]) {
      _cart.remove(line);
    }
    unawaited(_table.refresh());
    await refresh();
    return receipt;
  }

  /// Sipariş henüz listede yoksa tekil çek (takip ekranı için).
  Future<Order> load(int orderId) async {
    final o = await _api.getOrder(orderId);
    _upsert(o);
    return o;
  }

  bool _disposed = false;

  /// Yanıtı kapanıştan sonra gelen istekler bildirim göndermesin.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stop();
    super.dispose();
  }
}
