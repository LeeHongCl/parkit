import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/config/api_config.dart';
import 'models/me_profile.dart';
import 'models/server_favorite.dart';

/// 로그인 사용자 전용 /me API(명세 외 2026-11-28 업데이트). `Authorization:
/// Bearer {Firebase ID 토큰}` 헤더가 필요하다 — 토큰 캐시/갱신은 FirebaseAuth가
/// 알아서 해주므로 호출 직전에 getIdToken()만 부르면 된다. 로그인 안 된
/// 상태에서는 호출하지 않는다(토큰이 없으므로 401이 날 것).
class MeApiClient {
  final Dio _dio;

  MeApiClient({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: '${resolveApiBase()}/api/v1',
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
            ));

  Future<Options> _authHeaders() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  Future<MeProfile> fetchMe() async {
    final response = await _dio.get('/me', options: await _authHeaders());
    return MeProfile.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> deleteMe() async {
    await _dio.delete('/me', options: await _authHeaders());
  }

  Future<MeProfile> putVehicle(
    int slot, {
    required String kind,
    bool isEv = false,
    String nickname = '',
  }) async {
    final response = await _dio.put(
      '/me/vehicles/$slot',
      data: {'kind': kind, 'is_ev': isEv, 'nickname': nickname},
      options: await _authHeaders(),
    );
    return MeProfile.fromJson(response.data as Map<String, dynamic>);
  }

  Future<MeProfile> deleteVehicle(int slot) async {
    final response = await _dio.delete('/me/vehicles/$slot', options: await _authHeaders());
    return MeProfile.fromJson(response.data as Map<String, dynamic>);
  }

  Future<MeProfile> setActiveVehicle(int slot) async {
    final response = await _dio.put(
      '/me/active-vehicle',
      data: {'slot': slot},
      options: await _authHeaders(),
    );
    return MeProfile.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<ServerFavorite>> fetchFavorites() async {
    final response = await _dio.get('/me/favorites', options: await _authHeaders());
    return (response.data as List)
        .map((e) => ServerFavorite.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> addFavorite(int lotId) async {
    await _dio.put('/me/favorites/$lotId', options: await _authHeaders());
  }

  Future<void> removeFavorite(int lotId) async {
    await _dio.delete('/me/favorites/$lotId', options: await _authHeaders());
  }
}
