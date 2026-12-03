import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/parking_api_client.dart';
import 'providers/favorites_providers.dart';
import 'providers/parking_recommend_providers.dart';
import 'widgets/result_card.dart';

/// "AI추천" 탭. 현재 조건(홈 화면과 동일한 검색 중심·반경·시간 등) 기준
/// 주변 주차장 추천(기존 /recommend 결과)을 보여준다. 백엔드가 별도의
/// "AI 추천" 전용 데이터를 내려주게 되면 이 화면의 데이터 소스만 바꾸면 된다.
class ChatScreen extends ConsumerWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final recommendAsync = ref.watch(recommendResultProvider);
    final favorites = ref.watch(favoritesProvider);
    final durationMinutes = ref.watch(durationMinutesProvider);
    final dataUpdatedDate = ref.watch(metaResultProvider).value?.displayDate;

    return Scaffold(
      appBar: AppBar(title: const Text('AI추천')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text('주변 주차장 추천', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '지금 설정된 조건(홈 화면과 동일) 기준이에요.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
          ),
          const SizedBox(height: 12),
          recommendAsync.when(
            data: (result) => Column(
              children: result.items
                  .map((item) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ResultCard(
                          item: item,
                          selected: false,
                          isFavorite: favorites.any((f) => f.id == item.id),
                          onTap: () {},
                          onToggleFavorite: () =>
                              ref.read(favoritesProvider.notifier).toggle(item),
                          onDetail: () => context.push('/detail', extra: {
                            'item': item,
                            'durationMinutes': durationMinutes,
                            'dataUpdatedDate': dataUpdatedDate,
                          }),
                        ),
                      ))
                  .toList(),
            ),
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, stackTrace) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  error is ApiException ? error.message : '추천을 불러오지 못했습니다.',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
