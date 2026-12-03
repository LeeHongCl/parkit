import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../data/daegu_landmarks.dart';
import '../data/models/lat_lng_point.dart';
import '../data/naver_geocode_client.dart';
import 'providers/parking_recommend_providers.dart';

/// 자주 찾는 대구 내 지점(로컬 목록)은 즉시 필터링해서 보여주고, 그 외 임의의
/// 주소·장소명은 네이버 지오코딩 API로 검색한다(백엔드 /search API는 주차장
/// 이름 검색용이라 목적지 검색에는 맞지 않아 쓰지 않는다). 선택하면 검색 중심만
/// 옮기고, 추천 요청은 홈 화면에서 "추천 받기"를 눌러야 실행된다.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  final _geocodeClient = NaverGeocodeClient();
  final _speech = SpeechToText();
  Timer? _debounce;

  String _query = '';
  List<DaeguLandmark> _landmarkResults = daeguSearchableLandmarks;
  List<GeocodeAddress> _addressResults = const [];
  bool _searchingAddress = false;
  bool _listening = false;

  @override
  void dispose() {
    _speech.stop();
    _controller.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  // 단말기 자체 음성인식(STT)만 쓴다 — 별도 음성 검색 API는 유료(NCP 캡차/음성,
  // 네이버 검색 API 등)라서 쓰지 않는다.
  Future<void> _toggleListening() async {
    if (_listening) {
      await _speech.stop();
      setState(() => _listening = false);
      return;
    }

    final available = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          if (mounted) setState(() => _listening = false);
        }
      },
      onError: (error) {
        if (!mounted) return;
        setState(() => _listening = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('음성 인식에 실패했습니다. 다시 시도해 주세요.')),
        );
      },
    );
    if (!available) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('이 기기에서는 음성 검색을 사용할 수 없습니다.')),
      );
      return;
    }

    setState(() => _listening = true);
    await _speech.listen(
      listenOptions: SpeechListenOptions(localeId: 'ko_KR'),
      onResult: (SpeechRecognitionResult result) {
        _controller.text = result.recognizedWords;
        _controller.selection = TextSelection.collapsed(offset: _controller.text.length);
        _onQueryChanged(result.recognizedWords);
      },
    );
  }

  void _onQueryChanged(String query) {
    final trimmed = query.trim();
    setState(() {
      _query = trimmed;
      _landmarkResults = trimmed.isEmpty
          ? daeguSearchableLandmarks
          : daeguSearchableLandmarks.where((l) => l.name.contains(trimmed)).toList();
      if (trimmed.isEmpty) {
        _addressResults = const [];
        _searchingAddress = false;
      }
    });

    _debounce?.cancel();
    if (trimmed.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 400), () => _searchAddress(trimmed));
  }

  Future<void> _searchAddress(String query) async {
    setState(() => _searchingAddress = true);
    final results = await _geocodeClient.search(query);
    if (!mounted || query != _query) return;
    setState(() {
      _addressResults = results;
      _searchingAddress = false;
    });
  }

  void _selectPoint(LatLngPoint point) {
    ref.read(searchCenterProvider.notifier).set(point);
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noResults = _query.isNotEmpty &&
        !_searchingAddress &&
        _landmarkResults.isEmpty &&
        _addressResults.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: _listening ? '듣고 있어요…' : '대구 내 주소·장소를 검색하세요',
            border: InputBorder.none,
          ),
          onChanged: _onQueryChanged,
        ),
        actions: [
          IconButton(
            icon: Icon(_listening ? Icons.mic : Icons.mic_none),
            color: _listening ? theme.colorScheme.primary : null,
            tooltip: '음성 검색',
            onPressed: _toggleListening,
          ),
        ],
      ),
      body: noResults
          ? const Center(child: Text('검색 결과가 없습니다.'))
          : ListView(
              children: [
                ..._landmarkResults.map((landmark) => ListTile(
                      leading: const Icon(Icons.place_outlined),
                      title: Text(landmark.name),
                      onTap: () => _selectPoint(landmark.point),
                    )),
                if (_searchingAddress)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_addressResults.isNotEmpty) ...[
                  if (_landmarkResults.isNotEmpty) const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text('주소 검색 결과', style: theme.textTheme.labelLarge),
                  ),
                  ..._addressResults.map((address) => ListTile(
                        leading: const Icon(Icons.location_on_outlined),
                        title: Text(address.name),
                        onTap: () => _selectPoint(address.point),
                      )),
                ],
              ],
            ),
    );
  }
}
