import 'package:dio/dio.dart';

import '../../../core/config/naver_map_client_id.dart';
import '../../../core/constants/daegu_bounds.dart';
import 'models/lat_lng_point.dart';

class GeocodeAddress {
  final String name;
  final LatLngPoint point;

  const GeocodeAddress({required this.name, required this.point});
}

/// 네이버 클라우드플랫폼 Geocoding API(주소/장소명 검색). 지도 SDK 초기화에 쓰는
/// client ID/secret을 그대로 REST API 인증 헤더로 사용한다(같은 NCP 애플리케이션에서
/// Geocoding을 함께 활성화해두면 추가 키 발급 없이 바로 호출 가능).
/// 대구 범위 밖 결과는 걸러낸다 — 백엔드가 그 범위 밖 좌표를 400으로 거부하기 때문.
class NaverGeocodeClient {
  final Dio _dio;

  NaverGeocodeClient({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: 'https://maps.apigw.ntruss.com',
              connectTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 8),
              headers: {
                'x-ncp-apigw-api-key-id': naverMapClientId,
                'x-ncp-apigw-api-key': naverMapClientSecret,
                'Accept': 'application/json',
              },
            ));

  Future<List<GeocodeAddress>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    try {
      final response = await _dio.get(
        '/map-geocode/v2/geocode',
        queryParameters: {'query': trimmed},
      );
      final data = response.data as Map<String, dynamic>;
      final addresses = (data['addresses'] as List?) ?? const [];
      return addresses
          .map((e) => e as Map<String, dynamic>)
          .map(_toAddress)
          .whereType<GeocodeAddress>()
          .toList();
    } on DioException {
      // 주소 검색은 보조 기능이므로 실패해도 조용히 빈 목록을 반환한다.
      return const [];
    }
  }

  GeocodeAddress? _toAddress(Map<String, dynamic> json) {
    final lat = double.tryParse(json['y']?.toString() ?? '');
    final lng = double.tryParse(json['x']?.toString() ?? '');
    if (lat == null || lng == null || !DaeguBounds.contains(lat, lng)) {
      return null;
    }
    final roadAddress = (json['roadAddress'] as String?)?.trim();
    final jibunAddress = (json['jibunAddress'] as String?)?.trim();
    final label = (roadAddress != null && roadAddress.isNotEmpty) ? roadAddress : jibunAddress;
    if (label == null || label.isEmpty) return null;
    return GeocodeAddress(name: label, point: LatLngPoint(lat: lat, lng: lng));
  }
}
