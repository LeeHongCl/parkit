/// 대구시가 일부 주차장에만 제공하는 실시간 혼잡도(명세 3.8). 없으면 전체가 null이며
/// 오류가 아니라 정상이므로, null이면 혼잡 표시를 아예 하지 않는다.
class RealtimeInfo {
  final String? level; // 여유 | 보통 | 혼잡 | 만차
  final String? status; // 대구시 원문, 예: "보통(점유 70%미만)"
  final int? total;
  final int? remaining;
  final String updatedAt;

  const RealtimeInfo({
    required this.level,
    required this.status,
    required this.total,
    required this.remaining,
    required this.updatedAt,
  });

  static RealtimeInfo? fromJson(dynamic json) {
    if (json == null) return null;
    final map = json as Map<String, dynamic>;
    return RealtimeInfo(
      level: map['level'] as String?,
      status: map['status'] as String?,
      total: map['total'] as int?,
      remaining: map['remaining'] as int?,
      updatedAt: map['updated_at'] as String,
    );
  }
}
