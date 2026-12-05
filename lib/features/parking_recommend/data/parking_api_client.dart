import 'package:dio/dio.dart';

import '../../../core/config/api_config.dart';
import 'models/congestion_info.dart';
import 'models/meta_result.dart';
import 'models/recommend_result.dart';
import 'models/road_nearby_result.dart';

/// recommend_nl은 개발자 PC의 LLM이 꺼져 있을 수 있다(503). 이때는 에러로 보여주지 않고
/// 기존 조건 입력으로 안내해야 하므로(명세 3.7) 일반 오류와 구분할 수 있게 별도 타입으로 던진다.
class NlUnavailableException implements Exception {
  final String message;
  NlUnavailableException(this.message);

  @override
  String toString() => message;
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);

  @override
  String toString() => message;
}

/// 명세 3장(API 명세)에 정의된 recommend / road/nearby / meta 3개 엔드포인트만 호출한다.
/// search, health는 앱이 쓰지 않으므로 구현하지 않는다.
class ParkingApiClient {
  final Dio _dio;

  ParkingApiClient({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: '${resolveApiBase()}/api/v1',
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
            ));

  Future<RecommendResult> fetchRecommend({
    required double lat,
    required double lng,
    int radius = 500,
    int durationMin = 120,
    DateTime? arrivalAt,
    double? wDistance,
    double? wFee,
    double? wEv,
    bool includeUnknown = false,
    bool destinationIsBuilding = false,
    int customersRadius = 100,
    bool excludeClosed = true,
    int limit = 10,
    String? vehicle,
    bool? isEv,
  }) async {
    try {
      final response = await _dio.get('/parking/recommend', queryParameters: {
        'lat': lat,
        'lng': lng,
        'radius': radius,
        'duration_min': durationMin,
        if (arrivalAt != null) 'arrival_at': arrivalAt.toUtc().toIso8601String(),
        'w_distance': ?wDistance,
        'w_fee': ?wFee,
        'w_ev': ?wEv,
        'include_unknown': includeUnknown,
        'destination_is_building': destinationIsBuilding,
        'customers_radius': customersRadius,
        'exclude_closed': excludeClosed,
        'limit': limit,
        // 생략하면 서버가 차종을 반영하지 않는다(2026-11-28 업데이트) — null이면 아예 보내지 않는다.
        'vehicle': ?vehicle,
        'is_ev': ?isEv,
      });
      return RecommendResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<RoadNearbyResult> fetchRoadNearby({
    required double lat,
    required double lng,
    int radius = 500,
    int limit = 600,
  }) async {
    try {
      final response = await _dio.get('/road/nearby', queryParameters: {
        'lat': lat,
        'lng': lng,
        'radius': radius,
        'limit': limit,
      });
      return RoadNearbyResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  /// 문장을 서버(LLM)가 해석해 recommend와 같은 형식의 추천 결과를 돌려준다(명세 3.7).
  /// 응답에 10~15초가 걸릴 수 있고, LLM이 꺼져 있으면 503이 온다 — 이때는
  /// [NlUnavailableException]으로 구분해서 던진다.
  Future<RecommendResult> fetchRecommendNl({
    required double lat,
    required double lng,
    required String text,
    String? vehicle,
    bool? isEv,
  }) async {
    try {
      final response = await _dio.post(
        '/parking/recommend_nl',
        data: {
          'lat': lat,
          'lng': lng,
          'text': text,
          'vehicle': ?vehicle,
          'is_ev': ?isEv,
        },
        options: Options(
          sendTimeout: const Duration(seconds: 75),
          receiveTimeout: const Duration(seconds: 75),
        ),
      );
      return RecommendResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.response?.statusCode == 503) {
        final data = e.response?.data;
        final detail = data is Map ? data['detail'] : null;
        throw NlUnavailableException(
          detail?.toString() ?? '문장 해석을 지금 사용할 수 없습니다. 조건을 직접 설정해 주세요.',
        );
      }
      throw _mapError(e);
    }
  }

  /// 주차장 하나의 시간대별 혼잡도(명세 외 2026-12-05 업데이트). 로그인이 필요
  /// 없다. 실시간 제공 주차장 일부에만 있어 404면 null을 돌려준다(그래프를
  /// 통째로 숨겨야 한다는 뜻) — 그 외 오류는 그대로 던진다.
  Future<CongestionInfo?> fetchCongestion({required int lotId, DateTime? arrivalAt}) async {
    try {
      final response = await _dio.get(
        '/parking/$lotId/congestion',
        queryParameters: {
          if (arrivalAt != null) 'arrival_at': arrivalAt.toUtc().toIso8601String(),
        },
      );
      return CongestionInfo.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw _mapError(e);
    }
  }

  Future<MetaResult> fetchMeta() async {
    try {
      final response = await _dio.get('/meta');
      return MetaResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  ApiException _mapError(DioException e) {
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout) {
      return ApiException('서버에 연결할 수 없습니다. (${_dio.options.baseUrl})');
    }
    if (e.type == DioExceptionType.receiveTimeout || e.type == DioExceptionType.sendTimeout) {
      return ApiException('서버 응답이 없습니다. 서버가 켜져 있는지 확인하세요.');
    }
    final statusCode = e.response?.statusCode;
    if (statusCode == 400) {
      final data = e.response?.data;
      final detail = data is Map ? data['detail'] : null;
      return ApiException(detail?.toString() ?? '잘못된 요청입니다.');
    }
    return ApiException('서버 오류 ($statusCode)');
  }
}
