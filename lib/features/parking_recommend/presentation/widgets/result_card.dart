import 'package:flutter/material.dart';

import '../../data/models/recommend_item.dart';
import '../../domain/format.dart';
import '../../domain/realtime_style.dart';
import '../../domain/zone_style.dart';

class ResultCard extends StatelessWidget {
  final RecommendItem item;
  final bool selected;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onDetail;
  final VoidCallback onToggleFavorite;

  const ResultCard({
    super.key,
    required this.item,
    required this.selected,
    required this.isFavorite,
    required this.onTap,
    required this.onDetail,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final realtimeStyle = realtimeBadgeStyle(item.realtime);
    final lightVehicleText = lightVehicleNote(item);
    final zoneBadges = visibleZoneBadges(item.zones);
    final isTopPick = item.rank == 1;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      elevation: selected ? 3 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: selected
            ? BorderSide(color: theme.colorScheme.primary, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isTopPick ? theme.colorScheme.primary : theme.colorScheme.surfaceContainerHighest,
                    ),
                    child: Text(
                      '${item.rank}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: isTopPick ? theme.colorScheme.onPrimary : theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        item.name,
                        style: theme.textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_border),
                    color: isFavorite ? theme.colorScheme.error : theme.colorScheme.outline,
                    onPressed: onToggleFavorite,
                    tooltip: '즐겨찾기',
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.chevron_right),
                    tooltip: '자세히 보기',
                    onPressed: onDetail,
                  ),
                ],
              ),
              if (realtimeStyle != null) ...[
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(left: 42),
                  child: Row(
                    children: [
                      Icon(realtimeStyle.icon, size: 16, color: realtimeStyle.color),
                      const SizedBox(width: 4),
                      Text(
                        realtimeStyle.label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: realtimeStyle.color,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (lightVehicleText != null) ...[
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(left: 42),
                  child: Row(
                    children: [
                      Icon(Icons.directions_car, size: 16, color: theme.colorScheme.tertiary),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '경차 안내 · $lightVehicleText',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.tertiary,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (zoneBadges.isNotEmpty) ...[
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(left: 42),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: zoneBadges
                        .map((badge) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(badge.icon, size: 16, color: theme.colorScheme.tertiary),
                                const SizedBox(width: 4),
                                Text(
                                  badge.label,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: theme.colorScheme.tertiary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ))
                        .toList(),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 42),
                child: Row(
                  children: [
                    Icon(Icons.directions_walk, size: 16, color: theme.colorScheme.secondary),
                    const SizedBox(width: 4),
                    Text(formatDistance(item.distanceM), style: theme.textTheme.bodyMedium),
                    const SizedBox(width: 16),
                    Icon(Icons.payments_outlined, size: 16, color: theme.colorScheme.secondary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        formatEstimatedFee(item),
                        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              if (item.reasons.isNotEmpty) ...[
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(left: 42),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: item.reasons
                        .map((reason) => Chip(
                              label: Text(reason),
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ))
                        .toList(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
