/// recommend_nl이 문장을 해석한 결과(명세 3.7). 해석 정확도가 100%가 아니므로
/// 사용자가 서버가 이해한 조건을 직접 확인할 수 있도록 화면에 반드시 노출해야 한다.
class InterpretedConditions {
  final String distance; // high | normal | low | none
  final String fee; // high | normal | low | none
  final String ev; // high | normal | low | none
  final int durationMin;
  final int? arriveInMin;
  final int radiusM;
  // 요청에 vehicle/is_ev를 보낸 경우에만 채워진다(2026-11-28 업데이트).
  final String? vehicle; // compact | normal
  final bool? isEv;

  const InterpretedConditions({
    required this.distance,
    required this.fee,
    required this.ev,
    required this.durationMin,
    required this.arriveInMin,
    required this.radiusM,
    required this.vehicle,
    required this.isEv,
  });

  factory InterpretedConditions.fromJson(Map<String, dynamic> json) {
    return InterpretedConditions(
      distance: json['distance'] as String,
      fee: json['fee'] as String,
      ev: json['ev'] as String,
      durationMin: json['duration_min'] as int,
      arriveInMin: json['arrive_in_min'] as int?,
      radiusM: json['radius_m'] as int,
      vehicle: json['vehicle'] as String?,
      isEv: json['is_ev'] as bool?,
    );
  }
}
