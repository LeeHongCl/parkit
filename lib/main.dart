import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_naver_map/flutter_naver_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/config/google_signin_config.dart';
import 'core/config/naver_map_client_id.dart';
import 'core/providers/shared_preferences_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  await FlutterNaverMap().init(
    clientId: naverMapClientId,
    onAuthFailed: (ex) => debugPrint('[NaverMap] 인증 실패: $ex'),
  );

  await Firebase.initializeApp();
  await GoogleSignIn.instance.initialize(serverClientId: googleServerClientId);

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const ParkitApp(),
    ),
  );
}
