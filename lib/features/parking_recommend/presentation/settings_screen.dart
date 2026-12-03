import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/providers/auth_providers.dart';
import 'providers/favorites_providers.dart';
import 'providers/parking_recommend_providers.dart';
import 'providers/settings_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmDeleteData(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('내 데이터 삭제'),
        content: const Text(
          '서버에 저장된 내 차 정보·즐겨찾기가 모두 삭제됩니다. 이 기기에 저장된 내용도 함께 '
          '지워지며, 되돌릴 수 없습니다. 계정 자체(로그인)는 삭제되지 않습니다.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('취소')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(meApiClientProvider).deleteMe();
    } catch (_) {
      // 서버 삭제가 실패해도 로컬은 사용자가 요청한 대로 지운다.
    }
    await ref.read(myVehicleProvider.notifier).clearLocal();
    await ref.read(favoritesProvider.notifier).clearLocal();

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('내 데이터를 삭제했습니다.')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final defaultWeights = ref.watch(defaultWeightsProvider);
    final theme = Theme.of(context);
    final user = ref.watch(authStateProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                      backgroundImage:
                          user?.photoURL != null ? NetworkImage(user!.photoURL!) : null,
                      child: user?.photoURL == null
                          ? Icon(Icons.person_outline, color: theme.colorScheme.onSurfaceVariant)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user != null
                                ? (user.displayName ?? user.email ?? '로그인됨')
                                : '게스트로 이용 중',
                            style: theme.textTheme.titleSmall,
                          ),
                          Text(
                            user != null
                                ? (user.email ?? '')
                                : '로그인하면 즐겨찾기·내 차 정보를 기기 간에 동기화할 수 있어요',
                            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: user != null
                ? Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
                          child: const Text('로그아웃'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton(
                          onPressed: () => _confirmDeleteData(context, ref),
                          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                          child: const Text('서버에 저장된 내 데이터 삭제'),
                        ),
                      ),
                    ],
                  )
                : SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => context.push('/login'),
                      child: const Text('로그인'),
                    ),
                  ),
          ),
          const Divider(height: 32),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text('기본 추천 중요도', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              '추천 요청을 새로 시작할 때 사용할 기본 중요도입니다. 홈 화면 슬라이더로도 바로 조정할 수 있어요.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('요금 중요도', style: theme.textTheme.labelLarge),
                Slider(
                  value: defaultWeights.fee,
                  min: 0,
                  max: 1,
                  divisions: 10,
                  label: defaultWeights.fee.toStringAsFixed(1),
                  onChanged: (value) => ref.read(defaultWeightsProvider.notifier).setFee(value),
                ),
                Text('거리 중요도', style: theme.textTheme.labelLarge),
                Slider(
                  value: defaultWeights.distance,
                  min: 0,
                  max: 1,
                  divisions: 10,
                  label: defaultWeights.distance.toStringAsFixed(1),
                  onChanged: (value) =>
                      ref.read(defaultWeightsProvider.notifier).setDistance(value),
                ),
                Text('전기차 충전 중요도', style: theme.textTheme.labelLarge),
                Slider(
                  value: defaultWeights.ev,
                  min: 0,
                  max: 1,
                  divisions: 10,
                  label: defaultWeights.ev.toStringAsFixed(1),
                  onChanged: (value) => ref.read(defaultWeightsProvider.notifier).setEv(value),
                ),
              ],
            ),
          ),
          const Divider(height: 32),
          ListTile(
            leading: const Icon(Icons.location_on_outlined),
            title: const Text('위치 권한 안내'),
            subtitle: const Text(
              '현재 위치 버튼으로 내 주변 주차장을 바로 찾으려면 위치 권한이 필요합니다. '
              '서비스 지역은 대구(군위군 제외)로 한정됩니다.',
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 8),
            child: OutlinedButton(
              onPressed: () => Geolocator.openAppSettings(),
              child: const Text('앱 위치 권한 설정 열기'),
            ),
          ),
          const Divider(height: 32),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('앱 정보'),
            subtitle: Text(
              'PARKIT v0.2.0\n대구 지역 주차장 추천 서비스 (FastAPI 백엔드 연동)',
            ),
            isThreeLine: true,
          ),
        ],
      ),
    );
  }
}
