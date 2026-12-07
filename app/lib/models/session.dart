import 'insole_data.dart';

class SessionSummary {
  final String id;
  final DateTime startTime;
  final DateTime endTime;
  final int heelCount;
  final int midCount;
  final int forefootCount;
  final double avgCadence; // steps/min

  SessionSummary({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.heelCount,
    required this.midCount,
    required this.forefootCount,
    required this.avgCadence,
  });

  Duration get duration => endTime.difference(startTime);

  int get totalStrikes => heelCount + midCount + forefootCount;

  GaitPhase get dominantStrike {
    if (totalStrikes == 0) return GaitPhase.swing;
    if (heelCount >= midCount && heelCount >= forefootCount) return GaitPhase.heelStrike;
    if (forefootCount >= midCount) return GaitPhase.forefootStrike;
    return GaitPhase.midStrike;
  }

  String get dominantLabel {
    switch (dominantStrike) {
      case GaitPhase.heelStrike:     return '힐 스트라이크';
      case GaitPhase.midStrike:      return '미드풋';
      case GaitPhase.forefootStrike: return '포어풋';
      default:                        return '-';
    }
  }

  String get durationLabel {
    final m = duration.inMinutes;
    final s = duration.inSeconds % 60;
    return '$m분 ${s.toString().padLeft(2, '0')}초';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'startTime': startTime.toIso8601String(),
    'endTime': endTime.toIso8601String(),
    'heelCount': heelCount,
    'midCount': midCount,
    'forefootCount': forefootCount,
    'avgCadence': avgCadence,
  };

  factory SessionSummary.fromJson(Map<String, dynamic> j) => SessionSummary(
    id: j['id'],
    startTime: DateTime.parse(j['startTime']),
    endTime: DateTime.parse(j['endTime']),
    heelCount: j['heelCount'],
    midCount: j['midCount'],
    forefootCount: j['forefootCount'],
    avgCadence: j['avgCadence'],
  );
}
