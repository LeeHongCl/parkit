import '../data/daegu_landmarks.dart';
import '../data/models/lat_lng_point.dart';

/// recommend_nl(명세 3.7)은 좌표를 문장에서 추출하지 않고 요청 lat/lng를 그대로 쓴다.
/// 그래서 "동성로 근처"처럼 지점명이 들어간 문장에서 검색 중심을 잡아주는 역할만
/// 클라이언트가 맡고, 조건(거리/요금/전기차 중요도)·이용 시간 해석은 서버 LLM에 맡긴다.
class ParsedChatLocation {
  final LatLngPoint center;
  final String? matchedLandmarkName;

  const ParsedChatLocation({required this.center, required this.matchedLandmarkName});
}

ParsedChatLocation parseChatLocation(String text, {required LatLngPoint fallbackCenter}) {
  DaeguLandmark? matched;
  for (final landmark in daeguSearchableLandmarks) {
    if (text.contains(landmark.name)) {
      matched = landmark;
      break;
    }
  }

  return ParsedChatLocation(
    center: matched?.point ?? fallbackCenter,
    matchedLandmarkName: matched?.name,
  );
}
