import 'package:flutter/foundation.dart';

import '../core/api/api_exception.dart';
import '../core/api/smart_cafe_api.dart';
import '../core/storage/session_store.dart';
import '../models/auth.dart';

enum AppMode { none, customer, waiter }

/// Uygulamanın hangi modda olduğunu ve kimlik bilgilerini tutar.
class AppSession extends ChangeNotifier {
  AppSession(this._store, {DateTime Function()? clock})
      : _now = clock ?? (() => DateTime.now().toUtc());

  final SessionStore _store;
  final DateTime Function() _now;
  late SmartCafeApi _api;

  AppMode _mode = AppMode.none;
  String? _guestSessionId;
  StaffSession? _staff;

  AppMode get mode => _mode;
  String get guestSessionId => _guestSessionId ?? '';
  StaffSession? get staff => _staff;

  /// ApiClient bu değeri her personel isteğinde okur.
  String? get staffToken => _staff?.accessToken;

  void attachApi(SmartCafeApi api) => _api = api;

  /// Açılışta: misafir kimliği, kayıtlı mod ve geçerli JWT geri yüklenir.
  Future<void> restore() async {
    _guestSessionId = await _store.guestSessionId();
    final staff = await _store.readStaffSession();
    if (staff != null && !staff.isExpired(_now()) && staff.canUseWaiterMode) {
      _staff = staff;
    } else if (staff != null) {
      await _store.clearStaffSession();
    }
    _mode = switch (_store.savedMode) {
      'customer' => AppMode.customer,
      'waiter' when _staff != null => AppMode.waiter,
      _ => AppMode.none,
    };
    notifyListeners();
  }

  Future<void> enterCustomerMode() async {
    _mode = AppMode.customer;
    await _store.saveMode('customer');
    notifyListeners();
  }

  /// Backend girişte farklı bir kimlik döndürürse yereli eşitle.
  Future<void> adoptGuestSessionId(String id) async {
    if (id.isEmpty || id == _guestSessionId) return;
    _guestSessionId = id;
    await _store.saveGuestSessionId(id);
  }

  static const notWaiterMessage =
      'Only waiter accounts can sign in to the mobile app. Managers and '
      'baristas use the web panel.';

  /// POST /api/auth/login. Garson modu yalnızca WAITER rolüne açılır.
  Future<void> loginWaiter(String email, String password) async {
    final s = await _api.login(email, password);
    if (!s.canUseWaiterMode) {
      throw ApiException(
        statusCode: 403,
        message: notWaiterMessage,
      );
    }
    _staff = s;
    _mode = AppMode.waiter;
    await _store.saveStaffSession(s);
    await _store.saveMode('waiter');
    notifyListeners();
  }

  Future<void> logoutWaiter() async {
    _staff = null;
    if (_mode == AppMode.waiter) _mode = AppMode.none;
    await _store.clearStaffSession();
    await _store.saveMode(_mode == AppMode.none ? null : _mode.name);
    notifyListeners();
  }

  /// JWT süresi dolduğunda ya da sunucu 401 döndürdüğünde.
  void handleUnauthorized() {
    if (_staff == null) return;
    logoutWaiter();
  }

  /// Mod seçim ekranına dön (garson oturumu kapatılır, misafir kimliği korunur).
  Future<void> leaveMode() async {
    if (_mode == AppMode.waiter) {
      await logoutWaiter();
      return;
    }
    _mode = AppMode.none;
    await _store.saveMode(null);
    notifyListeners();
  }
}
