import 'dart:typed_data';

enum GaitPhase {
  swing,
  heelStrike,
  midStrike,
  forefootStrike,
  footFlat,
  toeOff,
}

extension GaitPhaseExt on GaitPhase {
  String get labelKo {
    switch (this) {
      case GaitPhase.swing:          return '스윙';
      case GaitPhase.heelStrike:     return '뒤꿈치 착지';
      case GaitPhase.midStrike:      return '미드풋 착지';
      case GaitPhase.forefootStrike: return '앞꿈치 착지';
      case GaitPhase.footFlat:       return '발 전체 접지';
      case GaitPhase.toeOff:         return 'Toe-off';
    }
  }
}

// BlePacket 구조 (32 bytes, little-endian)
// offset  size  field
//   0      1    foot (0=L, 1=R)
//   1      1    seq
//   2      4    t (millis)
//   6     12    fsr[6] (uint16 × 6)
//  18      2    ay (int16, ×1000 mg)
//  20      2    az (int16, ×1000 mg)
//  22      2    gx (int16, ×10 dps)
//  24      2    gy (int16, ×10 dps)
//  26      1    phase
//  27      1    flags (bit0=toe, bit1=mid, bit2=heel)
//  28      2    impact (uint16, ×100 g) — 착지 충격 강도
//  30      2    wobble (uint16, ×10 dps) — 흔들림(각속도 표준편차)
// 총 32 bytes (패딩 없음)

class InsoleData {
  final String foot;
  final int seq;
  final List<int> raw;
  final int toePressure;
  final int midPressure;
  final int heelPressure;
  final double toeRatio;
  final double midRatio;
  final double heelRatio;
  final bool toeContact;
  final bool midContact;
  final bool heelContact;
  final GaitPhase phase;
  final double ay, az, gx, gy;
  final double impactG;  // 착지 충격 강도 (g)
  final double wobble;   // 흔들림 (dps 표준편차)
  final DateTime timestamp;

  const InsoleData({
    required this.foot,
    required this.seq,
    required this.raw,
    required this.toePressure,
    required this.midPressure,
    required this.heelPressure,
    required this.toeRatio,
    required this.midRatio,
    required this.heelRatio,
    required this.toeContact,
    required this.midContact,
    required this.heelContact,
    required this.phase,
    required this.ay,
    required this.az,
    required this.gx,
    required this.gy,
    required this.impactG,
    required this.wobble,
    required this.timestamp,
  });

  factory InsoleData.fromBytes(List<int> bytes) {
    if (bytes.length < 32) throw FormatException('패킷 크기 오류: ${bytes.length}');
    final bd = ByteData.sublistView(Uint8List.fromList(bytes));

    final foot  = bytes[0] == 0 ? 'L' : 'R';
    final seq   = bytes[1];
    final fsr   = List.generate(6, (i) => bd.getUint16(6 + i * 2, Endian.little));
    final toe   = fsr[0] + fsr[1];
    final mid   = fsr[2] + fsr[3];
    final heel  = fsr[4] + fsr[5];
    final total = (toe + mid + heel).toDouble();
    final ay    = bd.getInt16(18, Endian.little) / 1000.0;
    final az    = bd.getInt16(20, Endian.little) / 1000.0;
    final gx    = bd.getInt16(22, Endian.little) / 10.0;
    final gy    = bd.getInt16(24, Endian.little) / 10.0;
    final phase  = GaitPhase.values[bytes[26].clamp(0, 5)];
    final flags  = bytes[27];
    final impact = bd.getUint16(28, Endian.little) / 100.0;
    final wobble = bd.getUint16(30, Endian.little) / 10.0;

    return InsoleData(
      foot: foot, seq: seq, raw: fsr,
      toePressure: toe, midPressure: mid, heelPressure: heel,
      toeRatio:  total > 0 ? toe  / total : 0,
      midRatio:  total > 0 ? mid  / total : 0,
      heelRatio: total > 0 ? heel / total : 0,
      toeContact:  (flags & 0x01) != 0,
      midContact:  (flags & 0x02) != 0,
      heelContact: (flags & 0x04) != 0,
      phase: phase,
      ay: ay, az: az, gx: gx, gy: gy,
      impactG: impact, wobble: wobble,
      timestamp: DateTime.now(),
    );
  }

  static InsoleData empty(String foot) => InsoleData(
    foot: foot, seq: 0,
    raw: List.filled(6, 0),
    toePressure: 0, midPressure: 0, heelPressure: 0,
    toeRatio: 0, midRatio: 0, heelRatio: 0,
    toeContact: false, midContact: false, heelContact: false,
    phase: GaitPhase.swing,
    ay: 0, az: 0, gx: 0, gy: 0,
    impactG: 0, wobble: 0,
    timestamp: DateTime.now(),
  );
}
