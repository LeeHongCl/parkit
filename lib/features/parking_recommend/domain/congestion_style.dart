import 'package:flutter/material.dart';

/// 혼잡도 단계 색 — realtime_style.dart의 실시간 배지 색과 맞춘다(같은 4단계
/// 어휘: 여유/보통/혼잡/만차).
const _occupancyFull = 90;
const _occupancyBusy = 70;
const _occupancyNormal = 50;

Color congestionColorFor(int occupancy) {
  if (occupancy >= _occupancyFull) return Colors.red;
  if (occupancy >= _occupancyBusy) return Colors.deepOrange;
  if (occupancy >= _occupancyNormal) return Colors.orange;
  return Colors.green;
}

Color congestionColorForLevel(String level) {
  switch (level) {
    case '여유':
      return Colors.green;
    case '보통':
      return Colors.orange;
    case '혼잡':
      return Colors.deepOrange;
    case '만차':
      return Colors.red;
    default:
      return Colors.grey;
  }
}
