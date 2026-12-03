import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/shared_preferences_provider.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/favorites_repository.dart';
import '../../data/models/favorite_parking_lot.dart';
import '../../data/models/lat_lng_point.dart';
import '../../data/models/recommend_item.dart';
import 'parking_recommend_providers.dart';

final favoritesRepositoryProvider = Provider<FavoritesRepository>((ref) {
  return FavoritesRepository(ref.watch(sharedPreferencesProvider));
});

class FavoritesNotifier extends Notifier<List<FavoriteParkingLot>> {
  @override
  List<FavoriteParkingLot> build() {
    // 로그인 직후(로그아웃→로그인 전환) 서버 즐겨찾기를 가져와 반영한다.
    ref.listen(authStateProvider, (previous, next) {
      if (previous?.value == null && next.value != null) {
        syncOnLogin();
      }
    });
    return ref.watch(favoritesRepositoryProvider).getFavorites();
  }

  bool isFavorite(int id) => state.any((f) => f.id == id);

  Future<void> toggle(RecommendItem item) async {
    final isFav = isFavorite(item.id);
    final updated = isFav
        ? state.where((f) => f.id != item.id).toList()
        : [...state, FavoriteParkingLot.fromRecommendItem(item)];
    state = updated;
    await ref.read(favoritesRepositoryProvider).saveFavorites(updated);
    await _pushToggleToServer(item.id, added: !isFav);
  }

  Future<void> remove(int id) async {
    final updated = state.where((f) => f.id != id).toList();
    state = updated;
    await ref.read(favoritesRepositoryProvider).saveFavorites(updated);
    await _pushToggleToServer(id, added: false);
  }

  /// 서버 데이터 삭제(설정 화면)와 함께 로컬 즐겨찾기도 비울 때 쓴다 —
  /// 서버는 이미 지워졌다고 가정하고 서버에는 다시 요청하지 않는다.
  Future<void> clearLocal() async {
    state = [];
    await ref.read(favoritesRepositoryProvider).saveFavorites([]);
  }

  Future<void> _pushToggleToServer(int lotId, {required bool added}) async {
    if (ref.read(authStateProvider).value == null) return;
    final client = ref.read(meApiClientProvider);
    try {
      if (added) {
        await client.addFavorite(lotId);
      } else {
        await client.removeFavorite(lotId);
      }
    } catch (_) {
      // 동기화 실패는 조용히 무시 — 로컬 상태가 기준이고, 다음 변경 때 다시 시도된다.
    }
  }

  Future<void> syncOnLogin() async {
    try {
      final serverFavorites = await ref.read(meApiClientProvider).fetchFavorites();
      if (serverFavorites.isNotEmpty) {
        final merged = serverFavorites
            .where((f) => f.lat != null && f.lng != null)
            .map((f) => FavoriteParkingLot(
                  id: f.lotId,
                  name: f.name ?? '주차장',
                  address: null,
                  location: LatLngPoint(lat: f.lat!, lng: f.lng!),
                ))
            .toList();
        state = merged;
        await ref.read(favoritesRepositoryProvider).saveFavorites(merged);
      } else if (state.isNotEmpty) {
        // 서버엔 없고 로컬에만 있던 즐겨찾기 — 서버로 올려준다.
        final client = ref.read(meApiClientProvider);
        for (final f in state) {
          await client.addFavorite(f.id);
        }
      }
    } catch (_) {
      // 동기화 실패는 조용히 무시 — 로컬 즐겨찾기는 그대로 유지된다.
    }
  }
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, List<FavoriteParkingLot>>(
  FavoritesNotifier.new,
);
