import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/interpreted_conditions.dart';
import '../../data/models/recommend_item.dart';
import '../../data/parking_api_client.dart';
import '../../domain/chat_query_parser.dart';
import 'parking_recommend_providers.dart';

class ChatMessage {
  final bool isUser;
  final String text;
  final RecommendItem? item;
  final bool isError;
  // recommend_nl이 해석한 조건을 보여주는 메시지인지 — 해석 정확도가 100%가 아니므로
  // (명세 3.7) 사용자가 구분해서 확인할 수 있게 일반 답변과 다르게 그린다.
  final bool isInterpretation;
  // LLM이 꺼져 있어 503이 온 경우(명세 3.7) — 에러로 보이지 않게 홈 화면의
  // 조건 입력(슬라이더)으로 안내하는 버튼을 보여준다.
  final bool offerHomeFallback;

  const ChatMessage({
    required this.isUser,
    required this.text,
    this.item,
    this.isError = false,
    this.isInterpretation = false,
    this.offerHomeFallback = false,
  });
}

class ChatLoadingNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final chatLoadingProvider = NotifierProvider<ChatLoadingNotifier, bool>(
  ChatLoadingNotifier.new,
);

class ChatMessagesNotifier extends Notifier<List<ChatMessage>> {
  @override
  List<ChatMessage> build() => [];

  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || ref.read(chatLoadingProvider)) return;

    state = [...state, ChatMessage(isUser: true, text: trimmed)];
    ref.read(chatLoadingProvider.notifier).set(true);

    final located = parseChatLocation(
      trimmed,
      fallbackCenter: ref.read(searchCenterProvider),
    );

    final client = ref.read(parkingApiClientProvider);
    final myVehicle = ref.read(myVehicleProvider);
    try {
      final result = await client.fetchRecommendNl(
        lat: located.center.lat,
        lng: located.center.lng,
        text: trimmed,
        vehicle: myVehicle.vehicle,
        isEv: myVehicle.isEv ? true : null,
      );

      final interpreted = result.interpreted;
      final newMessages = <ChatMessage>[
        if (interpreted != null)
          ChatMessage(
            isUser: false,
            text: _describeInterpreted(interpreted),
            isInterpretation: true,
          ),
      ];

      if (result.items.isEmpty) {
        newMessages.add(const ChatMessage(
          isUser: false,
          text: '조건에 맞는 주차장을 찾지 못했어요. 다른 조건으로 다시 물어봐 주세요.',
        ));
      } else {
        ref.read(searchCenterProvider.notifier).set(located.center);
        final top = result.items.first;
        final locationNote =
            located.matchedLandmarkName != null ? '${located.matchedLandmarkName} 근처에서 ' : '';
        final reason = top.reasons.isNotEmpty ? ' (${top.reasons.first})' : '';
        newMessages.add(ChatMessage(
          isUser: false,
          text: '$locationNote조건에 가장 적합한 주차장을 찾았어요$reason.',
          item: top,
        ));
      }

      state = [...state, ...newMessages];
    } on NlUnavailableException catch (e) {
      state = [
        ...state,
        ChatMessage(isUser: false, text: e.message, offerHomeFallback: true),
      ];
    } on ApiException catch (e) {
      state = [...state, ChatMessage(isUser: false, text: e.message, isError: true)];
    } finally {
      ref.read(chatLoadingProvider.notifier).set(false);
    }
  }
}

final chatMessagesProvider = NotifierProvider<ChatMessagesNotifier, List<ChatMessage>>(
  ChatMessagesNotifier.new,
);

String _describeInterpreted(InterpretedConditions c) {
  final parts = <String>[];
  if (c.distance != 'none') parts.add('거리 ${_levelLabel(c.distance)}');
  if (c.fee != 'none') parts.add('요금 ${_levelLabel(c.fee)}');
  if (c.ev != 'none') parts.add('전기차 충전 ${_levelLabel(c.ev)}');
  final conditionText = parts.isEmpty ? '강조한 조건 없음' : parts.join(' · ');
  final arrive = c.arriveInMin != null ? ' · ${c.arriveInMin}분 후 도착' : '';
  final vehicleNote = c.vehicle != null || c.isEv == true
      ? ' · ${c.vehicle == 'compact' ? '경차' : c.vehicle == 'normal' ? '일반차' : ''}'
          '${c.isEv == true ? (c.vehicle != null ? '·전기차' : '전기차') : ''} 기준으로 추천했어요'
      : '';
  return '🔍 이렇게 이해했어요 — 중요도: $conditionText · 이용 시간 ${c.durationMin}분$arrive · '
      '반경 ${c.radiusM}m$vehicleNote\n'
      '다르게 이해한 것 같으면 홈 화면에서 조건을 직접 조정해보세요.';
}

String _levelLabel(String level) {
  switch (level) {
    case 'high':
      return '높음';
    case 'low':
      return '낮음';
    case 'normal':
    default:
      return '보통';
  }
}
