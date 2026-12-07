import 'package:flutter_tts/flutter_tts.dart';
import '../models/insole_data.dart';

class TtsService {
  final FlutterTts _tts = FlutterTts();
  bool _enabled = true;
  DateTime _lastSpoke = DateTime.fromMillisecondsSinceEpoch(0);

  // 같은 메시지 반복 방지용
  String _lastMsg = '';

  Future<void> init() async {
    await _tts.setLanguage('ko-KR');
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.awaitSpeakCompletion(true);
  }

  void setEnabled(bool v) => _enabled = v;

  Future<void> speak(String msg, {int cooldownSec = 10}) async {
    if (!_enabled) return;
    final now = DateTime.now();
    if (msg == _lastMsg &&
        now.difference(_lastSpoke).inSeconds < cooldownSec) return;
    _lastMsg = msg;
    _lastSpoke = now;
    await _tts.speak(msg);
  }

  // 보행 패턴 분석 후 피드백
  void analyzeFeedback(InsoleData left, InsoleData right) {
    // 착지 충격이 강한 경우 — 가장 우선 경고 (부상 위험과 직결)
    if (left.impactG > 2.2 || right.impactG > 2.2) {
      speak('착지 충격이 강해요. 좀 더 부드럽게 디뎌보세요.', cooldownSec: 15);
      return;
    }

    // 뒤꿈치 착지 경고
    if (left.phase == GaitPhase.heelStrike ||
        right.phase == GaitPhase.heelStrike) {
      speak('뒤꿈치 착지가 감지됐어요. 미드풋으로 착지해보세요.');
      return;
    }

    // 좌우 불균형 — 양발이 동시에 접지 중일 때만 비교 (서로 다른 보행 위상끼리 비교하면
    // 항상 큰 차이가 나서 오탐이 잦음), 임계값도 더 보수적으로
    final bothGrounded = left.heelContact && right.heelContact;
    final diff = (left.heelRatio - right.heelRatio).abs();
    if (bothGrounded && diff > 0.5) {
      speak('좌우 압력 불균형이 감지됐어요.', cooldownSec: 20);
      return;
    }
  }
}
