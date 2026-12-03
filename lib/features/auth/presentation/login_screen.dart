import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers/auth_providers.dart';

/// 구글 로그인(Firebase Auth) 화면. 백엔드 /me API는 Firebase ID 토큰만 받으면
/// 최초 호출 시 사용자를 자동으로 만들어주므로(명세) 별도 회원가입 절차가 없다.
class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final authState = ref.watch(authControllerProvider);
    final loading = authState.isLoading;

    ref.listen(authControllerProvider, (previous, next) {
      next.whenOrNull(
        error: (error, stackTrace) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        ),
      );
    });
    // 로그인 성공은 authStateProvider(authStateChanges 스트림)로 판단한다 —
    // signInWithCredential()이 끝난 직후에는 그 스트림이 아직 새 값을 안
    // 내보냈을 수 있어서(레이스), authControllerProvider 쪽만 보고 바로
    // 판단하면 가끔 내비게이션을 놓친다.
    ref.listen(authStateProvider, (previous, next) {
      if (next.value != null) {
        context.go('/settings');
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('로그인')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 24),
          Icon(Icons.local_parking, size: 56, color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text(
            'PARKIT에 로그인',
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            '로그인하면 즐겨찾기·내 차 정보를 기기 간에 동기화할 수 있어요.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: loading ? null : () => ref.read(authControllerProvider.notifier).signInWithGoogle(),
              icon: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.g_mobiledata, size: 28),
              label: const Text('구글로 계속하기'),
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
            ),
          ),
        ],
      ),
    );
  }
}
