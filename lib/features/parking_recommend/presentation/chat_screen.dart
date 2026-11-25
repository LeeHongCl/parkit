import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../domain/format.dart';
import '../domain/realtime_style.dart';
import 'providers/chat_providers.dart';
import 'providers/parking_recommend_providers.dart';
import 'widgets/parking_map.dart';

/// 네이버 지도의 AI 검색창과 비슷한 흐름: 홈 화면 입력창에 텍스트를 넣으면
/// 이 화면으로 넘어와 대화가 이어진다. 문장 해석은 서버(POST recommend_nl,
/// 명세 3.7)의 LLM이 하며, 10~15초(최대 약 1분)가 걸릴 수 있다. LLM이 꺼져
/// 있으면(503) 에러로 보여주지 않고 홈 화면의 조건 입력으로 안내한다.
class ChatScreen extends ConsumerStatefulWidget {
  final String? initialPrompt;

  const ChatScreen({super.key, this.initialPrompt});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final prompt = widget.initialPrompt;
    if (prompt != null && prompt.trim().isNotEmpty) {
      Future.microtask(() => ref.read(chatMessagesProvider.notifier).send(prompt));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    _controller.clear();
    ref.read(chatMessagesProvider.notifier).send(text);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(chatMessagesProvider);
    final loading = ref.watch(chatLoadingProvider);
    final durationMinutes = ref.watch(durationMinutesProvider);
    final dataUpdatedDate = ref.watch(metaResultProvider).value?.displayDate;

    ref.listen(chatMessagesProvider, (previous, next) => _scrollToBottom());
    ref.listen(chatLoadingProvider, (previous, next) => _scrollToBottom());

    return Scaffold(
      appBar: AppBar(title: const Text('AI에게 물어보기')),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty && !loading
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        '원하는 조건을 자유롭게 입력해보세요.\n예: "동성로 근처 저렴한 주차장 찾아줘"',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length + (loading ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= messages.length) {
                        return const _TypingBubble();
                      }
                      final message = messages[index];
                      return _ChatBubble(
                        message: message,
                        onViewDetail: message.item == null
                            ? null
                            : () => context.push('/detail', extra: {
                                  'item': message.item,
                                  'durationMinutes': durationMinutes,
                                  'dataUpdatedDate': dataUpdatedDate,
                                }),
                        onGoHome: () => context.go('/home'),
                      );
                    },
                  ),
          ),
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: const InputDecoration(
                        hintText: '예: 비 오는 날 가까운 실내주차장 추천해줘',
                        border: OutlineInputBorder(),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _submit(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: loading ? null : _submit,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback? onViewDetail;
  final VoidCallback onGoHome;

  const _ChatBubble({
    required this.message,
    required this.onViewDetail,
    required this.onGoHome,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.isUser;
    final item = message.item;
    final realtimeStyle = item == null ? null : realtimeBadgeStyle(item.realtime);
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isUser
              ? theme.colorScheme.primaryContainer
              : message.isError
                  ? theme.colorScheme.errorContainer
                  : message.isInterpretation
                      ? theme.colorScheme.surfaceContainerLow
                      : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
          border: message.isInterpretation
              ? Border.all(color: theme.colorScheme.outlineVariant)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message.text,
              style: message.isInterpretation
                  ? theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)
                  : null,
            ),
            if (message.offerHomeFallback) ...[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: onGoHome,
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('조건 직접 설정하기'),
              ),
            ],
            if (item != null) ...[
              const SizedBox(height: 10),
              InkWell(
                onTap: onViewDetail,
                child: Text(
                  item.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    decoration: TextDecoration.underline,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${formatDistance(item.distanceM)} · ${formatEstimatedFee(item)}',
                style: theme.textTheme.bodySmall,
              ),
              if (realtimeStyle != null) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(realtimeStyle.icon, size: 14, color: realtimeStyle.color),
                    const SizedBox(width: 4),
                    Text(
                      realtimeStyle.label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: realtimeStyle.color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: GestureDetector(
                  onTap: onViewDetail,
                  child: ParkingMap(
                    center: item.location,
                    radiusMeters: 150,
                    items: [item],
                    selectedId: item.id,
                    roadResult: null,
                    height: 120,
                    onTapMap: (_) {},
                    onSelectItem: (_) {},
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 10),
            Text('문장을 해석하는 중이에요... (최대 1분 정도 걸릴 수 있어요)'),
          ],
        ),
      ),
    );
  }
}
