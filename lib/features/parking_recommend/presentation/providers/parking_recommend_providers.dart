import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/shared_preferences_provider.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/me_api_client.dart';
import '../../data/models/congestion_info.dart';
import '../../data/models/lat_lng_point.dart';
import '../../data/models/meta_result.dart';
import '../../data/models/recommend_result.dart';
import '../../data/models/road_nearby_result.dart';
import '../../data/parking_api_client.dart';
import '../../domain/recommend_weights.dart';
import '../../domain/road_block.dart';
import 'settings_providers.dart';

export '../../domain/recommend_weights.dart';

final parkingApiClientProvider = Provider<ParkingApiClient>((ref) => ParkingApiClient());
final meApiClientProvider = Provider<MeApiClient>((ref) => MeApiClient());

// --- 검색 중심 좌표 (지도 탭 / 빠른 이동 / 현재 위치로 갱신) ---
class SearchCenterNotifier extends Notifier<LatLngPoint> {
  @override
  LatLngPoint build() => const LatLngPoint(lat: 35.8714, lng: 128.6014); // 대구시청 기본값

  void set(LatLngPoint point) => state = point;
}

final searchCenterProvider = NotifierProvider<SearchCenterNotifier, LatLngPoint>(
  SearchCenterNotifier.new,
);

// --- 검색 반경(100~2000m), 지도의 반경 원 + road/nearby 오버레이에도 즉시 반영 ---
class RadiusMetersNotifier extends Notifier<int> {
  @override
  int build() => 500;

  void set(int value) => state = value.clamp(100, 2000);
}

final radiusMetersProvider = NotifierProvider<RadiusMetersNotifier, int>(
  RadiusMetersNotifier.new,
);

// --- 예상 주차 시간(분, 10~2880) ---
class DurationMinutesNotifier extends Notifier<int> {
  @override
  int build() => 120;

  void set(int value) => state = value.clamp(10, 2880);
}

final durationMinutesProvider = NotifierProvider<DurationMinutesNotifier, int>(
  DurationMinutesNotifier.new,
);

// --- 도착 예정 시각 (null = 지금) ---
class ArrivalAtNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void set(DateTime? value) => state = value;
}

final arrivalAtProvider = NotifierProvider<ArrivalAtNotifier, DateTime?>(
  ArrivalAtNotifier.new,
);

// --- 요금/거리/전기차 중요도 (서버가 비율로 정규화하므로 절대값 자체는 중요치 않음) ---
// 초기값은 설정 탭에서 저장한 기본 중요도를 사용한다.
class WeightsNotifier extends Notifier<RecommendWeights> {
  @override
  RecommendWeights build() => ref.read(defaultWeightsProvider);

  void setFee(double value) => state = state.copyWith(fee: value);
  void setDistance(double value) => state = state.copyWith(distance: value);
  void setEv(double value) => state = state.copyWith(ev: value);
}

final weightsProvider = NotifierProvider<WeightsNotifier, RecommendWeights>(
  WeightsNotifier.new,
);

// --- 내 차 정보(차종/전기차 여부, 2026-11-28 업데이트) — 기기에 저장해두고
// 로그인 없이도 추천 요청에 바로 반영한다(명세 9번). vehicle=null이면 생략.
class MyVehicle {
  final String? vehicle; // null | compact | normal
  final bool isEv;

  const MyVehicle({required this.vehicle, required this.isEv});
}

class MyVehicleNotifier extends Notifier<MyVehicle> {
  static const _vehicleKey = 'my_vehicle_type';
  static const _isEvKey = 'my_vehicle_is_ev';
  // 서버는 슬롯 2개(차고)를 지원하지만 앱은 "내 차 1대" 개념만 쓰므로
  // 항상 슬롯 1에 싣고 활성 슬롯으로 지정한다.
  static const _serverSlot = 1;

