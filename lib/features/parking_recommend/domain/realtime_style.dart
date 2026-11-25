import 'package:flutter/material.dart';

import '../data/models/realtime_info.dart';

/// 혼잡도 배지 하나를 그리는 데 필요한 라벨/색/아이콘을 묶어둔다.
/// result_card, detail_screen, parking_map이 동일한 배지를 쓰도록 여기서만 정의한다.
class RealtimeBadgeStyle {
  final String label;
  final Color color;
  final IconData icon;

  const RealtimeBadgeStyle({required this.label, required this.color, required this.icon});
}

/// realtime이 null이면 전체 주차장의 대다수에 해당하는 정상적인 "정보 없음"이므로
/// (명세 3.8) 배지를 아예 표시하지 않아야 한다 — null을 반환한다.
/// "만차"는 자리가 남아있을 수 있어 "자리 없음"이 아니라 "거의 만차"로 표시한다.
RealtimeBadgeStyle? realtimeBadgeStyle(RealtimeInfo? realtime) {
  final level = realtime?.level;
  if (level == null) return null;
  switch (level) {
    case '여유':
      return const RealtimeBadgeStyle(
        label: '여유',
        color: Colors.green,
        icon: Icons.local_parking,
      );
    case '보통':
      return const RealtimeBadgeStyle(
        label: '보통',
        color: Colors.orange,
        icon: Icons.local_parking,
      );
    case '혼잡':
      return const RealtimeBadgeStyle(
        label: '혼잡',
        color: Colors.deepOrange,
        icon: Icons.warning_amber_rounded,
      );
    case '만차':
      final remaining = realtime?.remaining;
      return RealtimeBadgeStyle(
        label: remaining != null ? '거의 만차 · 잔여 $remaining면' : '거의 만차',
        color: Colors.red,
        icon: Icons.error_outline,
      );
    default:
      return null;
  }
}
