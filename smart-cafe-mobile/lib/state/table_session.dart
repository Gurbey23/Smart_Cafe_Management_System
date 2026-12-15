import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api/api_exception.dart';
import '../core/api/smart_cafe_api.dart';
import '../core/storage/session_store.dart';
import '../core/table_timer.dart';
import '../models/table.dart';
import 'app_session.dart';

/// Müşterinin oturduğu masa ve ortak 5 + 3 dk sayacı.
///
/// Sayaç sunucu saatine değil `remainingSeconds`'a göre kurulur; böylece
/// telefon saati yanlış olsa da doğru geri sayar. Masa birkaç saniyede bir
/// yenilenir: başka misafirin +3 dk uzatması, ilk PAID siparişte sayacın
/// kalkması ve garsonun masayı boşaltması buradan yakalanır.
class TableSession extends ChangeNotifier {
  TableSession({
    required SmartCafeApi api,
    required SessionStore store,
    required AppSession app,
    this.pollEvery = const Duration(seconds: 5),
    DateTime Function()? clock,
  }) : _api = api,
       _store = store,
       _app = app,
       _now = clock ?? DateTime.now;

  final SmartCafeApi _api;
  final SessionStore _store;
  final AppSession _app;
  final Duration pollEvery;
  final DateTime Function() _now;

  int? _tableId;
  DateTime? _enteredAt;
  CafeTable? _table;
  DateTime? _deadline;
  Timer? _poll;
  bool _extending = false;
  ApiException? _lastError;
  String? _endReason;

  CafeTable? get table => _table;
  int? get tableId => _tableId;

  /// Bu masaya oturulan an (sunucu saatiyle, UTC).
  DateTime? get enteredAt => _enteredAt;
  bool get extending => _extending;

  /// Son yenileme hatası (ör. sunucuya ulaşılamadı).
  ApiException? get lastError => _lastError;

  /// Sayaç kaldırıldıysa (ilk PAID) null.
  Duration? get remaining => _deadline?.difference(_now());

  TimerPhase get phase => timerPhase(remaining);

  /// Tek seferlik +3 dk: sayaç çalışıyor ve masa henüz uzatılmamışsa.
  bool get canExtend =>
      _table != null && _deadline != null && !_table!.sessionExtended;

  /// Oturum dışarıdan bittiyse (garson masayı boşalttı) bir kez okunur.
  String? takeEndReason() {
    final r = _endReason;
    _endReason = null;
    return r;
  }

  // ---- Giriş ---------------------------------------------------------------

  Future<void> enterWithCode(String code) => _enter(
    () => _api.enterTable(
      fallbackCode: code,
      guestSessionId: _app.guestSessionId,
    ),
  );

  Future<void> enterWithQr(String token) => _enter(
    () => _api.enterTable(qrToken: token, guestSessionId: _app.guestSessionId),
  );

  Future<void> _enter(Future<CafeTable> Function() call) async {
    final t = await call();
    if (t.guestSessionId != null) {
      await _app.adoptGuestSessionId(t.guestSessionId!);
    }
    // Aynı masaya yeniden girmek (QR'ı tekrar okutmak) oturuşu sıfırlamaz.
    final sameSitting =
        _store.savedTableId == t.tableId && _store.savedEnteredAt != null;
    _enteredAt = sameSitting ? _store.savedEnteredAt : _api.clock.now();
    _tableId = t.tableId;
    _lastError = null;
    _apply(t, force: true);
    await _store.saveTableId(t.tableId);
    await _store.saveEnteredAt(_enteredAt);
    await _app.enterCustomerMode();
    _startPolling();
  }

  /// Uygulama açılışında: müşteri modundaysa kayıtlı masaya geri dön.
  Future<void> restore() async {
    final id = _store.savedTableId;
    if (_app.mode != AppMode.customer) return;
    if (id == null) {
      await _app.leaveMode();
      return;
    }
    _tableId = id;
    _enteredAt = _store.savedEnteredAt;
    await refresh();
    if (_tableId != null) _startPolling();
  }

  // ---- Sayaç ---------------------------------------------------------------

  Future<void> extend() async {
    final id = _tableId;
    if (id == null || _extending) return;
    _extending = true;
    notifyListeners();
    try {
      _apply(await _api.extendTable(id), force: true);
    } on ApiException catch (e) {
      // 409: başka misafir uzatmış ya da oturum bitmiş. Güncel durumu çek.
      if (e.isConflict) await refresh();
      rethrow;
    } finally {
      _extending = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    final id = _tableId;
    if (id == null) return;
    try {
      final t = await _api.getTable(id);
      _lastError = null;
      if (t.status != TableStatus.occupied) {
        await _end(
          'Your table session has ended. Scan the table code to start again.',
        );
        return;
      }
      _apply(t);
    } on ApiException catch (e) {
      if (e.isNotFound) {
        await _end('This table is no longer available.');
        return;
      }
      _lastError = e;
      notifyListeners();
    }
  }

  void _apply(CafeTable t, {bool force = false}) {
    _table = t;
    if (t.sessionExpiresAt == null) {
      _deadline = null;
    } else {
      final secs =
          t.remainingSeconds ??
          t.sessionExpiresAt!.difference(_now().toUtc()).inSeconds;
      final next = _now().add(Duration(seconds: secs < 0 ? 0 : secs));
      // Yoklama gecikmesi yüzünden sayacın 1 sn ileri geri zıplamasını önle.
      if (force ||
          _deadline == null ||
          next.difference(_deadline!).abs() > const Duration(seconds: 2)) {
        _deadline = next;
      }
    }
    notifyListeners();
  }

  // ---- Çıkış ---------------------------------------------------------------

  /// Müşteri masadan çıkar; misafir kimliği korunur.
  Future<void> leave() async {
    _stopPolling();
    _clear();
    await _store.saveTableId(null);
    await _store.saveEnteredAt(null);
    await _app.leaveMode();
    notifyListeners();
  }

  Future<void> _end(String reason) async {
    _endReason = reason;
    await leave();
  }

  void _clear() {
    _tableId = null;
    _enteredAt = null;
    _table = null;
    _deadline = null;
    _lastError = null;
  }

  void _startPolling() {
    _stopPolling();
    _poll = Timer.periodic(pollEvery, (_) => refresh());
  }

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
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
    _stopPolling();
    super.dispose();
  }
}
