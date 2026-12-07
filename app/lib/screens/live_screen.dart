import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/ble_service.dart';
import '../services/session_service.dart';
import '../services/tts_service.dart';
import '../widgets/pressure_map.dart';
import '../widgets/gait_phase_card.dart';

class LiveScreen extends StatefulWidget {
  const LiveScreen({super.key});

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  @override
  Widget build(BuildContext context) {
    final ble = context.watch<BleService>();
    final session = context.watch<SessionService>();
    final tts = context.read<TtsService>();
    final left  = ble.leftData;
    final right = ble.rightData;

    if (ble.isConnected) {
      tts.analyzeFeedback(left, right);
      session.onFrame(left, right);
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Row(
                children: [
                  const Text('라이브',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    )),
                  const Spacer(),
                  if (ble.isConnected)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF34C759).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: const Color(0xFF34C759).withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 6, height: 6,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFF34C759),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text('LIVE',
                            style: TextStyle(
                              color: Color(0xFF34C759),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                            )),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (!ble.isConnected)
              Expanded(child: _NotConnected())
            else
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      GaitPhaseCard(left: left, right: right),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: PressureMap(data: left,  label: '왼발')),
                          const SizedBox(width: 12),
                          Expanded(child: PressureMap(data: right, label: '오른발')),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _LiveMetrics(ble: ble, session: session),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NotConnected extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bluetooth_disabled_rounded,
              color: Colors.white12, size: 64),
          const SizedBox(height: 16),
          const Text('인솔이 연결되지 않았어요',
            style: TextStyle(color: Colors.white38, fontSize: 15)),
          const SizedBox(height: 8),
          const Text('홈 탭에서 연결해주세요',
            style: TextStyle(color: Colors.white24, fontSize: 12)),
        ],
      ),
    );
  }
}

class _LiveMetrics extends StatelessWidget {
  final BleService ble;
  final SessionService session;

  const _LiveMetrics({required this.ble, required this.session});

  @override
  Widget build(BuildContext context) {
    final left  = ble.leftData;
    final right = ble.rightData;
    final total = left.toePressure + left.midPressure + left.heelPressure +
                  right.toePressure + right.midPressure + right.heelPressure;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('실시간 지표',
            style: TextStyle(color: Colors.white38, fontSize: 11, letterSpacing: 1.5)),
          const SizedBox(height: 16),
          Row(
            children: [
              _LiveTile('총 압력', total.toString(), ''),
              _Divider(),
              _LiveTile('좌우 균형',
                _balance(left.heelRatio, right.heelRatio), ''),
              _Divider(),
              _LiveTile('착지 충격',
                _impactLabel(left.impactG, right.impactG), ''),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: Colors.white10),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _BalanceBar(
                  leftRatio: total > 0
                      ? (left.toePressure + left.midPressure + left.heelPressure) / total
                      : 0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _balance(double l, double r) {
    final diff = ((l - r) * 100).round().abs();
    if (diff < 5) return '균형';
    return diff < 15 ? '약간 편중' : '편중';
  }

  String _impactLabel(double l, double r) {
    final peak = l > r ? l : r;
    if (peak < 1.2) return '약함';
    if (peak < 2.0) return '적당';
    return '강함';
  }
}

class _LiveTile extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  const _LiveTile(this.label, this.value, this.unit);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(label,
            style: const TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 0.5)),
          const SizedBox(height: 6),
          RichText(
            text: TextSpan(
              text: value,
              style: const TextStyle(
                  color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
              children: unit.isNotEmpty
                  ? [TextSpan(
                      text: ' $unit',
                      style: const TextStyle(
                          color: Colors.white38, fontSize: 10, fontWeight: FontWeight.normal))]
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 36, color: Colors.white10);
}

class _BalanceBar extends StatelessWidget {
  final double leftRatio;
  const _BalanceBar({required this.leftRatio});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('왼발', style: TextStyle(color: Colors.white38, fontSize: 10)),
            const Text('오른발', style: TextStyle(color: Colors.white38, fontSize: 10)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 8,
            child: Row(
              children: [
                Expanded(
                  flex: (leftRatio * 100).round(),
                  child: Container(color: const Color(0xFF0A84FF)),
                ),
                Expanded(
                  flex: ((1 - leftRatio) * 100).round(),
                  child: Container(color: const Color(0xFFFF3B30)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${(leftRatio * 100).toStringAsFixed(0)}%',
              style: const TextStyle(color: Color(0xFF0A84FF), fontSize: 11, fontWeight: FontWeight.w600)),
            Text('${((1 - leftRatio) * 100).toStringAsFixed(0)}%',
              style: const TextStyle(color: Color(0xFFFF3B30), fontSize: 11, fontWeight: FontWeight.w600)),
          ],
        ),
      ],
    );
  }
}
