import 'package:dio/dio.dart';

import '../config.dart';
import '../server_clock.dart';
import 'api_exception.dart';

typedef TokenReader = String? Function();

/// Dio sarmalayıcısı: JWT ekler, hataları [ApiException]'a çevirir.
class ApiClient {
  ApiClient({
    required TokenReader readToken,
    void Function()? onUnauthorized,
    Dio? dio,
    ServerClock? clock,
  }) : clock = clock ?? ServerClock(),
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: AppConfig.apiBaseUrl,
               connectTimeout: const Duration(seconds: 8),
               receiveTimeout: const Duration(seconds: 15),
               contentType: Headers.jsonContentType,
               responseType: ResponseType.json,
             ),
           ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          // Misafir uç noktaları herkese açık; token yalnızca personel isteklerine.
          final token = readToken();
          if (token != null && _isStaffPath(options.path)) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onResponse: (res, handler) {
          this.clock.observeDateHeader(res.headers.value('date'));
          handler.next(res);
        },
        onError: (e, handler) {
          this.clock.observeDateHeader(e.response?.headers.value('date'));
          if (e.response?.statusCode == 401 &&
              _isStaffPath(e.requestOptions.path)) {
            onUnauthorized?.call();
          }
          handler.next(e);
        },
      ),
    );
  }

  final Dio _dio;

  /// Sunucu saati tahmini (ödeme geri sayımı için).
  final ServerClock clock;

  static bool _isStaffPath(String path) =>
      path.startsWith('/api/waiter') ||
      path.startsWith('/api/barista') ||
      path.startsWith('/api/admin');

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => _dio.get(path, queryParameters: query));

  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) => _send(() => _dio.post(path, data: body, queryParameters: query));

  Future<dynamic> patch(String path, {Object? body}) =>
      _send(() => _dio.patch(path, data: body));

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    try {
      final res = await call();
      return res.data;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
