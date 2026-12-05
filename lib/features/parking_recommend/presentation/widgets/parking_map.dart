import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_naver_map/flutter_naver_map.dart';

import '../../data/models/lat_lng_point.dart';
import '../../data/models/recommend_item.dart';
import '../../data/models/road_nearby_result.dart';
import '../../domain/realtime_style.dart';
import '../../domain/road_block.dart';

/// 지도 패키지(flutter_naver_map)에 의존하는 코드는 이 파일에만 둔다.
/// 다른 화면/위젯은 이 위젯을 통해서만 지도 기능을 사용한다.
class ParkingMap extends StatefulWidget {
  final LatLngPoint center;
  final int radiusMeters;
  final List<RecommendItem> items;
  final int? selectedId;
  final RoadNearbyResult? roadResult;
  final double height;
  final ValueChanged<LatLngPoint> onTapMap;
  final ValueChanged<int> onSelectItem;
  // 노상주차 블록(명세 외 추가 기능)을 탭했을 때 길찾기 카드를 보여주기 위한 콜백.
  // roadResult를 안 쓰는 화면(상세/챗봇 미니맵)에서는 생략 가능하다.
  final ValueChanged<RoadBlock>? onSelectRoadBlock;

  const ParkingMap({
    super.key,
    required this.center,
    required this.radiusMeters,
    required this.items,
    required this.selectedId,
    required this.roadResult,
    required this.height,
    required this.onTapMap,
    required this.onSelectItem,
    this.onSelectRoadBlock,
  });

  @override
  State<ParkingMap> createState() => _ParkingMapState();
}

class _ParkingMapState extends State<ParkingMap> {
  NaverMapController? _controller;
  bool _isSyncing = false;
  bool _pendingResync = false;

