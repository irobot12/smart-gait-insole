import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/ble_service.dart';
import '../services/session_service.dart';
import '../models/session.dart';
import 'calibration_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SessionService>().loadHistory();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ble = context.watch<BleService>();
    final session = context.watch<SessionService>();

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeader()),
            SliverToBoxAdapter(child: _buildConnectionCard(ble)),
            SliverToBoxAdapter(child: _buildSessionButton(ble, session)),
            SliverToBoxAdapter(child: _buildLastSession(session)),
            SliverToBoxAdapter(child: _buildTips()),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final hour = DateTime.now().hour;
    final greeting = hour < 12 ? '좋은 아침이에요' : hour < 18 ? '좋은 오후에요' : '좋은 저녁이에요';
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF3B30),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.directions_run_rounded,
                    color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              const Text('INSOLE',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                )),
            ],
          ),
          const SizedBox(height: 28),
          Text(greeting,
            style: const TextStyle(color: Colors.white38, fontSize: 14)),
          const SizedBox(height: 4),
          const Text('오늘도 잘 달려볼까요?',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              height: 1.2,
            )),
        ],
      ),
    );
  }

  Widget _buildConnectionCard(BleService ble) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: GestureDetector(
        onTap: ble.isConnected
            ? () => ble.disconnect()
            : () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CalibrationScreen(
                      onDone: () {
                        Navigator.of(context).pop();
                        ble.startScan();
                      },
                    ),
                  ),
                ),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: ble.isConnected
                ? const LinearGradient(
                    colors: [Color(0xFF1A2A1A), Color(0xFF1A1A1A)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight)
                : const LinearGradient(
                    colors: [Color(0xFF2A1A1A), Color(0xFF1A1A1A)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: ble.isConnected
                  ? const Color(0xFF34C759).withValues(alpha: 0.3)
                  : Colors.white12,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48, height: 48,
                decoration: BoxDecoration(
                  color: (ble.isConnected
                          ? const Color(0xFF34C759)
                          : const Color(0xFFFF3B30))
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  ble.isConnected
                      ? Icons.bluetooth_connected_rounded
                      : Icons.bluetooth_searching_rounded,
                  color: ble.isConnected
                      ? const Color(0xFF34C759)
                      : const Color(0xFFFF3B30),
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ble.isConnected ? '인솔 연결됨' : '인솔 연결하기',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      ble.isConnected
                          ? ble.statusMsg
                          : '탭하여 BlE 스캔 시작',
                      style: const TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(
                ble.isConnected ? Icons.check_circle_rounded : Icons.arrow_forward_ios_rounded,
                color: ble.isConnected ? const Color(0xFF34C759) : Colors.white24,
                size: ble.isConnected ? 22 : 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSessionButton(BleService ble, SessionService session) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: GestureDetector(
        onTap: ble.isConnected
            ? () {
                if (session.isRecording) {
                  session.stopSession();
                } else {
                  session.startSession();
                }
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          height: 64,
          decoration: BoxDecoration(
            color: ble.isConnected
                ? (session.isRecording
                    ? const Color(0xFFFF3B30)
                    : const Color(0xFFFF3B30))
                : const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                session.isRecording
                    ? Icons.stop_rounded
                    : Icons.play_arrow_rounded,
                color: ble.isConnected ? Colors.white : Colors.white24,
                size: 28,
              ),
              const SizedBox(width: 10),
              Text(
                session.isRecording
                    ? '세션 중지  ${_fmtDur(session.elapsed)}'
                    : '세션 시작',
                style: TextStyle(
                  color: ble.isConnected ? Colors.white : Colors.white24,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _fmtDur(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _buildLastSession(SessionService session) {
    if (session.history.isEmpty) return const SizedBox.shrink();
    final last = session.history.first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('마지막 세션',
            style: TextStyle(color: Colors.white38, fontSize: 12, letterSpacing: 1)),
          const SizedBox(height: 12),
          _SessionCard(session: last),
        ],
      ),
    );
  }

  Widget _buildTips() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFFF9F0A).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.lightbulb_rounded,
                  color: Color(0xFFFF9F0A), size: 20),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Text(
                '미드풋 착지는 부상 위험을 줄이고\n러닝 효율을 높여줘요.',
                style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  final SessionSummary session;
  const _SessionCard({required this.session});

  Color get _strikeColor {
    switch (session.dominantStrike) {
      case _  when session.dominantStrike.name == 'heelStrike': return const Color(0xFFFF3B30);
      case _  when session.dominantStrike.name == 'midStrike':  return const Color(0xFF34C759);
      default: return const Color(0xFFFF9F0A);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${session.startTime.month}/${session.startTime.day} ${session.startTime.hour.toString().padLeft(2, '0')}:${session.startTime.minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _strikeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(session.dominantLabel,
                  style: TextStyle(color: _strikeColor, fontSize: 11, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _Metric('시간', session.durationLabel),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  const _Metric(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
            style: const TextStyle(
                color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(label,
            style: const TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 0.5)),
        ],
      ),
    );
  }
}
