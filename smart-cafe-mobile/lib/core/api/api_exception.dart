import 'package:dio/dio.dart';

/// Backend'in ApiError gövdesi: {timestamp, status, error, message, path, details}
class ApiException implements Exception {
  ApiException({
    required this.statusCode,
    required this.message,
    this.details = const {},
  });

  /// HTTP durum kodu; bağlantı kurulamadıysa 0.
  final int statusCode;
  final String message;
  final Map<String, dynamic> details;

  bool get isNetwork => statusCode == 0;
  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;

  /// Sipariş verilirken ürün stokta kalmadı (409, "Item is out of stock or
  /// unavailable: Cheese Toastie"). Başka misafir son adetleri almış olabilir.
  bool get isOutOfStock =>
      isConflict && message.toLowerCase().contains('out of stock');

  /// Stokta kalmayan ürünün adı (mesajın ":" sonrası).
  String? get outOfStockItem {
    if (!isOutOfStock) return null;
    final i = message.lastIndexOf(':');
    final name = i < 0 ? '' : message.substring(i + 1).trim();
    return name.isEmpty ? null : name;
  }

  /// Ödeme reddi (POST /api/payments/simulate): tekrar denenebilir.
  bool get isPaymentDeclined => statusCode == 402;

  /// 400 doğrulama hatalarında alan -> mesaj.
  Map<String, String> get fieldErrors => {
        for (final e in details.entries)
          if (e.value is String) e.key: e.value as String,
      };

  factory ApiException.fromDio(DioException e) {
    final res = e.response;
    if (res == null) {
      return ApiException(
        statusCode: 0,
        message: switch (e.type) {
          DioExceptionType.connectionTimeout ||
          DioExceptionType.receiveTimeout ||
          DioExceptionType.sendTimeout =>
            'The server took too long to respond.',
          _ => 'Cannot reach the server. Check your connection.',
        },
      );
    }
    final data = res.data;
    String? message;
    Map<String, dynamic> details = const {};
    if (data is Map) {
      message = data['message'] as String?;
      final d = data['details'];
      if (d is Map) details = d.cast<String, dynamic>();
    }
    return ApiException(
      statusCode: res.statusCode ?? 0,
      message: (message == null || message.isEmpty)
          ? 'Request failed (${res.statusCode}).'
          : message,
      details: details,
    );
  }

  @override
  String toString() => 'ApiException($statusCode): $message';
}
