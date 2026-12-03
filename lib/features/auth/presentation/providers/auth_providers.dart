import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthException implements Exception {
  final String message;
  AuthException(this.message);

  @override
  String toString() => message;
}

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);

/// 로그인 상태(사용자 또는 null). `GoogleSignIn.instance.initialize()`는
/// main()에서 앱 시작 시 한 번만 호출한다.
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(firebaseAuthProvider).authStateChanges();
});

/// 구글 로그인(Firebase Auth)만 지원한다 — 백엔드 /me API는 Firebase ID 토큰만
/// 받으면 최초 호출 시 사용자를 자동으로 만들어주므로(명세) 별도 회원가입
/// 절차가 없다. "구글로 계속하기" 한 번이면 로그인/회원가입이 모두 끝난다.
class AuthController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<void> signInWithGoogle() async {
    state = const AsyncValue.loading();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        state = AsyncValue.error(
          AuthException('구글 인증 토큰을 가져오지 못했습니다.'),
          StackTrace.current,
        );
        return;
      }
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      await ref.read(firebaseAuthProvider).signInWithCredential(credential);
      state = const AsyncValue.data(null);
    } on GoogleSignInException catch (e, stackTrace) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        state = const AsyncValue.data(null);
        return;
      }
      state = AsyncValue.error(AuthException('구글 로그인에 실패했습니다.'), stackTrace);
    } on FirebaseAuthException catch (e, stackTrace) {
      state = AsyncValue.error(AuthException(e.message ?? '로그인에 실패했습니다.'), stackTrace);
    }
  }

  Future<void> signOut() async {
    await GoogleSignIn.instance.signOut();
    await ref.read(firebaseAuthProvider).signOut();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AsyncValue<void>>(
  AuthController.new,
);
