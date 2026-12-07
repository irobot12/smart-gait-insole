import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/session_service.dart';
import '../models/session.dart';
import '../models/insole_data.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionService>();

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Row(
                children: [
                  const Text('기록',
                    style: TextStyle(
                      color: Colors.white, fontSize: 22,
                      fontWeight: FontWeight.w900, letterSpacing: 1)),
                  const Spacer(),
                  if (session.history.isNotEmpty)
                    GestureDetector(
                      onTap: () => _confirmClear(context, session),
                      child: const Text('전체 삭제',
                        style: TextStyle(color: Colors.white38, fontSize: 12)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (session.history.isEmpty)
              const Expanded(child: _EmptyHistory())
            else ...[
              if (session.history.isNotEmpty) _buildSummaryBar(session),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  itemCount: session.history.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _HistoryCard(session: session.history[i]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryBar(SessionService service) {
    final total = service.history.length;
    final heel = service.history.where((s) => s.dominantStrike == GaitPhase.heelStrike).length;
    final mid  = service.history.where((s) => s.dominantStrike == GaitPhase.midStrike).length;
    final fore = service.history.where((s) => s.dominantStrike == GaitPhase.forefootStrike).length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            _SummaryTile('총 세션', '$total회'),
            _SummaryTile('힐', '$heel회', color: const Color(0xFFFF3B30)),
            _SummaryTile('미드', '$mid회', color: const Color(0xFF34C759)),
            _SummaryTile('포어', '$fore회', color: const Color(0xFFFF9F0A)),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, SessionService service) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('기록 삭제', style: TextStyle(color: Colors.white)),
        content: const Text('모든 세션 기록을 삭제할까요?',
            style: TextStyle(color: Colors.white54)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
              child: const Text('취소', style: TextStyle(color: Colors.white38))),
          TextButton(onPressed: () => Navigator.pop(context, true),
              child: const Text('삭제', style: TextStyle(color: Color(0xFFFF3B30)))),
        ],
      ),
    );
    if (ok == true) service.clearHistory();
  }
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryTile(this.label, this.value,
      {this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
            style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10)),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final SessionSummary session;
  const _HistoryCard({required this.session});

  Color get _color {
    switch (session.dominantStrike) {
      case GaitPhase.heelStrike:     return const Color(0xFFFF3B30);
      case GaitPhase.midStrike:      return const Color(0xFF34C759);
      case GaitPhase.forefootStrike: return const Color(0xFFFF9F0A);
      default:                        return Colors.white38;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: _color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.directions_run_rounded, color: _color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(session.dominantLabel,
                      style: TextStyle(
                          color: _color, fontSize: 13, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    Text(
                      '${session.startTime.month}/${session.startTime.day}  '
                      '${session.startTime.hour.toString().padLeft(2, '0')}:'
                      '${session.startTime.minute.toString().padLeft(2, '0')}',
                      style: const TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _Tag(Icons.timer_rounded, session.durationLabel),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Tag(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Colors.white24, size: 12),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(color: Colors.white38, fontSize: 11)),
      ],
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.history_rounded, color: Colors.white12, size: 64),
          const SizedBox(height: 16),
          const Text('아직 기록이 없어요',
              style: TextStyle(color: Colors.white38, fontSize: 15)),
          const SizedBox(height: 8),
          const Text('세션을 시작하고 달려보세요!',
              style: TextStyle(color: Colors.white24, fontSize: 12)),
        ],
      ),
    );
  }
}
