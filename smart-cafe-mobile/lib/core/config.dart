import 'package:flutter/foundation.dart';

/// Backend adresi.
///
/// Varsayılan: Android emülatöründe `http://10.0.2.2:8080`, diğer platformlarda
/// `http://localhost:8080`. Gerçek cihazda bilgisayarın yerel IP'si verilir:
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8080`
class AppConfig {
  AppConfig._();

  static const String _fromEnv = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_fromEnv.isNotEmpty) return _stripSlash(_fromEnv);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }

  /// Backend görselleri `/uploads/...` gibi göreli yolla döndürebilir.
  static String? resolveUrl(String? path) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return '$apiBaseUrl${path.startsWith('/') ? '' : '/'}$path';
  }

  static String _stripSlash(String s) =>
      s.endsWith('/') ? s.substring(0, s.length - 1) : s;
}
