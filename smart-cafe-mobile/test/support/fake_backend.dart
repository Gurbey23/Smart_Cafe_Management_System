import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef FakeHandler = (int, Object?) Function(RequestOptions req);

/// Dio için sahte HTTP adaptörü: gerçek backend olmadan istek/cevap testi.
class FakeBackend implements HttpClientAdapter {
  FakeBackend(this.handler, {this.delay});

  final FakeHandler handler;

  /// Cevap içeriği istek anında hesaplanır, [delay] kadar sonra teslim edilir
  /// (yavaş ağ / yarış durumu denemeleri için).
  final Duration? Function(RequestOptions req)? delay;
  final List<RequestOptions> requests = [];

  Dio dio() => Dio(BaseOptions(baseUrl: 'http://test')..contentType = 'application/json')
    ..httpClientAdapter = this;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) = handler(options);
    final wait = delay?.call(options);
    if (wait != null) await Future<void>.delayed(wait);
    if (status == 0) {
      throw DioException.connectionError(
          requestOptions: options, reason: 'offline');
    }
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> apiError(int status, String message, [Map<String, Object?>? details]) => {
      'timestamp': '2026-12-12T10:00:00Z',
      'status': status,
      'error': 'Error',
      'message': message,
      'path': '/api/x',
      'details': ?details,
    };
