/// 주차장별 전용구역 정보(명세 4번, 2026-11-28 업데이트). 전용구역 데이터가
/// 연결된 주차장(약 194곳)에만 있고, 없으면 zones 자체가 null이다 — "0면"으로
/// 보이면 안 되므로 null이면 항목을 아예 숨긴다. spaces는 보유 면수이며
/// 실시간 잔여가 아니다("~면 남음"으로 표기하면 안 된다).
class ZoneInfo {
  final String type; // 장애인 전용 | 경차전용 | 전기차(친환경차) | 임산부 전용 | 기타 | 화물차전용
  final int spaces;

  const ZoneInfo({required this.type, required this.spaces});

  factory ZoneInfo.fromJson(Map<String, dynamic> json) => ZoneInfo(
        type: json['type'] as String,
        spaces: json['spaces'] as int,
      );
}