  @override
  MyVehicle build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    // 로그인 직후(로그아웃→로그인 전환) 서버에 저장된 차량 정보를 가져와
    // 반영한다. 로그인된 채로 앱을 새로 켤 때도 첫 스트림 값이 바로
    // 로그인 상태이므로 여기서 같이 처리된다.
    ref.listen(authStateProvider, (previous, next) {
      if (previous?.value == null && next.value != null) {
        _syncOnLogin();
      }
    });
    return MyVehicle(
      vehicle: prefs.getString(_vehicleKey),
      isEv: prefs.getBool(_isEvKey) ?? false,
    );
  }

  Future<void> setVehicle(String? vehicle) async {
    state = MyVehicle(vehicle: vehicle, isEv: state.isEv);
    await _persistLocal();
    await _pushToServerIfPossible();
  }

  Future<void> setIsEv(bool value) async {
    state = MyVehicle(vehicle: state.vehicle, isEv: value);
    await _persistLocal();
    await _pushToServerIfPossible();
  }

  Future<void> _persistLocal() async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (state.vehicle == null) {
      await prefs.remove(_vehicleKey);
    } else {
      await prefs.setString(_vehicleKey, state.vehicle!);
    }
    await prefs.setBool(_isEvKey, state.isEv);
  }

  // 차종을 선택 안 한 상태(vehicle == null)는 서버 VehicleIn의 kind가
  // 필수라 표현할 수 없다 — 그럴 땐 서버 슬롯을 지워 로컬과 맞춘다.
  Future<void> _pushToServerIfPossible() async {
    if (ref.read(authStateProvider).value == null) return;
    final client = ref.read(meApiClientProvider);
    try {
      if (state.vehicle != null) {
        await client.putVehicle(_serverSlot, kind: state.vehicle!, isEv: state.isEv);
        await client.setActiveVehicle(_serverSlot);
      } else {
        await client.deleteVehicle(_serverSlot);
      }
    } catch (_) {
      // 동기화 실패는 조용히 무시 — 로컬 상태가 기준이고, 다음 변경 때 다시 시도된다.
    }
  }

  /// 서버 데이터 삭제(설정 화면)와 함께 로컬 차량 정보도 비울 때 쓴다 —
  /// 서버는 이미 지워졌다고 가정하고 서버에는 다시 요청하지 않는다.
  Future<void> clearLocal() async {
    state = const MyVehicle(vehicle: null, isEv: false);
    await _persistLocal();
  }

  Future<void> _syncOnLogin() async {
    try {
      final me = await ref.read(meApiClientProvider).fetchMe();
      final activeSlot = me.activeSlot ?? _serverSlot;
      final serverVehicle = me.vehicles.where((v) => v.slot == activeSlot).firstOrNull ??
          (me.vehicles.isNotEmpty ? me.vehicles.first : null);
      if (serverVehicle != null) {
        state = MyVehicle(vehicle: serverVehicle.kind, isEv: serverVehicle.isEv);
        await _persistLocal();
      } else if (state.vehicle != null) {
        // 서버엔 없고 로컬에만 있던 선택 — 서버로 올려준다.
        await _pushToServerIfPossible();
      }
    } catch (_) {
      // 동기화 실패는 조용히 무시 — 로그인 자체는 이미 끝난 상태.
    }
  }
}

final myVehicleProvider = NotifierProvider<MyVehicleNotifier, MyVehicle>(
  MyVehicleNotifier.new,
);

// --- "추천 받기" 버튼을 눌렀을 때만 실제 요청 파라미터로 확정(스냅샷) ---
class RecommendParams {
  final LatLngPoint center;
  final int radius;
  final int durationMinutes;
  final DateTime? arrivalAt;
  final RecommendWeights weights;
  final String? vehicle;
  final bool isEv;

  const RecommendParams({
    required this.center,
    required this.radius,
    required this.durationMinutes,
    required this.arrivalAt,
    required this.weights,
    required this.vehicle,
    required this.isEv,
  });

  @override
  bool operator ==(Object other) =>
      other is RecommendParams &&
      other.center == center &&
      other.radius == radius &&
      other.durationMinutes == durationMinutes &&
      other.arrivalAt == arrivalAt &&
      other.weights == weights &&
      other.vehicle == vehicle &&
      other.isEv == isEv;

  @override
  int get hashCode =>
      Object.hash(center, radius, durationMinutes, arrivalAt, weights, vehicle, isEv);
}

class RecommendParamsNotifier extends Notifier<RecommendParams> {
  @override
  RecommendParams build() => _snapshot();

  RecommendParams _snapshot() {
    final myVehicle = ref.read(myVehicleProvider);
    return RecommendParams(
      center: ref.read(searchCenterProvider),
      radius: ref.read(radiusMetersProvider),
      durationMinutes: ref.read(durationMinutesProvider),
      arrivalAt: ref.read(arrivalAtProvider),
      weights: ref.read(weightsProvider),
      vehicle: myVehicle.vehicle,
      isEv: myVehicle.isEv,
    );
  }

