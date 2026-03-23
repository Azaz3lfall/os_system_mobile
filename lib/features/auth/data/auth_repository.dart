import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:os_system_mobile/core/api/dio_client.dart';

class AuthRepository {
  final Dio _dio;
  final FlutterSecureStorage _storage;

  AuthRepository(this._dio, this._storage);

  Future<bool> login(String email, String password) async {
    try {
      final response = await _dio.post('/auth/login', data: {
        'email': email,
        'password': password,
      });

      if (response.statusCode == 200) {
        
        await _storage.write(key: 'user_login', value: email);

        // Extrai manualmente o cookie para contornar problemas do cookie_jar com Host IP
        final cookies = response.headers['set-cookie'];
        if (cookies != null && cookies.isNotEmpty) {
          final sessionCookie = cookies.firstWhere((c) => c.startsWith('connect.sid'), orElse: () => '');
          if (sessionCookie.isNotEmpty) {
            await _storage.write(key: 'session_cookie', value: sessionCookie.split(';').first);
          }
        }
        
        final userResponse = await _dio.get('/gestao/auth/user');
        
        if (userResponse.statusCode == 200) {
          final userId = userResponse.data['user']?['id']?.toString() ?? userResponse.data['id']?.toString();
          if (userId != null) {
            await _storage.write(key: 'user_id', value: userId);
            return true;
          }
        }
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<String?> getUserId() async {
    return await _storage.read(key: 'user_id');
  }

  Future<String?> getUserLogin() async {
    return await _storage.read(key: 'user_login');
  }

  Future<void> logout() async {
    await _storage.delete(key: 'user_id');
    // await _storage.delete(key: 'auth_token');
  }
}

final storageProvider = Provider((ref) => const FlutterSecureStorage());

final authRepositoryProvider = Provider((ref) {
  final dio = ref.watch(dioProvider);
  final storage = ref.watch(storageProvider);
  return AuthRepository(dio, storage);
});

