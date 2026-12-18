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
///
/// İlk 5 dk dolduğunda masa elle uzatılmadıysa +3 dk kendiliğinden eklenir
/// ve [notices] üzerinden bir kez duyurulur. Uzatılmış süre de bitince
/// ([timeUp]) sipariş ve ödeme kapanır; masa süresi sipariş süresinden
/// önce gelir.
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

  /// Otomatik +3 dk duyurusu gibi, hangi ekranda olunursa olunsun üstten
  /// kayarak gösterilen kısa bildirimler.
  Stream<String> get notices => _notices.stream;
  final _notices = StreamController<String>.broadcast();

  static const autoExtendNotice =
      'Your 5 minutes are up, so 3 extra minutes were added to your table '
      'automatically.';

  int? _tableId;
  DateTime? _enteredAt;
  CafeTable? _table;
  DateTime? _deadline;
  Timer? _poll;
  Timer? _tick;
  bool _extending = false;

  /// Bu son an için otomatik uzatma denendi mi (her son anda bir kez).
  DateTime? _autoTriedFor;
  bool _timeUpSeen = false;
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

  /// Sayacın bittiği an (cihaz saatiyle); sayaç yoksa null.
  DateTime? get deadline => _deadline;

  /// Masanın gerçek son anı: uzatılmadıysa ilk 5 dk'nın sonuna otomatik
  /// eklenecek 3 dk da sayılır.
  DateTime? get finalDeadline {
    final d = _deadline;
    final t = _table;
    if (d == null || t == null) return null;
    return t.sessionExtended ? d : d.add(extensionLength);
  }

  static const extensionLength = Duration(minutes: 3);

  /// Masa süresi (uzatmayla birlikte) bitti: sipariş ve ödeme kapalı.
  /// İlk ödemeden sonra sayaç kalktığı için bu da false olur.
  bool get timeUp {
    final f = finalDeadline;
    return f != null && !_now().isBefore(f);
  }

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
      _apply(await _api.extendTable(id), force: true, manual: true);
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
      // Otomatik uzatma ağ hatasıyla kaldıysa yoklama başına bir kez daha dene.
      if (!t.sessionExtended) _autoTriedFor = null;
    } on ApiException catch (e) {
      if (e.isNotFound) {
        await _end('This table is no longer available.');
        return;
      }
      _lastError = e;
      notifyListeners();
    }
  }

  void _apply(CafeTable t, {bool force = false, bool manual = false}) {
    // Uzatılmamış masa son anına gelmişken (ya da geçmişken) uzatılmış
    // olarak döndüyse bu otomatik uzatmadır (bizim ya da masadaki başka bir
    // misafirin cihazı yaptı). Elle uzatma son andan önce olur, duyurulmaz.
    final before = _table;
    final wasAtLimit =
        !manual &&
        before != null &&
        !before.sessionExtended &&
        _deadline != null &&
        _deadline!.difference(_now()) <= _autoExtendTolerance;
    _table = t;
    if (wasAtLimit &&
        t.sessionExtended &&
        t.sessionExpiresAt != null &&
        !_disposed) {
      _notices.add(autoExtendNotice);
    }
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
    _timeUpSeen = timeUp;
    _startTicking();
    notifyListeners();
  }

  /// Bu misafirin saati masadaki başka bir cihazınkinden biraz geride
  /// olabilir; onun yaptığı otomatik uzatma, bizde son andan birkaç saniye
  /// önce görünebilir.
  static const _autoExtendTolerance = Duration(seconds: 3);

  /// Saniyede iki kez: süre bitti mi? Bittiyse dinleyicilere haber ver
  /// (sipariş/ödeme kapanır) ve masa uzatılmadıysa +3 dk'yı kendisi ekle.
  @visibleForTesting
  Future<void> checkTimeUp() async {
    final t = _table;
    if (t == null || _deadline == null) return;
    final up = timeUp;
    if (up != _timeUpSeen) {
      _timeUpSeen = up;
      notifyListeners();
    }
    final atLimit = phase == TimerPhase.expired;
    if (!atLimit || t.sessionExtended || _autoTriedFor == _deadline) return;
    _autoTriedFor = _deadline;
    try {
      _apply(await _api.extendTable(t.tableId), force: true);
    } on ApiException catch (e) {
      // 409: masadaki başka bir cihaz bizden önce uzattı; güncel hâli çek
      // (duyuru _apply içinde yapılır). Ağ hatasında bir sonraki
      // yoklamadan sonra yeniden denenir.
      if (e.isConflict) await refresh();
    }
  }

  void _startTicking() {
    if (_disposed || _deadline == null || _tableId == null) {
      _tick?.cancel();
      _tick = null;
      return;
    }
    _tick ??= Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => checkTimeUp(),
    );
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
    _tick?.cancel();
    _tick = null;
    _autoTriedFor = null;
    _timeUpSeen = false;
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
    _tick?.cancel();
    _notices.close();
    super.dispose();
  }
}
