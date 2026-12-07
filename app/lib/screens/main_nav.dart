import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'live_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

class MainNav extends StatefulWidget {
  const MainNav({super.key});

  @override
  State<MainNav> createState() => _MainNavState();
}

class _MainNavState extends State<MainNav> {
  int _idx = 0;

  final List<Widget> _screens = const [
    HomeScreen(),
    LiveScreen(),
    HistoryScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: IndexedStack(index: _idx, children: _screens),
      bottomNavigationBar: _buildNav(),
    );
  }

  Widget _buildNav() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF111111),
        border: Border(top: BorderSide(color: Colors.white10, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              _NavItem(icon: Icons.home_rounded,       label: '홈',   index: 0, current: _idx, onTap: (i) => setState(() => _idx = i)),
              _NavItem(icon: Icons.sensors_rounded,    label: '라이브', index: 1, current: _idx, onTap: (i) => setState(() => _idx = i)),
              _NavItem(icon: Icons.bar_chart_rounded,  label: '기록',  index: 2, current: _idx, onTap: (i) => setState(() => _idx = i)),
              _NavItem(icon: Icons.settings_rounded,   label: '설정',  index: 3, current: _idx, onTap: (i) => setState(() => _idx = i)),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final int index;
  final int current;
  final ValueChanged<int> onTap;

  const _NavItem({
    required this.icon, required this.label,
    required this.index, required this.current, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final active = index == current;
    return Expanded(
      child: GestureDetector(
        onTap: () => onTap(index),
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: active
                    ? const Color(0xFFFF3B30).withValues(alpha: 0.15)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon,
                color: active ? const Color(0xFFFF3B30) : Colors.white38,
                size: 24,
              ),
            ),
            const SizedBox(height: 2),
            Text(label,
              style: TextStyle(
                color: active ? const Color(0xFFFF3B30) : Colors.white38,
                fontSize: 10,
                fontWeight: active ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
