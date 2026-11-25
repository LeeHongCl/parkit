import 'package:url_launcher/url_launcher.dart';

/// 길찾기 연결(명세 외 추가 기능, 팀원 요청). 네이버 지도 앱의 길찾기 딥링크를 열고,
/// 앱이 없으면 플레이스토어로 보낸다. appname은 네이버 지도 Open API 문서상 호출 앱의
/// 패키지명을 넣게 돼 있다.
class NavigationLauncher {
  static const _naverMapPackage = 'com.nhn.android.nmap';
  static const _callerPackage = 'com.parkit.parkit';

  static Future<void> openNaverMapDirections({
    required double lat,
    required double lng,
    required String name,
  }) async {
    final naverUri = Uri.parse(
      'nmap://route/car'
      '?dlat=$lat&dlng=$lng&dname=${Uri.encodeComponent(name)}'
      '&appname=$_callerPackage',
    );
    if (await canLaunchUrl(naverUri)) {
      await launchUrl(naverUri, mode: LaunchMode.externalApplication);
      return;
    }

    final marketUri = Uri.parse('market://details?id=$_naverMapPackage');
    if (await canLaunchUrl(marketUri)) {
      await launchUrl(marketUri, mode: LaunchMode.externalApplication);
      return;
    }

    await launchUrl(
      Uri.parse('https://play.google.com/store/apps/details?id=$_naverMapPackage'),
      mode: LaunchMode.externalApplication,
    );
  }
}
