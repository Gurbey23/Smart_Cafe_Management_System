import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../models/auth.dart';

/// Kalıcı oturum bilgileri.
///
/// - Misafir: `guestSessionId` (UUID) SharedPreferences'ta tutulur; uygulama
///   kapanıp açılsa da aynı kalır.
/// - Garson: JWT ve profil flutter_secure_storage'da (Android Keystore) tutulur.
class SessionStore {
  SessionStore(this._prefs, {FlutterSecureStorage? secure})
    : _secure = secure ?? const FlutterSecureStorage();

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  static const _kGuestSessionId = 'guest_session_id';
  static const _kMode = 'app_mode';
  static const _kTableId = 'table_id';
  static const _kEnteredAt = 'table_entered_at';
  static const _kStaffSession = 'staff_session';

  /// Var olan misafir kimliğini döndürür, yoksa üretip kaydeder.
  Future<String> guestSessionId() async {
    final existing = _prefs.getString(_kGuestSessionId);
    if (existing != null && existing.isNotEmpty) return existing;
    final id = const Uuid().v4();
    await _prefs.setString(_kGuestSessionId, id);
    return id;
  }

  /// Backend kendi ürettiği kimliği döndürürse onunla eşitle.
  Future<void> saveGuestSessionId(String id) =>
      _prefs.setString(_kGuestSessionId, id);

  /// Müşterinin oturduğu masa (uygulama yeniden açıldığında geri dönmek için).
  int? get savedTableId => _prefs.getInt(_kTableId);

  Future<void> saveTableId(int? id) async {
    if (id == null) {
      await _prefs.remove(_kTableId);
    } else {
      await _prefs.setInt(_kTableId, id);
    }
  }

  /// Bu masaya oturulan an (UTC). Orders sekmesi yalnızca bu oturuşun
  /// siparişlerini gösterir; aynı misafirin önceki ziyaretleri gizlenir.
  DateTime? get savedEnteredAt {
    final v = _prefs.getString(_kEnteredAt);
    return v == null ? null : DateTime.tryParse(v)?.toUtc();
  }

  Future<void> saveEnteredAt(DateTime? at) async {
    if (at == null) {
      await _prefs.remove(_kEnteredAt);
    } else {
      await _prefs.setString(_kEnteredAt, at.toUtc().toIso8601String());
    }
  }

  String? get savedMode => _prefs.getString(_kMode);

  Future<void> saveMode(String? mode) async {
    if (mode == null) {
      await _prefs.remove(_kMode);
    } else {
      await _prefs.setString(_kMode, mode);
    }
  }

  Future<StaffSession?> readStaffSession() async {
    try {
      final raw = await _secure.read(key: _kStaffSession);
      if (raw == null) return null;
      return StaffSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Bozuk ya da çözülemeyen kayıt: temizle, yeniden giriş istensin.
      await clearStaffSession();
      return null;
    }
  }

  Future<void> saveStaffSession(StaffSession s) =>
      _secure.write(key: _kStaffSession, value: jsonEncode(s.toJson()));

  Future<void> clearStaffSession() => _secure.delete(key: _kStaffSession);
}
