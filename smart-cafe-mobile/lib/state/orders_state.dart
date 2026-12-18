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
    DateTime Function()? clock,
  }) : _api = api,
       _app = app,
       _table = table,
       _cart = cart,
       _now = clock ?? DateTime.now {
    _table.addListener(_onTableChanged);
  }

  final SmartCafeApi _api;
  final AppSession _app;
  final TableSession _table;
  final Cart _cart;
  final Duration pollEvery;
  final DateTime Function() _now;

  /// Geri sayımların kullandığı saat (testte sahte saat).
  DateTime now() => _now();

  /// Masa süresi bitince sipariş verilemez ve ödenemez.
  static const tableTimeUpMessage =
      'Table time is up, so ordering is closed. Please ask your waiter.';

  List<Order> _orders = const [];

  /// UNDER_REVIEW siparişlerin ödeme son anı, cihaz saatiyle.
  final Map<int, DateTime> _deadlines = {};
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
      if (since != null &&
          o.createdAt != null &&
          o.createdAt!.isBefore(since)) {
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

  /// Siparişin ödenebileceği son an: kendi 5 dk'sı ile masa süresinden
  /// hangisi önce biterse. Masa süresi öncelikli: siparişe 2 dk kalmışken
  /// masaya 1 dk kaldıysa 1 dk sonra ödeme kapanır.
  PayLimit? payLimit(int orderId) {
    final own = _deadlines[orderId];
    final table = _table.finalDeadline;
    if (own == null) {
      return table == null ? null : PayLimit(table, byTable: true);
    }
    if (table != null && table.isBefore(own)) {
      return PayLimit(table, byTable: true);
    }
    return PayLimit(own, byTable: false);
  }

  /// Masa süresi bitince ödenemeyecek olan sipariş iptal edilir: ayrılan
  /// stok hemen geri döner, başkası sipariş verebilir.
  final Set<int> _releasing = {};

  void _onTableChanged() {
    if (!_table.timeUp) return;
    final o = awaitingPayment;
    if (o == null || !_releasing.add(o.orderId)) return;
    cancel(o.orderId).then<void>((_) {}, onError: (Object _) => refresh());
  }

  void _track(Order o) {
    if (o.status != OrderStatus.underReview) {
      _deadlines.remove(o.orderId);
      return;
    }
    var secs = o.remainingSeconds;
    if (secs == null && o.expiresAt != null) {
      secs = _api.clock.until(o.expiresAt!).inSeconds;
    }
    if (secs == null) return;
    // Ödeme süresi hiçbir zaman tam pencereden (5 dk) uzun görünmesin.
    if (o.createdAt != null && o.expiresAt != null) {
      final window = o.expiresAt!.difference(o.createdAt!).inSeconds;
      if (window > 0 && secs > window) secs = window;
    }
    final next = _now().add(Duration(seconds: secs < 0 ? 0 : secs));
    final prev = _deadlines[o.orderId];
    // Yoklama gecikmesi yüzünden sayaç 1 sn ileri geri zıplamasın.
    if (prev == null ||
        next.difference(prev).abs() > const Duration(seconds: 2)) {
      _deadlines[o.orderId] = next;
    }
  }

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
    _deadlines.clear();
    _releasing.clear();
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
      final fresh = fromServer.where((o) => !newer.contains(o.orderId));
      fresh.forEach(_track);
      _orders = [..._orders.where((o) => newer.contains(o.orderId)), ...fresh];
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
    _track(o);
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
    // Backend süresi bitmiş masaya da sipariş açıyor; kural burada uygulanır.
    if (_table.timeUp) {
      throw ApiException(statusCode: 409, message: tableTimeUpMessage);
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
    final limit = payLimit(order.orderId);
    if (limit != null && !_now().isBefore(limit.until)) {
      throw ApiException(
        statusCode: 409,
        message: limit.byTable
            ? tableTimeUpMessage
            : 'Order payment window has expired.',
      );
    }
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

  /// Ödeme/iptal 409 döndüyse sunucudaki gerçek durumu uygula. Yoklama
  /// siparişi hâlâ UNDER_REVIEW gösteriyorsa 409 mesajındaki durum
  /// ("Current status: CANCELLED") esas alınır; ekran takılı kalmasın.
  Future<Order?> syncAfterConflict(int orderId, ApiException e) async {
    await refresh();
    final o = byId(orderId);
    if (o == null || o.status != OrderStatus.underReview) return o;
    final m = RegExp(r'Current status:\s*([A-Z_]+)').firstMatch(e.message);
    final status = m == null ? null : OrderStatus.parse(m.group(1));
    if (status == null || status == OrderStatus.unknown) return o;
    final updated = o.withStatus(status);
    _upsert(updated);
    return updated;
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
    _table.removeListener(_onTableChanged);
    stop();
    super.dispose();
  }
}

/// Ödemenin kapanacağı an ve bunu belirleyen süre.
class PayLimit {
  PayLimit(this.until, {required this.byTable});

  /// Cihaz saatiyle.
  final DateTime until;

  /// Masa süresi siparişin kendi süresinden önce bitiyor.
  final bool byTable;
}
