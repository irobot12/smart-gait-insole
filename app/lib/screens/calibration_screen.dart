import 'dart:async';
import 'package:flutter/material.dart';

class CalibrationScreen extends StatefulWidget {
  final VoidCallback onDone;
  const CalibrationScreen({super.key, required this.onDone});

  @override
  State<CalibrationScreen> createState() => _CalibrationScreenState();
}

class _CalibrationScreenState extends State<CalibrationScreen>
    with SingleTickerProviderStateMixin {
  int _step = 0; // 0=안내, 1=발들기, 2=서기, 3=완료
  int _countdown = 3;
  Timer? _timer;
  late AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  void _startCalibration() {
    setState(() { _step = 1; _countdown = 3; });
    _runCountdown(() {
      setState(() { _step = 2; _countdown = 3; });
      _runCountdown(() {
        setState(() => _step = 3);
      });
    });
  }

  void _runCountdown(VoidCallback onDone) {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_countdown <= 1) {
        t.cancel();
        onDone();
      } else {
        setState(() => _countdown--);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              const SizedBox(height: 48),
              // 상단 헤더
              Row(
                children: [
                  Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF3B30),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.tune_rounded,
                        color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Text('캘리브레이션',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    )),
                ],
              ),
              const SizedBox(height: 48),
              Expanded(child: _buildStepContent()),
              const SizedBox(height: 32),
              _buildButton(),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_step) {
      case 0:
        return _buildIntro();
      case 1:
        return _buildCountdownStep(
          icon: Icons.airline_seat_legroom_extra_rounded,
          title: '발을 들어올리세요',
          sub: '공중에 든 상태로\n유지해주세요',
          color: const Color(0xFF0A84FF),
        );
      case 2:
        return _buildCountdownStep(
          icon: Icons.accessibility_new_rounded,
          title: '편히 서주세요',
          sub: '체중을 고르게\n실어주세요',
          color: const Color(0xFF34C759),
        );
      case 3:
        return _buildDone();
      default:
        return const SizedBox();
    }
  }

  Widget _buildIntro() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('시작하기 전에',
          style: TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w900,
            height: 1.2,
          )),
        const SizedBox(height: 16),
        const Text(
          '인솔이 정확한 값을 측정하려면\n처음 한 번 캘리브레이션이 필요해요.',
          style: TextStyle(color: Colors.white54, fontSize: 15, height: 1.6),
        ),
        const SizedBox(height: 40),
        _StepGuide(number: '1', text: '인솔이 부착된 발을 들어올려요', color: const Color(0xFF0A84FF)),
        const SizedBox(height: 16),
        _StepGuide(number: '2', text: '3초 동안 유지해요', color: const Color(0xFF0A84FF)),
        const SizedBox(height: 16),
        _StepGuide(number: '3', text: '편히 서서 3초 동안 체중을 실어요', color: const Color(0xFF34C759)),
        const SizedBox(height: 16),
        _StepGuide(number: '4', text: '완료! 정확한 보행 분석 시작', color: const Color(0xFFFF3B30)),
        const Spacer(),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded,
                  color: Colors.white24, size: 18),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  '인솔 전원을 켠 직후 6초가 자동 캘리브레이션 시간이에요.',
                  style: TextStyle(color: Colors.white38, fontSize: 12, height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCountdownStep({
    required IconData icon,
    required String title,
    required String sub,
    required Color color,
  }) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedBuilder(
          animation: _pulse,
          builder: (_, __) => Container(
            width: 140, height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(
                  alpha: 0.08 + _pulse.value * 0.08),
              border: Border.all(
                color: color.withValues(alpha: 0.3 + _pulse.value * 0.3),
                width: 2,
              ),
            ),
            child: Icon(icon, color: color, size: 64),
          ),
        ),
        const SizedBox(height: 40),
        Text(title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.w800,
          )),
        const SizedBox(height: 12),
        Text(sub,
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: Colors.white54, fontSize: 15, height: 1.6)),
        const SizedBox(height: 48),
        Text('$_countdown',
          style: TextStyle(
            color: color,
            fontSize: 72,
            fontWeight: FontWeight.w900,
          )),
        const SizedBox(height: 8),
        Text('초 남음',
          style: TextStyle(color: color.withValues(alpha: 0.6), fontSize: 14)),
      ],
    );
  }

  Widget _buildDone() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 120, height: 120,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF34C759).withValues(alpha: 0.12),
            border: Border.all(
                color: const Color(0xFF34C759).withValues(alpha: 0.4), width: 2),
          ),
          child: const Icon(Icons.check_rounded,
              color: Color(0xFF34C759), size: 60),
        ),
        const SizedBox(height: 40),
        const Text('캘리브레이션 완료',
          style: TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.w800,
          )),
        const SizedBox(height: 12),
        const Text('이제 정확한 보행 분석을\n시작할 수 있어요.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white54, fontSize: 15, height: 1.6)),
      ],
    );
  }

  Widget _buildButton() {
    if (_step == 1 || _step == 2) return const SizedBox.shrink();

    final label = switch (_step) {
      0 => '캘리브레이션 시작',
      3 => '완료',
      _ => '',
    };
    final onTap = switch (_step) {
      0 => _startCalibration,
      3 => widget.onDone,
      _ => null,
    };

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          color: const Color(0xFFFF3B30),
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.center,
        child: Text(label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          )),
      ),
    );
  }
}

class _StepGuide extends StatelessWidget {
  final String number;
  final String text;
  final Color color;

  const _StepGuide({
    required this.number,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 28, height: 28,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(number,
            style: TextStyle(
              color: color, fontSize: 13, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(text,
            style: const TextStyle(color: Colors.white70, fontSize: 14)),
        ),
      ],
    );
  }
}
