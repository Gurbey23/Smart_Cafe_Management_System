import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api/api_exception.dart';
import '../core/api/smart_cafe_api.dart';
import '../models/order.dart';
import '../models/table.dart';

/// Masada aktif sipariş olup olmadığı (Masayı Boşalt butonu için).
enum ActiveOrderState {
  /// Aktif sipariş yok ya da bilinmiyor: buton açık, 409 gelirse açıklanır.
  none,

  /// READY sipariş var (teslim bekliyor).
  ready,

  /// Aktif sipariş var (sunucudan alan ya da az önceki 409'dan biliniyor).
  active,
}

/// Garson modu: GET /api/tables/map, /api/waiter/alerts,
/// /api/waiter/orders/ready birkaç saniyede bir; PATCH serve ve vacant.
class WaiterState extends ChangeNotifier {
  WaiterState(
    this._api, {
    this.pollEvery = const Duration(seconds: 3),
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final SmartCafeApi _api;
  final Duration pollEvery;
  final DateTime Function() _now;

  /// Backend masanın aktif siparişini bildirmediği için 409 alınan masa bir
  /// süre "aktif siparişli" sayılır (buton pasif kalır).
  static const conflictMemory = Duration(seconds: 45);

  List<CafeTable> _tables = const [];
  List<CafeTable> _alerts = const [];
  List<Order> _ready = const [];
  final Map<int, DateTime> _conflicts = {};
  final Set<int> _dismissed = {};
  final Set<int> _serving = {};
  final Set<int> _vacating = {};
  Timer? _poll;
  bool _loaded = false;
  ApiException? _error;
  bool _disposed = false;

  List<CafeTable> get tables => _tables;
  List<Order> get readyOrders => _ready;
  bool get loaded => _loaded;
  ApiException? get error => _error;

  /// Süresi dolup uyarı düşen ve garsonun kapatmadığı masalar.
  ///
  /// Backend ilk PAID'de sayacı (sessionExpiresAt) siler ama waiterAlertSent
  /// bayrağını bırakır; sonradan ödeme yapılmış masa "ödemesiz" sayılmasın
  /// diye sayacı kalkmış masalar uyarıdan çıkarılır. Uyarı düştükten sonra
  /// süresi otomatik +3 dk ile uzayan masa da süre yeniden bitene kadar
  /// gösterilmez.
  List<CafeTable> get alerts => _alerts
      .where((t) => t.isOverdue && !_dismissed.contains(t.tableId))
      .toList();

  int get occupiedCount => _tables.where((t) => t.status == TableStatus.occupied).length;
  int countOf(TableStatus s) => _tables.where((t) => t.status == s).length;

  bool hasAlert(int tableId) => _alerts.any((t) => t.tableId == tableId && t.isOverdue);
  bool isServing(int orderId) => _serving.contains(orderId);
  bool isVacating(int tableId) => _vacating.contains(tableId);

  List<Order> readyFor(int tableId) => _ready.where((o) => o.tableId == tableId).toList();

  ActiveOrderState activeOrderOf(CafeTable t) {
    if (t.status == TableStatus.vacant) return ActiveOrderState.none;
    if (readyFor(t.tableId).isNotEmpty) return ActiveOrderState.ready;
    if (t.hasActiveOrder == true) return ActiveOrderState.active;
    final at = _conflicts[t.tableId];
    if (at != null && _now().difference(at) < conflictMemory) return ActiveOrderState.active;
    return ActiveOrderState.none;
  }

  /// Masayı Boşalt yalnızca dolu masada ve bilinen aktif sipariş yokken açık.
  bool canVacate(CafeTable t) =>
      t.status == TableStatus.occupied && activeOrderOf(t) == ActiveOrderState.none;

  CafeTable? tableById(int id) => _tables.where((t) => t.tableId == id).firstOrNull;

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
    _tables = const [];
    _alerts = const [];
    _ready = const [];
    _conflicts.clear();
    _dismissed.clear();
    _loaded = false;
    _error = null;
    notifyListeners();
  }

  Future<void> refresh() async {
    try {
      final results = await Future.wait([
        _api.getTableMap(),
        _api.getWaiterAlerts(),
        _api.getReadyOrders(),
      ]);
      _tables = results[0] as List<CafeTable>;
      _alerts = results[1] as List<CafeTable>;
      _ready = results[2] as List<Order>;
      // Boşalan masanın kapatılmış uyarısı ve 409 hafızası sıfırlansın.
      final vacant = _tables.where((t) => t.status == TableStatus.vacant).map((t) => t.tableId).toSet();
      _dismissed.removeWhere(vacant.contains);
      _conflicts.removeWhere((id, _) => vacant.contains(id));
      _loaded = true;
      _error = null;
    } on ApiException catch (e) {
      _error = e;
    }
    notifyListeners();
  }

  void dismissAlert(int tableId) {
    _dismissed.add(tableId);
    notifyListeners();
  }

  // ---- İşlemler -----------------------------------------------------------

  /// READY -> SERVED
  Future<void> serve(int orderId) async {
    if (!_serving.add(orderId)) return;
    notifyListeners();
    try {
      await _api.serveOrder(orderId);
      _ready = _ready.where((o) => o.orderId != orderId).toList();
    } finally {
      _serving.remove(orderId);
      notifyListeners();
    }
    unawaited(refresh());
  }

  /// PATCH vacant. 409 => masada aktif sipariş var; masa bir süre pasif kalır
  /// ve hata çağırana iletilir (açıklayıcı uyarı için).
  Future<void> vacate(int tableId) async {
    if (!_vacating.add(tableId)) return;
    notifyListeners();
    try {
      final t = await _api.markTableVacant(tableId);
      _tables = [for (final x in _tables) x.tableId == tableId ? t : x];
      _alerts = _alerts.where((a) => a.tableId != tableId).toList();
      _dismissed.remove(tableId);
      _conflicts.remove(tableId);
    } on ApiException catch (e) {
      if (e.isConflict) _conflicts[tableId] = _now();
      rethrow;
    } finally {
      _vacating.remove(tableId);
      notifyListeners();
    }
    unawaited(refresh());
  }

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
