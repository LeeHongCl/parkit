/// GET /api/v1/parking/{id}/congestion 응답의 forecast(명세 외 2026-12-05 업데이트).
/// 도착 시각이 지금부터 1시간 이상 뒤일 때만 값이 있다.
class CongestionForecast {
  final String at;
  final String level; // 여유 | 보통 | 혼잡 | 만차
  final int occupancy;
  final String basis; // blend | pattern

  const CongestionForecast({
    required this.at,
    required this.level,
    required this.occupancy,
    required this.basis,
  });

  factory CongestionForecast.fromJson(Map<String, dynamic> json) => CongestionForecast(
        at: json['at'] as String,
        level: json['level'] as String,
        occupancy: json['occupancy'] as int,
        basis: json['basis'] as String,
      );
}

/// GET /api/v1/parking/{id}/congestion 응답(명세 외 2026-12-05 업데이트) — 주차장
/// 하나의 시간대별 평균 점유율(평일/주말)과 지금 실시간 값, 도착 시각 예측을 담는다.
class CongestionInfo {
  final int lotId;
  // 0~23시, 24개. 해당 시간 데이터가 없으면 null — 막대를 비워야 한다.
  final List<int?> weekday;
  final List<int?> weekend;
  final int? now;
  final String? nowLevel;
  final double historyDays;
  final CongestionForecast? forecast;

  const CongestionInfo({
    required this.lotId,
    required this.weekday,
    required this.weekend,
    required this.now,
    required this.nowLevel,
    required this.historyDays,
    required this.forecast,
  });

  factory CongestionInfo.fromJson(Map<String, dynamic> json) => CongestionInfo(
        lotId: json['lot_id'] as int,
        weekday: ((json['weekday'] as List?) ?? const [])
            .map((e) => e as int?)
            .toList(),
        weekend: ((json['weekend'] as List?) ?? const [])
            .map((e) => e as int?)
            .toList(),
        now: json['now'] as int?,
        nowLevel: json['now_level'] as String?,
        historyDays: (json['history_days'] as num).toDouble(),
        forecast: json['forecast'] == null
            ? null
            : CongestionForecast.fromJson(json['forecast'] as Map<String, dynamic>),
      );
}
