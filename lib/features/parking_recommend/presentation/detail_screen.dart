import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/recommend_item.dart';
import '../domain/format.dart';
import '../domain/navigation_launcher.dart';
import '../domain/realtime_style.dart';
import '../domain/zone_style.dart';
import 'providers/favorites_providers.dart';
import 'widgets/parking_map.dart';

/// 추천 응답에 이미 들어 있는 값으로만 그린다. 추가 API 호출은 하지 않는다(명세 4.4).
class DetailScreen extends ConsumerWidget {
  final RecommendItem item;
  final int durationMinutes;
  final String? dataUpdatedDate;

  const DetailScreen({
    super.key,
    required this.item,
    required this.durationMinutes,
    required this.dataUpdatedDate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isFavorite = ref.watch(favoritesProvider).any((f) => f.id == item.id);
    final realtimeStyle = realtimeBadgeStyle(item.realtime);
    final lightVehicleText = lightVehicleNote(item);
    final zoneBadges = visibleZoneBadges(item.zones);

    return Scaffold(
      appBar: AppBar(
        title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_border),
            color: isFavorite ? theme.colorScheme.error : null,
            tooltip: '즐겨찾기',
            onPressed: () => ref.read(favoritesProvider.notifier).toggle(item),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (item.address != null)
            Row(
              children: [
                Icon(Icons.place_outlined, size: 16, color: theme.colorScheme.outline),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(item.address!, style: theme.textTheme.bodyMedium),
                ),
              ],
            ),
          if (realtimeStyle != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: realtimeStyle.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(realtimeStyle.icon, size: 18, color: realtimeStyle.color),
                  const SizedBox(width: 6),
                  Text(
                    realtimeStyle.label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: realtimeStyle.color,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '대구시 제공 값 · 지금 이 순간의 현황이 아닐 수 있음',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 180,
              child: ParkingMap(
                center: item.location,
                radiusMeters: 150,
                items: [item],
                selectedId: item.id,
                roadResult: null,
                height: 180,
                onTapMap: (_) {},
                onSelectItem: (_) {},
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: () => NavigationLauncher.openNaverMapDirections(
                lat: item.location.lat,
                lng: item.location.lng,
                name: item.name,
              ),
              icon: const Icon(Icons.directions),
              label: const Text('길찾기'),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$durationMinutes분 기준 예상 요금',
                  style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onPrimaryContainer),
                ),
                const SizedBox(height: 4),
                Text(
                  formatEstimatedFee(item),
                  style: theme.textTheme.headlineSmall?.copyWith(color: theme.colorScheme.onPrimaryContainer),
                ),
                const SizedBox(height: 6),
                Text(
                  '공공데이터 기준 예상치입니다. 실제 요금은 현장 안내를 확인하세요.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _Section(
            icon: Icons.receipt_long_outlined,
            title: '요금 구조',
            child: _FeeStructureTable(item: item),
          ),
          const SizedBox(height: 14),
          _Section(
            icon: Icons.schedule,
            title: '운영 시간',
            child: item.hours == null || item.hoursInfo == 'unknown'
                ? const Text('운영 시간 정보 없음')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _InfoRow(label: '평일', value: formatDayHours(item.hours!.weekday)),
                      _InfoRow(label: '토요일', value: formatDayHours(item.hours!.sat)),
                      _InfoRow(label: '일요일', value: formatDayHours(item.hours!.sun)),
                      _InfoRow(label: '공휴일', value: formatDayHours(item.hours!.holiday)),
                    ],
                  ),
          ),
          if (item.note != null) ...[
            const SizedBox(height: 14),
            _Section(
              icon: Icons.notes,
              title: '원본 안내',
              child: lightVehicleText != null
                  ? Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.tertiaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.directions_car, size: 18, color: theme.colorScheme.onTertiaryContainer),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item.note!,
                              style: TextStyle(color: theme.colorScheme.onTertiaryContainer),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Text(item.note!),
            ),
          ],
          const SizedBox(height: 14),
          _Section(
            icon: Icons.rule,
            title: '이용 조건',
            child: Text(formatAccess(item)),
          ),
          const SizedBox(height: 14),
          _Section(
            icon: Icons.ev_station_outlined,
            title: '전기차 충전',
            child: Text(
              item.ev.stations200m > 0
                  ? '200m 이내 충전소 ${item.ev.stations200m}곳'
                      '${item.ev.maxKw != null ? ' · 최대 ${item.ev.maxKw}kW' : ''}'
                  : '200m 이내 충전소 없음',
            ),
          ),
          if (zoneBadges.isNotEmpty) ...[
            const SizedBox(height: 14),
            _Section(
              icon: Icons.accessible,
              title: '전용 구역',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: zoneBadges
                    .map((badge) => Chip(
                          avatar: Icon(badge.icon, size: 18, color: theme.colorScheme.onTertiaryContainer),
                          label: Text(badge.label),
                          backgroundColor: theme.colorScheme.tertiaryContainer,
                          labelStyle: TextStyle(color: theme.colorScheme.onTertiaryContainer),
                          side: BorderSide.none,
                        ))
                    .toList(),
              ),
            ),
          ],
          const SizedBox(height: 14),
          _Section(
            icon: Icons.local_parking_outlined,
            title: '주변 노상주차 (참고)',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '150m 이내 노상주차면 ${item.roadside.spots150m}개 · '
                  '단속카메라 ${item.roadside.cameras150m}개',
                ),
                const SizedBox(height: 4),
                Text(
                  '만차 여부·단속 시간·유료/무료는 반영되지 않은 참고 정보입니다.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _InfoRow(label: '데이터 출처', value: item.source),
          if (dataUpdatedDate != null) _InfoRow(label: '데이터 기준일', value: dataUpdatedDate!),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _Section({required this.icon, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _FeeStructureTable extends StatelessWidget {
  final RecommendItem item;
  const _FeeStructureTable({required this.item});

  @override
  Widget build(BuildContext context) {
    final fee = item.fee;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InfoRow(label: '회차 시간', value: _minutesOrUnknown(fee.freeMinutes)),
        _InfoRow(
          label: '기본 요금',
          value: fee.baseFee == null || fee.baseMinutes == null
              ? '정보 없음'
              : '${fee.baseMinutes}분 ${formatWon(fee.baseFee!)}',
        ),
        _InfoRow(
          label: '추가 요금',
          value: fee.addFee == null || fee.addMinutes == null
              ? '정보 없음'
              : '${fee.addMinutes}분당 ${formatWon(fee.addFee!)}',
        ),
        _InfoRow(
          label: '일 최대',
          value: fee.dayMaxFee == null ? '정보 없음' : formatWon(fee.dayMaxFee!),
        ),
      ],
    );
  }

  String _minutesOrUnknown(int? minutes) => minutes == null ? '정보 없음' : '$minutes분';
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 90, child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
