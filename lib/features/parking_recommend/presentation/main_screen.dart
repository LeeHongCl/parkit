import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/location/location_service.dart';
import '../data/daegu_landmarks.dart';
import '../data/models/lat_lng_point.dart';
import '../data/models/meta_result.dart';
import '../data/models/recommend_result.dart';
import '../data/parking_api_client.dart';
import '../domain/navigation_launcher.dart';
import '../domain/road_block.dart';
import 'providers/favorites_providers.dart';
import 'providers/parking_recommend_providers.dart';
import 'widgets/ai_prompt_entry_box.dart';
import 'widgets/condition_panel.dart';
import 'widgets/parking_map.dart';
import 'widgets/result_card.dart';

/// 네이버 지도·카카오맵처럼 지도를 전체 화면에 깔고, 검색창은 위에 떠 있고,
/// 조건·결과는 아래에서 드래그로 여닫는 바텀시트로 올린다.
class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  static const _collapsedSize = 0.15;
  static const _defaultSize = 0.46;
  // 상단 검색창(AI 프롬프트 박스 + 랜드마크 칩)이 차지하는 높이 + 여유 공간.
  // 시트가 이 아래까지만 올라가게 해서, 올렸을 때 리스트 내용이 검색창 뒤로
  // 겹쳐 스크롤되는 걸 막는다.
  static const _topPanelReservedHeight = 148.0;

  final _locationService = LocationService();
  final Map<int, GlobalKey> _cardKeys = {};
  final _sheetController = DraggableScrollableController();
  bool _locating = false;

  @override
  void dispose() {
    _sheetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final center = ref.watch(searchCenterProvider);
    final radius = ref.watch(radiusMetersProvider);
    final duration = ref.watch(durationMinutesProvider);
    final arrivalAt = ref.watch(arrivalAtProvider);
    final weights = ref.watch(weightsProvider);
    final myVehicle = ref.watch(myVehicleProvider);
    final roadEnabled = ref.watch(roadOverlayEnabledProvider);
    final roadAsync = ref.watch(roadNearbyResultProvider);
    final recommendAsync = ref.watch(recommendResultProvider);
    final selectedId = ref.watch(selectedResultIdProvider);
    final metaAsync = ref.watch(metaResultProvider);
    final selectedRoadBlock = ref.watch(selectedRoadBlockProvider);

    final topInset = MediaQuery.paddingOf(context).top;

    ref.listen(selectedResultIdProvider, (previous, next) {
      if (next == null) return;
      if (_sheetController.isAttached && _sheetController.size < _defaultSize) {
        _sheetController.animateTo(
          _defaultSize,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
      final key = _cardKeys[next];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final cardContext = key?.currentContext;
        if (cardContext != null && cardContext.mounted) {
          Scrollable.ensureVisible(
            cardContext,
            duration: const Duration(milliseconds: 300),
          );
        }
      });
    });

    final items = recommendAsync.value?.items ?? const [];
    _cardKeys
      ..removeWhere((id, _) => items.every((item) => item.id != id))
      ..addEntries(
        items
            .where((item) => !_cardKeys.containsKey(item.id))
            .map((item) => MapEntry(item.id, GlobalKey())),
      );

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bodyHeight = constraints.maxHeight;
          final aboveSheet = bodyHeight * _collapsedSize + 16;
          final expandedSize = (1 - (topInset + _topPanelReservedHeight) / bodyHeight)
              .clamp(_defaultSize + 0.1, 0.95);
          return Stack(
            children: [
              Positioned.fill(
                child: ParkingMap(
                  center: center,
                  radiusMeters: radius,
                  items: items,
                  selectedId: selectedId,
                  roadResult: roadAsync.value,
                  height: bodyHeight,
                  onTapMap: (point) =>
                      ref.read(searchCenterProvider.notifier).set(point),
                  onSelectItem: (id) =>
                      ref.read(selectedResultIdProvider.notifier).select(id),
                  onSelectRoadBlock: (block) => ref
                      .read(selectedRoadBlockProvider.notifier)
                      .select(block),
                ),
              ),
              DraggableScrollableSheet(
                controller: _sheetController,
                initialChildSize: _defaultSize,
                minChildSize: _collapsedSize,
                maxChildSize: expandedSize,
                snap: true,
                snapSizes: [_collapsedSize, _defaultSize, expandedSize],
                builder: (context, scrollController) {
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 20,
                          offset: const Offset(0, -6),
                        ),
                      ],
                    ),
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(0, 10, 0, 16),
                      children: [
                        Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.outlineVariant,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Card(
                            child: ConditionPanel(
                              radius: radius,
                              onRadiusChanged: (value) => ref
                                  .read(radiusMetersProvider.notifier)
                                  .set(value),
                              durationMinutes: duration,
                              onDurationChanged: (value) => ref
                                  .read(durationMinutesProvider.notifier)
                                  .set(value),
                              arrivalAt: arrivalAt,
                              onArrivalAtChanged: (value) => ref
                                  .read(arrivalAtProvider.notifier)
                                  .set(value),
                              weights: weights,
                              onFeeWeightChanged: (value) => ref
                                  .read(weightsProvider.notifier)
                                  .setFee(value),
                              onDistanceWeightChanged: (value) => ref
                                  .read(weightsProvider.notifier)
                                  .setDistance(value),
                              onEvWeightChanged: (value) => ref
                                  .read(weightsProvider.notifier)
                                  .setEv(value),
                              myVehicle: myVehicle.vehicle,
                              onMyVehicleChanged: (value) => ref
                                  .read(myVehicleProvider.notifier)
                                  .setVehicle(value),
                              myVehicleIsEv: myVehicle.isEv,
                              onMyVehicleIsEvChanged: (value) => ref
                                  .read(myVehicleProvider.notifier)
                                  .setIsEv(value),
                              onSubmit: () => ref
                                  .read(recommendParamsProvider.notifier)
                                  .submit(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              Icon(
                                Icons.local_parking,
                                size: 18,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Text('추천 결과', style: theme.textTheme.titleMedium),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        _ResultsSection(
                          recommendAsync: recommendAsync,
                          selectedId: selectedId,
                          cardKeys: _cardKeys,
                        ),
                        _MetaFooter(metaAsync: metaAsync),
                      ],
                    ),
                  );
                },
              ),
              Positioned(
                top: topInset + 12,
                left: 16,
                right: 16,
                child: Column(
                  children: [
                    AiPromptEntryBox(
                      onSubmit: (prompt) => context.go('/chat', extra: prompt),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 40,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        itemCount: daeguQuickJumpLandmarks.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final landmark = daeguQuickJumpLandmarks[index];
                          return ActionChip(
                            label: Text(landmark.name),
                            backgroundColor: theme.colorScheme.surface,
                            elevation: 2,
                            shadowColor: Colors.black.withValues(alpha: 0.12),
                            onPressed: () => ref
                                .read(searchCenterProvider.notifier)
                                .set(landmark.point),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: topInset + 118,
                right: 16,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 200),
                  child: FilterChip(
                    label: Text(
                      roadEnabled
                          ? '노상주차 ${roadAsync.value?.totalSpots ?? ''}'
                          : '노상주차·단속카메라',
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall,
                    ),
                    selected: roadEnabled,
                    onSelected: (_) =>
                        ref.read(roadOverlayEnabledProvider.notifier).toggle(),
                    backgroundColor: theme.colorScheme.surface,
                    elevation: 2,
                    shadowColor: Colors.black.withValues(alpha: 0.12),
                  ),
                ),
              ),
              Positioned(
                right: 16,
                bottom: aboveSheet,
                child: _MapIconButton(
                  icon: Icons.my_location,
                  tooltip: '현재 위치로 이동',
                  loading: _locating,
                  onPressed: _locating ? null : _moveToCurrentLocation,
                ),
              ),
              if (selectedRoadBlock != null)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: aboveSheet + 56,
                  child: _RoadBlockCard(
                    block: selectedRoadBlock,
                    onClose: () => ref
                        .read(selectedRoadBlockProvider.notifier)
                        .select(null),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _moveToCurrentLocation() async {
    setState(() => _locating = true);
    final result = await _locationService.getCurrentDaeguPosition();
    if (!mounted) return;
    setState(() => _locating = false);

    if (!result.isSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.errorMessage ?? '현재 위치를 가져오지 못했습니다.')),
      );
      return;
    }

    ref
        .read(searchCenterProvider.notifier)
        .set(LatLngPoint(lat: result.lat!, lng: result.lng!));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '현재 위치로 이동: ${result.lat!.toStringAsFixed(5)}, ${result.lng!.toStringAsFixed(5)}',
        ),
      ),
    );
  }
}

