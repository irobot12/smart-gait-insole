import 'package:flutter/material.dart';
import '../models/insole_data.dart';

class PressureMap extends StatelessWidget {
  final InsoleData data;
  final String label;

  const PressureMap({super.key, required this.data, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Text(label,
            style: const TextStyle(
              color: Colors.white38, fontSize: 11, letterSpacing: 1.5)),
          const SizedBox(height: 12),
          AspectRatio(
            aspectRatio: 0.52,
            child: CustomPaint(painter: _HeatmapPainter(data)),
          ),
          const SizedBox(height: 14),
          _GradientLegend(),
        ],
      ),
    );
  }
}

class _GradientLegend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text('낮음', style: TextStyle(color: Colors.white24, fontSize: 9)),
        const SizedBox(width: 6),
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF34C759),
                  Color(0xFFFFD60A),
                  Color(0xFFFF9F0A),
                  Color(0xFFFF3B30),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        const Text('높음', style: TextStyle(color: Colors.white24, fontSize: 9)),
      ],
    );
  }
}

class _HeatmapPainter extends CustomPainter {
  final InsoleData data;
  const _HeatmapPainter(this.data);

  // 실제 관찰된 최대 압력값에 맞춰 색상 스케일을 자동으로 키움
  // (센서 raw 범위가 기기마다 달라 고정값으로는 항상 초록만 찍히는 문제 방지)
  static double _scaleMax = 800.0;

  // 센서 위치 (x, y) 정규화 0~1 — 위=앞꿈치, 아래=뒷꿈치
  // 인덱스: [0]=toe_med, [1]=toe_lat, [2]=mid_med, [3]=mid_lat, [4]=heel_med, [5]=heel_lat
  static const _positions = [
    Offset(0.30, 0.10),  // toe medial  (엄지 쪽)
    Offset(0.62, 0.13),  // toe lateral (새끼 쪽)
    Offset(0.28, 0.44),  // mid medial
    Offset(0.62, 0.42),  // mid lateral
    Offset(0.38, 0.76),  // heel medial
    Offset(0.58, 0.76),  // heel lateral
  ];

  // 압력 0~4095 → 색상 (투명 → 초록 → 노랑 → 빨강)
  Color _pressureColor(int raw, double alpha) {
    if (raw <= 0) return Colors.transparent;
    final t = (raw / _scaleMax).clamp(0.0, 1.0);
    Color c;
    if (t < 0.33) {
      c = Color.lerp(const Color(0xFF34C759), const Color(0xFFFFD60A), t / 0.33)!;
    } else if (t < 0.66) {
      c = Color.lerp(const Color(0xFFFFD60A), const Color(0xFFFF9F0A), (t - 0.33) / 0.33)!;
    } else {
      c = Color.lerp(const Color(0xFFFF9F0A), const Color(0xFFFF3B30), (t - 0.66) / 0.34)!;
    }
    return c.withValues(alpha: alpha * t.clamp(0.3, 1.0));
  }

  Path _buildFootPath(Size s) {
    final w = s.width;
    final h = s.height;
    return Path()
      ..moveTo(w * 0.28, 0)
      ..quadraticBezierTo(w * 0.90, 0, w * 0.94, h * 0.13)
      ..lineTo(w * 0.94, h * 0.70)
      ..quadraticBezierTo(w * 0.90, h, w * 0.50, h)
      ..quadraticBezierTo(w * 0.10, h, w * 0.06, h * 0.77)
      ..lineTo(w * 0.06, h * 0.28)
      ..quadraticBezierTo(w * 0.06, 0, w * 0.28, 0)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final footPath = _buildFootPath(size);

    // 발 배경
    canvas.drawPath(
      footPath,
      Paint()..color = const Color(0xFF0D0D0D),
    );

    // 발 외곽
    canvas.drawPath(
      footPath,
      Paint()
        ..color = Colors.white10
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 클리핑
    canvas.save();
    canvas.clipPath(footPath);

    // 각 센서 히트맵 블롭
    for (int i = 0; i < 6; i++) {
      final raw = data.raw[i];
      if (raw <= 0) continue;

      final pos = _positions[i];
      final center = Offset(w * pos.dx, h * pos.dy);

      // 블롭 반지름 — 발 크기 대비 적당히
      final radius = w * 0.55;

      if (raw > _scaleMax) _scaleMax = raw * 1.05;
      final t = (raw / _scaleMax).clamp(0.0, 1.0);
      final Color centerColor;
      if (t < 0.33) {
        centerColor = Color.lerp(
            const Color(0xFF34C759), const Color(0xFFFFD60A), t / 0.33)!;
      } else if (t < 0.66) {
        centerColor = Color.lerp(
            const Color(0xFFFFD60A), const Color(0xFFFF9F0A), (t - 0.33) / 0.33)!;
      } else {
        centerColor = Color.lerp(
            const Color(0xFFFF9F0A), const Color(0xFFFF3B30), (t - 0.66) / 0.34)!;
      }

      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            centerColor.withValues(alpha: 0.85 * t.clamp(0.2, 1.0)),
            centerColor.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius))
        ..blendMode = BlendMode.screen;

      canvas.drawCircle(center, radius, paint);
    }

    canvas.restore();

    // 센서 위치 점 표시
    for (int i = 0; i < 6; i++) {
      final pos = _positions[i];
      final center = Offset(w * pos.dx, h * pos.dy);
      final raw = data.raw[i];
      final active = raw > 50;

      canvas.drawCircle(
        center,
        active ? 5 : 3,
        Paint()
          ..color = active ? Colors.white.withValues(alpha: 0.6) : Colors.white12
          ..style = PaintingStyle.fill,
      );
      if (active) {
        canvas.drawCircle(
          center, 5,
          Paint()
            ..color = Colors.white30
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_HeatmapPainter old) {
    for (int i = 0; i < 6; i++) {
      if (old.data.raw[i] != data.raw[i]) return true;
    }
    return false;
  }
}
