import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

final cookieJarProvider = Provider<PersistCookieJar>((ref) {
  throw UnimplementedError(
    'PersistCookieJar não foi inicializado corretamente',
  );
});

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'http://104.251.211.91:3666',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 60),
      sendTimeout: const Duration(seconds: 60),
      validateStatus: (status) =>
          status != null && status < 500, // Prevenir exceção em 401
    ),
  );

  dio.interceptors.add(LogInterceptor(requestBody: true, responseBody: true));

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        const storage = FlutterSecureStorage();
        final cookie = await storage.read(key: 'session_cookie');
        if (cookie != null) {
          options.headers['cookie'] = cookie;
        }
        return handler.next(options);
      },
    ),
  );

  return dio;
});

// Alias for Fleet Core requests on port 4000
final fleetCoreDioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'http://104.251.211.91:4000',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 60),
      sendTimeout: const Duration(seconds: 60),
      validateStatus: (status) => status != null && status < 500,
    ),
  );

  dio.interceptors.add(LogInterceptor(requestBody: true, responseBody: true));

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        const storage = FlutterSecureStorage();
        final cookie = await storage.read(key: 'session_cookie');
        if (cookie != null) {
          options.headers['cookie'] = cookie;
        }
        return handler.next(options);
      },
    ),
  );

  return dio;
});