class _MapIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool loading;

  const _MapIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon),
      ),
    );
  }
}

class _RoadBlockCard extends StatelessWidget {
  final RoadBlock block;
  final VoidCallback onClose;

  const _RoadBlockCard({required this.block, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(block.name, style: theme.textTheme.titleMedium),
                  Text(
                    '노상주차 공간 ${block.count}면 (참고용)',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => NavigationLauncher.openNaverMapDirections(
                lat: block.center.lat,
                lng: block.center.lng,
                name: block.name,
              ),
              icon: const Icon(Icons.directions, size: 18),
              label: const Text('내비 연결'),
            ),
            IconButton(onPressed: onClose, icon: const Icon(Icons.close)),
          ],
        ),
      ),
    );
  }
}

class _ResultsSection extends ConsumerWidget {
  final AsyncValue<RecommendResult> recommendAsync;
  final int? selectedId;
  final Map<int, GlobalKey> cardKeys;

  const _ResultsSection({
    required this.recommendAsync,
    required this.selectedId,
    required this.cardKeys,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataUpdatedDate = ref.watch(metaResultProvider).value?.displayDate;
    final favorites = ref.watch(favoritesProvider);
    return recommendAsync.when(
      data: (result) {
        if (result.items.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('조건에 맞는 주차장이 없습니다.')),
          );
        }
        return Column(
          children: [
            for (final item in result.items)
              Container(
                key: cardKeys[item.id],
                child: ResultCard(
                  item: item,
                  selected: selectedId == item.id,
                  isFavorite: favorites.any((f) => f.id == item.id),
                  onTap: () => ref
                      .read(selectedResultIdProvider.notifier)
                      .select(item.id),
                  onToggleFavorite: () =>
                      ref.read(favoritesProvider.notifier).toggle(item),
                  onDetail: () => context.push(
                    '/detail',
                    extra: {
                      'item': item,
                      'durationMinutes': ref.read(durationMinutesProvider),
                      'dataUpdatedDate': dataUpdatedDate,
                    },
                  ),
                ),
              ),
            if (result.notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: result.notes
                      .map(
                        (note) => Text(
                          note,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: Colors.grey),
                        ),
                      )
                      .toList(),
                ),
              ),
          ],
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, stack) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              error is ApiException ? error.message : '알 수 없는 오류가 발생했습니다.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () =>
                  ref.read(recommendParamsProvider.notifier).submit(),
              child: const Text('다시 시도'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaFooter extends StatelessWidget {
  final AsyncValue<MetaResult?> metaAsync;
  const _MetaFooter({required this.metaAsync});

  @override
  Widget build(BuildContext context) {
    final meta = metaAsync.value;
    final date = meta?.displayDate;
    if (date == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        '데이터 기준일: $date',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Colors.grey),
      ),
    );
  }
}