  void submit() => state = _snapshot();
}

final recommendParamsProvider = NotifierProvider<RecommendParamsNotifier, RecommendParams>(
  RecommendParamsNotifier.new,
);

// retry: null로 고정 — 명세 4.5의 에러 처리 규칙은 실패 시 즉시 에러 문구를 보여주고
// 사용자가 "다시 시도" 버튼을 눌러야 재요청하는 방식이다. Riverpod 3.x의 기본 자동
// 재시도(지수 백오프로 계속 재요청)를 켜두면 에러 문구 대신 로딩 상태가 계속 보이게 된다.
final recommendResultProvider = FutureProvider<RecommendResult>((ref) async {
  final params = ref.watch(recommendParamsProvider);
  final client = ref.watch(parkingApiClientProvider);
  return client.fetchRecommend(
    lat: params.center.lat,
    lng: params.center.lng,
    radius: params.radius,
    durationMin: params.durationMinutes,
    arrivalAt: params.arrivalAt,
    wFee: params.weights.fee,
    wDistance: params.weights.distance,
    wEv: params.weights.ev,
    vehicle: params.vehicle,
    isEv: params.isEv ? true : null,
  );
}, retry: (retryCount, error) => null);

// --- 노상주차/단속카메라 오버레이 — 칩 토글 시 즉시 현재 지도 중심 기준으로 조회 ---
class RoadOverlayEnabledNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

final roadOverlayEnabledProvider = NotifierProvider<RoadOverlayEnabledNotifier, bool>(
  RoadOverlayEnabledNotifier.new,
);

final roadNearbyResultProvider = FutureProvider<RoadNearbyResult?>((ref) async {
  final enabled = ref.watch(roadOverlayEnabledProvider);
  if (!enabled) return null;
  final center = ref.watch(searchCenterProvider);
  final radius = ref.watch(radiusMetersProvider);
  final client = ref.watch(parkingApiClientProvider);
  try {
    return await client.fetchRoadNearby(lat: center.lat, lng: center.lng, radius: radius);
  } catch (_) {
    // 명세 4.5: road/nearby 실패는 오류를 띄우지 않고 표시만 건너뛴다.
    return null;
  }
}, retry: (retryCount, error) => null);

// --- 데이터 기준일(meta) — 실패해도 조용히 건너뜀 ---
final metaResultProvider = FutureProvider<MetaResult?>((ref) async {
  final client = ref.watch(parkingApiClientProvider);
  try {
    return await client.fetchMeta();
  } catch (_) {
    return null;
  }
}, retry: (retryCount, error) => null);

// --- 주차장 하나의 시간대별 혼잡도(명세 외 2026-12-05 업데이트) ---
// 홈에서 고른 도착 예정 시각(arrivalAtProvider)을 그대로 반영하고, 그 값이
// 바뀌면 자동으로 다시 불러온다. 404를 포함해 어떤 실패든 null로 돌려서
// "혼잡도 정보 없음"으로 조용히 숨겨지게 한다(이 기능 자체가 보조 정보).
final congestionProvider = FutureProvider.family<CongestionInfo?, int>((ref, lotId) async {
  final arrivalAt = ref.watch(arrivalAtProvider);
  final client = ref.watch(parkingApiClientProvider);
  try {
    return await client.fetchCongestion(lotId: lotId, arrivalAt: arrivalAt);
  } catch (_) {
    return null;
  }
});

// --- 지도 마커 ↔ 결과 카드 선택 동기화 ---
class SelectedResultIdNotifier extends Notifier<int?> {
  @override
  int? build() => null;

  void select(int? id) => state = id;
}

final selectedResultIdProvider = NotifierProvider<SelectedResultIdNotifier, int?>(
  SelectedResultIdNotifier.new,
);

// --- 지도에서 탭한 노상주차 블록(명세 외 추가 기능: 길찾기 연결용) ---
class SelectedRoadBlockNotifier extends Notifier<RoadBlock?> {
  @override
  RoadBlock? build() => null;

  void select(RoadBlock? block) => state = block;
}

final selectedRoadBlockProvider = NotifierProvider<SelectedRoadBlockNotifier, RoadBlock?>(
  SelectedRoadBlockNotifier.new,
);
