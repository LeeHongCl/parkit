import 'package:geolocator/geolocator.dart';

import '../constants/daegu_bounds.dart';

class LocationResult {
  final double? lat;
  final double? lng;
  final String? errorMessage;

  const LocationResult({this.lat, this.lng, this.errorMessage});

  bool get isSuccess => errorMessage == null && lat != null && lng != null;
}

class LocationService {
  /// 범위 제한 없이 순수 현재 위치만 가져온다. 길찾기 출발지처럼 대구 밖이어도
  /// 유효한 값이 필요한 경우에 쓴다.
  Future<LocationResult> getCurrentPosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return const LocationResult(errorMessage: '위치 서비스가 꺼져 있습니다.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      return const LocationResult(errorMessage: '위치 권한이 필요합니다.');
    }

    final position = await Geolocator.getCurrentPosition();
    return LocationResult(lat: position.latitude, lng: position.longitude);
  }

  /// 홈 화면 "현재 위치로 이동"(검색 중심 이동) 전용. 백엔드가 대구 범위 밖 좌표는
  /// 400으로 거부하므로, 범위 밖이면 이동하지 않고 에러로 안내한다.
  Future<LocationResult> getCurrentDaeguPosition() async {
    final result = await getCurrentPosition();
    if (!result.isSuccess) return result;
    if (!DaeguBounds.contains(result.lat!, result.lng!)) {
      return const LocationResult(errorMessage: '현재 위치가 대구 지역 밖이라 이동하지 않았습니다.');
    }
    return result;
  }
}
