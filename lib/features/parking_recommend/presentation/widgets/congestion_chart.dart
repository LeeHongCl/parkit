import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/congestion_info.dart';
import '../../domain/congestion_style.dart';
import '../providers/parking_recommend_providers.dart';

/// 주차장 하나의 시간대별 혼잡도 그래프(명세 외 2026-12-05 업데이트). 평일/주말
/// 24시간 막대그래프 + "지금"/도착 시각 표시 + 한 줄 요약. 404(혼잡도 정보
/// 없음)면 congestionProvider가 null을 주므로 통째로 숨겨진다.
class CongestionChart extends ConsumerStatefulWidget {
  final int lotId;

  const CongestionChart({super.key, required this.lotId});

  @override
  ConsumerState<CongestionChart> createState() => _CongestionChartState();
}

class _CongestionChartState extends ConsumerState<CongestionChart> {
  bool? _isWeekendOverride;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(congestionProvider(widget.lotId));
    return async.when(
      data: (info) => info == null ? const SizedBox.shrink() : _buildContent(context, info),
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      ),
      error: (_, _) => const SizedBox.shrink(),
    );
  }

  Widget _buildContent(BuildContext context, CongestionInfo info) {
    final theme = Theme.of(context);
    final arrivalAt = ref.watch(arrivalAtProvider);
    final reference = arrivalAt ?? DateTime.now();
    final defaultIsWeekend =
        reference.weekday == DateTime.saturday || reference.weekday == DateTime.sunday;
    final isWeekend = _isWeekendOverride ?? defaultIsWeekend;
    final series = isWeekend ? info.weekend : info.weekday;

    final now = DateTime.now();
    final nowHour = info.now != null ? now.hour : null;
    final arrivalHour = arrivalAt != null &&
            (arrivalAt.weekday == DateTime.saturday || arrivalAt.weekday == DateTime.sunday) ==
                isWeekend
        ? arrivalAt.hour
        : null;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('시간대별 혼잡도', style: theme.textTheme.labelLarge),
              const Spacer(),
              SegmentedButton<bool>(
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: false, label: Text('평일')),
                  ButtonSegment(value: true, label: Text('주말')),
                ],
                selected: {isWeekend},
                onSelectionChanged: (selected) =>
                    setState(() => _isWeekendOverride = selected.first),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '최근 ${info.historyDays.toStringAsFixed(1)}일 평균',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 92,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(24, (hour) {
                final value = series.length > hour ? series[hour] : null;
                final isNow = hour == nowHour;
                final isArrival = hour == arrivalHour;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => ref.read(arrivalAtProvider.notifier).set(
                          DateTime(now.year, now.month, now.day, hour),
                        ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (isNow)
                            Text('지금', style: theme.textTheme.labelSmall?.copyWith(fontSize: 9))
                          else if (isArrival)
                            Icon(Icons.arrow_drop_down, size: 12, color: theme.colorScheme.primary),
                          Container(
                            height: value == null ? 2 : (value / 100 * 64).clamp(2, 64).toDouble(),
                            decoration: BoxDecoration(
                              color: value == null
                                  ? theme.colorScheme.outlineVariant.withValues(alpha: 0.4)
                                  : congestionColorFor(value),
                              border: isNow || isArrival
                                  ? Border.all(color: theme.colorScheme.primary, width: 1.5)
                                  : null,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [0, 6, 12, 18]
                .map((h) => Expanded(
                      child: Text(
                        '$h시',
                        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),
          Text(
            _summary(info),
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  String _summary(CongestionInfo info) {
    final forecast = info.forecast;
    if (forecast != null) {
      final basisNote = forecast.basis == 'pattern' ? '과거 패턴 기반 예상' : '현재 상황을 반영한 예상';
      return '도착 시각엔 평소 ${forecast.level} (예상, ${forecast.occupancy}%) — $basisNote입니다.';
    }
    if (info.now != null) {
      return '지금 ${info.nowLevel} (실시간, ${info.now}%)';
    }
    final hour = DateTime.now().hour;
    final reference = ref.read(arrivalAtProvider) ?? DateTime.now();
    final isWeekend =
        reference.weekday == DateTime.saturday || reference.weekday == DateTime.sunday;
    final series = isWeekend ? info.weekend : info.weekday;
    final value = series.length > hour ? series[hour] : null;
    if (value == null) return '이 시간대 평소 혼잡도 정보가 없어요.';
    return '평소 이 시간대엔 ${_levelForOccupancy(value)} (평소, $value%)';
  }

  String _levelForOccupancy(int occupancy) {
    if (occupancy >= 90) return '만차';
    if (occupancy >= 70) return '혼잡';
    if (occupancy >= 50) return '보통';
    return '여유';
  }
}
