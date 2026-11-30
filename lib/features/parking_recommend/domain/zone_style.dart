import 'package:flutter/material.dart';

import '../data/models/zone_info.dart';

/// 전용구역표시(명세 4번). 앱에서는 네 종류만 보여주길 권장한다는 명세에 따라
/// 장애인/경차/전기차/임산부만 다루고, 기타·화물차전용은 숨긴다.
const _shownZoneTypes = {'장애인 전용', '경차전용', '전기차(친환경차)', '임산부 전용'};

class ZoneBadgeStyle {
  final String label;
  final IconData icon;

  const ZoneBadgeStyle({required this.label, required this.icon});
}

ZoneBadgeStyle? zoneBadgeStyle(ZoneInfo zone) {
  if (!_shownZoneTypes.contains(zone.type)) return null;
  final icon = switch (zone.type) {
    '장애인 전용' => Icons.accessible,
    '경차전용' => Icons.directions_car,
    '전기차(친환경차)' => Icons.ev_station,
    '임산부 전용' => Icons.pregnant_woman,
    _ => Icons.local_parking,
  };
  return ZoneBadgeStyle(label: '${zone.type} ${zone.spaces}면', icon: icon);
}

/// null(연결된 전용구역 데이터 없음)이면 빈 리스트 — 배지를 아예 안 보여준다.
List<ZoneBadgeStyle> visibleZoneBadges(List<ZoneInfo>? zones) {
  if (zones == null) return const [];
  return zones.map(zoneBadgeStyle).whereType<ZoneBadgeStyle>().toList();
}
