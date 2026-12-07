import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/ble_service.dart';
import '../services/tts_service.dart';
import 'onboarding_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _ttsEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final tts = context.read<TtsService>();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _ttsEnabled = prefs.getBool('tts_enabled') ?? true);
    tts.setEnabled(_ttsEnabled);
  }

  Future<void> _setTts(bool v) async {
    setState(() => _ttsEnabled = v);
    context.read<TtsService>().setEnabled(v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('tts_enabled', v);
  }

  @override
  Widget build(BuildContext context) {
    final ble = context.watch<BleService>();

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Text('설정',
                style: TextStyle(
                  color: Colors.white, fontSize: 22,
                  fontWeight: FontWeight.w900, letterSpacing: 1)),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  _Section('디바이스'),
                  _BleCard(ble: ble),
                  const SizedBox(height: 8),
                  _ToggleCard(
                    icon: Icons.swap_horiz_rounded,
                    color: const Color(0xFFFF9F0A),
                    title: '좌우 발 바꾸기',
                    sub: '인솔이 반대 발에 부착된 경우',
                    value: ble.isSwapped,
                    onChanged: (_) => ble.toggleSwap(),
                  ),
                  const SizedBox(height: 8),
                  _InfoCard(
                    icon: Icons.tune_rounded,
                    color: const Color(0xFF0A84FF),
                    title: '센서 재캘리브레이션',
                    sub: ble.isConnected ? '발 들기 → 서기 순서로 다시 측정해요' : '먼저 인솔을 연결해주세요',
                    onTap: ble.isConnected
                        ? () async {
                            await ble.requestRecalibration();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('재캘리브레이션을 시작했어요. 인솔의 안내에 따라주세요.')),
                              );
                            }
                          }
                        : null,
                  ),
                  const SizedBox(height: 20),
                  _Section('사운드'),
                  _ToggleCard(
                    icon: Icons.volume_up_rounded,
                    color: const Color(0xFF0A84FF),
                    title: '음성 피드백',
                    sub: '달리는 중 실시간 코칭 음성',
                    value: _ttsEnabled,
                    onChanged: _setTts,
                  ),
                  const SizedBox(height: 20),
                  _Section('앱 정보'),
                  _InfoCard(
                    icon: Icons.info_outline_rounded,
                    color: Colors.white38,
                    title: '온보딩 다시 보기',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const OnboardingScreen())),
                  ),
                  const SizedBox(height: 8),
                  _InfoCard(
                    icon: Icons.code_rounded,
                    color: Colors.white38,
                    title: 'Smart Insole v1.0.0',
                    sub: 'ESP32 BLE • NimBLE-Arduino',
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String text;
  const _Section(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(text.toUpperCase(),
        style: const TextStyle(
            color: Colors.white38, fontSize: 11, letterSpacing: 1.5)),
    );
  }
}

class _BleCard extends StatelessWidget {
  final BleService ble;
  const _BleCard({required this.ble});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _BleRow(
            foot: '왼발',
            connected: ble.leftData.foot == 'L' && ble.isConnected,
          ),
          const Divider(height: 1, color: Colors.white10, indent: 56),
          _BleRow(
            foot: '오른발',
            connected: ble.rightData.foot == 'R' && ble.isConnected,
          ),
          const Divider(height: 1, color: Colors.white10),
          ListTile(
            onTap: ble.isConnected ? () => ble.disconnect() : () => ble.startScan(),
            leading: Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: (ble.isConnected
                        ? const Color(0xFFFF3B30)
                        : const Color(0xFF0A84FF))
                    .withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                ble.isConnected
                    ? Icons.bluetooth_disabled_rounded
                    : Icons.bluetooth_searching_rounded,
                color: ble.isConnected
                    ? const Color(0xFFFF3B30)
                    : const Color(0xFF0A84FF),
                size: 18,
              ),
            ),
            title: Text(
              ble.isConnected ? '연결 해제' : '인솔 스캔',
              style: TextStyle(
                color: ble.isConnected
                    ? const Color(0xFFFF3B30)
                    : const Color(0xFF0A84FF),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BleRow extends StatelessWidget {
  final String foot;
  final bool connected;
  const _BleRow({required this.foot, required this.connected});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: Colors.white10,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.sensors_rounded, color: Colors.white54, size: 18),
      ),
      title: Text('SmartInsole-${foot == '왼발' ? 'L' : 'R'}',
        style: const TextStyle(color: Colors.white, fontSize: 14)),
      subtitle: Text(foot, style: const TextStyle(color: Colors.white38, fontSize: 12)),
      trailing: Container(
        width: 8, height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: connected ? const Color(0xFF34C759) : Colors.white24,
        ),
      ),
    );
  }
}

class _ToggleCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleCard({
    required this.icon, required this.color, required this.title,
    required this.sub, required this.value, required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        leading: Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        title: Text(title,
          style: const TextStyle(color: Colors.white, fontSize: 14)),
        subtitle: Text(sub,
          style: const TextStyle(color: Colors.white38, fontSize: 12)),
        trailing: Switch(
          value: value,
          onChanged: onChanged,
          activeColor: const Color(0xFFFF3B30),
          inactiveTrackColor: Colors.white12,
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? sub;
  final VoidCallback? onTap;

  const _InfoCard({
    required this.icon, required this.color, required this.title,
    this.sub, this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        title: Text(title,
          style: const TextStyle(color: Colors.white, fontSize: 14)),
        subtitle: sub != null
            ? Text(sub!, style: const TextStyle(color: Colors.white38, fontSize: 12))
            : null,
        trailing: onTap != null
            ? const Icon(Icons.arrow_forward_ios_rounded,
                color: Colors.white24, size: 14)
            : null,
      ),
    );
  }
}
