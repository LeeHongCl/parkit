import 'dart:math' as math;

import '../data/models/lat_lng_point.dart';
import '../data/models/road_nearby_result.dart';

/// 노상주차 개별 지점(RoadSpot)을 하나의 탭 가능한 블록으로 묶은 것(명세 외 추가 기능).
/// road_name이 있는 지점은 도로명으로 묶고, 없는 지점만 거리 기준으로 보조 클러스터링한다.
class RoadBlock {
  final String name;
  final LatLngPoint center;
  final List<RoadSpot> spots;

  const RoadBlock({required this.name, required this.center, required this.spots});

  int get count => spots.length;
}

const _unnamedClusterRadiusMeters = 30.0;

List<RoadBlock> groupRoadSpots(List<RoadSpot> spots) {
  final byRoadName = <String, List<RoadSpot>>{};
  final unnamed = <RoadSpot>[];
  for (final spot in spots) {
    final name = spot.roadName;
    if (name == null || name.isEmpty) {
      unnamed.add(spot);
    } else {
      byRoadName.putIfAbsent(name, () => []).add(spot);
    }
  }

  final blocks = [
    for (final entry in byRoadName.entries)
      RoadBlock(name: '${entry.key} 노상주차', center: _centroid(entry.value), spots: entry.value),
  ];
  blocks.addAll(_clusterUnnamed(unnamed));
  return blocks;
}

List<RoadBlock> _clusterUnnamed(List<RoadSpot> spots) {
  final remaining = [...spots];
  final clusters = <List<RoadSpot>>[];
  while (remaining.isNotEmpty) {
    final seed = remaining.removeAt(0);
    final cluster = [seed];
    remaining.removeWhere((spot) {
      if (_distanceMeters(seed, spot) <= _unnamedClusterRadiusMeters) {
        cluster.add(spot);
        return true;
      }
      return false;
    });
    clusters.add(cluster);
  }

  var index = 1;
  return [
    for (final cluster in clusters)
      RoadBlock(name: '노상주차 ${index++}', center: _centroid(cluster), spots: cluster),
  ];
}

LatLngPoint _centroid(List<RoadSpot> spots) {
  final lat = spots.map((s) => s.lat).reduce((a, b) => a + b) / spots.length;
  final lng = spots.map((s) => s.lng).reduce((a, b) => a + b) / spots.length;
  return LatLngPoint(lat: lat, lng: lng);
}

double _distanceMeters(RoadSpot a, RoadSpot b) {
  const earthRadiusM = 6371000.0;
  final dLat = _deg2rad(b.lat - a.lat);
  final dLng = _deg2rad(b.lng - a.lng);
  final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_deg2rad(a.lat)) * math.cos(_deg2rad(b.lat)) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return earthRadiusM * 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
}

double _deg2rad(double deg) => deg * (math.pi / 180);
