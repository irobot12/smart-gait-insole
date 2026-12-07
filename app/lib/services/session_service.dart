import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/session.dart';
import '../models/insole_data.dart';

class SessionService extends ChangeNotifier {
  bool _isRecording = false;
  DateTime? _startTime;
  int _heelCount = 0;
  int _midCount = 0;
  int _forefootCount = 0;
  int _stepCount = 0;
  GaitPhase _lastPhase = GaitPhase.swing;

  List<SessionSummary> _history = [];

  bool get isRecording => _isRecording;
  List<SessionSummary> get history => _history;
  int get stepCount => _stepCount;

  Duration get elapsed =>
      _startTime != null ? DateTime.now().difference(_startTime!) : Duration.zero;

  Future<void> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('sessions') ?? [];
    _history = raw
        .map((s) => SessionSummary.fromJson(jsonDecode(s)))
        .toList()
      ..sort((a, b) => b.startTime.compareTo(a.startTime));
    notifyListeners();
  }

  void startSession() {
    _startTime = DateTime.now();
    _heelCount = _midCount = _forefootCount = _stepCount = 0;
    _lastPhase = GaitPhase.swing;
    _isRecording = true;
    notifyListeners();
  }

  void onFrame(InsoleData left, InsoleData right) {
    if (!_isRecording) return;

    // 착지 카운트 (swing → strike 전환 감지)
    for (final data in [left, right]) {
      if (_lastPhase == GaitPhase.swing) {
        switch (data.phase) {
          case GaitPhase.heelStrike:     _heelCount++;     _stepCount++; break;
          case GaitPhase.midStrike:      _midCount++;      _stepCount++; break;
          case GaitPhase.forefootStrike: _forefootCount++; _stepCount++; break;
          default: break;
        }
      }
      _lastPhase = data.phase;
    }
    notifyListeners();
  }

  Future<SessionSummary?> stopSession() async {
    if (!_isRecording || _startTime == null) return null;

    final elapsed = DateTime.now().difference(_startTime!);
    final cadence = elapsed.inSeconds > 0
        ? _stepCount / elapsed.inSeconds * 60
        : 0.0;

    final session = SessionSummary(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      startTime: _startTime!,
      endTime: DateTime.now(),
      heelCount: _heelCount,
      midCount: _midCount,
      forefootCount: _forefootCount,
      avgCadence: cadence,
    );

    _history.insert(0, session);
    await _saveHistory();

    _isRecording = false;
    _startTime = null;
    notifyListeners();
    return session;
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'sessions',
      _history.take(50).map((s) => jsonEncode(s.toJson())).toList(),
    );
  }

  Future<void> clearHistory() async {
    _history.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('sessions');
    notifyListeners();
  }
}