  @override
  void didUpdateWidget(covariant ParkingMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items != widget.items ||
        oldWidget.selectedId != widget.selectedId ||
        oldWidget.roadResult != widget.roadResult ||
        oldWidget.center != widget.center ||
        oldWidget.radiusMeters != widget.radiusMeters) {
      _syncOverlays();
    }
    if (oldWidget.selectedId != widget.selectedId && widget.selectedId != null) {
      _animateToSelected();
    } else if (oldWidget.center != widget.center) {
      // 검색 중심(현재 위치 이동, 지점 검색 등으로 바뀐 경우)이 바뀌면
      // 지도를 그 위치로 이동시켜 보이게 한다.
      _animateToCenter();
    }
  }

  Future<void> _syncOverlays() async {
    final controller = _controller;
    if (controller == null) return;

    if (_isSyncing) {
      _pendingResync = true;
      return;
    }
    _isSyncing = true;

    final overlays = <NAddableOverlay>{
      NCircleOverlay(
        id: 'search-radius',
        center: NLatLng(widget.center.lat, widget.center.lng),
        radius: widget.radiusMeters.toDouble(),
        color: Colors.blueAccent.withValues(alpha: 0.08),
        outlineColor: Colors.blueAccent,
        outlineWidth: 1,
      ),
      NMarker(
        id: 'search-center',
        position: NLatLng(widget.center.lat, widget.center.lng),
        iconTintColor: Colors.blue,
        caption: const NOverlayCaption(text: '검색 중심'),
      ),
    };

    for (final item in widget.items) {
      final selected = widget.selectedId == item.id;
      final color = item.rank == 1 ? Colors.green : Colors.red;
      final icon = await _numberedMarkerIcon(rank: item.rank, color: color, selected: selected);
      final realtimeStyle = realtimeBadgeStyle(item.realtime);
      final marker = NMarker(
        id: 'parking-${item.id}',
        position: NLatLng(item.location.lat, item.location.lng),
        icon: icon,
        caption: NOverlayCaption(text: item.name),
        // realtime이 없는 주차장은 배지를 아예 안 보여줘야 하므로(명세 3.8) subCaption을 생략한다.
        subCaption: realtimeStyle == null
            ? null
            : NOverlayCaption(text: realtimeStyle.label, color: realtimeStyle.color),
      );
      marker.setOnTapListener((_) => widget.onSelectItem(item.id));
      overlays.add(marker);
    }

    final roadResult = widget.roadResult;
    if (roadResult != null) {
      final cameraIcon = await _cameraMarkerIcon();
      for (var i = 0; i < roadResult.cameras.length; i++) {
        final camera = roadResult.cameras[i];
        overlays.add(NMarker(
          id: 'camera-$i',
          position: NLatLng(camera.lat, camera.lng),
          icon: cameraIcon,
          caption: NOverlayCaption(text: camera.place ?? camera.roadName ?? '단속카메라'),
        ));
      }
      for (var i = 0; i < roadResult.spots.length; i++) {
        final spot = roadResult.spots[i];
        overlays.add(NCircleOverlay(
          id: 'spot-$i',
          center: NLatLng(spot.lat, spot.lng),
          radius: 10,
          color: Colors.orange.withValues(alpha: 0.6),
          outlineWidth: 0,
        ));
      }

      final onSelectRoadBlock = widget.onSelectRoadBlock;
      if (onSelectRoadBlock != null) {
        final blocks = groupRoadSpots(roadResult.spots);
        for (var i = 0; i < blocks.length; i++) {
          final block = blocks[i];
          final icon = await _roadBlockMarkerIcon(count: block.count);
          final marker = NMarker(
            id: 'road-block-$i',
            position: NLatLng(block.center.lat, block.center.lng),
            icon: icon,
            caption: NOverlayCaption(text: block.name),
          );
          marker.setOnTapListener((_) => onSelectRoadBlock(block));
          overlays.add(marker);
        }
      }
    }

    if (!mounted) {
      _isSyncing = false;
      return;
    }

    await controller.clearOverlays();
    await controller.addOverlayAll(overlays);

    _isSyncing = false;
    if (_pendingResync) {
      _pendingResync = false;
      await _syncOverlays();
    }
  }

  Future<void> _animateToSelected() async {
    final controller = _controller;
    if (controller == null) return;
    final item = widget.items.where((e) => e.id == widget.selectedId).firstOrNull;
    if (item == null) return;
    await controller.updateCamera(
      NCameraUpdate.scrollAndZoomTo(target: NLatLng(item.location.lat, item.location.lng)),
    );
  }

  Future<void> _animateToCenter() async {
    final controller = _controller;
    if (controller == null) return;
    await controller.updateCamera(
      NCameraUpdate.scrollAndZoomTo(target: NLatLng(widget.center.lat, widget.center.lng)),
    );
  }

  Future<NOverlayImage> _numberedMarkerIcon({
    required int rank,
    required Color color,
    required bool selected,
  }) async {
    final size = selected ? 64.0 : 52.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, size, size));
    final center = Offset(size / 2, size / 2);
    final radius = size / 2 - (selected ? 4 : 2);

    canvas.drawCircle(center, radius, Paint()..color = color);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 4 : 2,
    );

    final textPainter = TextPainter(
      text: TextSpan(
        text: '$rank',
        style: TextStyle(
          color: Colors.white,
          fontSize: selected ? 22 : 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2, center.dy - textPainter.height / 2),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();
    return NOverlayImage.fromByteArray(bytes, cacheKey: 'rank-$rank-$selected');
  }

  // 주차장 순위 마커(녹/빨)와 구분되도록 주황색에 지점 수를 넣은 노상주차 블록 마커.
  Future<NOverlayImage> _roadBlockMarkerIcon({required int count}) async {
    const size = 44.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, size, size));
    final center = const Offset(size / 2, size / 2);
    const radius = size / 2 - 2;

    canvas.drawCircle(center, radius, Paint()..color = Colors.orange);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    final textPainter = TextPainter(
      text: TextSpan(
        text: '$count',
        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2, center.dy - textPainter.height / 2),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();
    return NOverlayImage.fromByteArray(bytes, cacheKey: 'road-block-$count');
  }

  // 단속카메라 마커. iconTintColor로 기본 마커 아이콘을 틴트하면 네이버 지도
  // 네이티브 렌더링에서 색이 옅게(크림색에 가깝게) 나와 현재 위치(파란 핀)와
  // 구분이 잘 안 되는 문제가 있어, 다른 커스텀 마커들처럼 직접 그려서 확실한
  // 진한 핑크색 원 + 카메라 아이콘으로 표시한다.
  Future<NOverlayImage> _cameraMarkerIcon() async {
    const size = 40.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, size, size));
    const center = Offset(size / 2, size / 2);
    const radius = size / 2 - 2;

    canvas.drawCircle(center, radius, Paint()..color = Colors.pinkAccent.shade700);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    final textPainter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(Icons.videocam.codePoint),
        style: TextStyle(
          fontFamily: Icons.videocam.fontFamily,
          package: Icons.videocam.fontPackage,
          fontSize: 20,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2, center.dy - textPainter.height / 2),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();
    return NOverlayImage.fromByteArray(bytes, cacheKey: 'camera-marker');
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: NaverMap(
        options: NaverMapViewOptions(
          initialCameraPosition: NCameraPosition(
            target: NLatLng(widget.center.lat, widget.center.lng),
            zoom: 14,
          ),
        ),
        onMapReady: (controller) {
          _controller = controller;
          _syncOverlays();
        },
        onMapTapped: (point, latLng) =>
            widget.onTapMap(LatLngPoint(lat: latLng.latitude, lng: latLng.longitude)),
      ),
    );
  }
}
