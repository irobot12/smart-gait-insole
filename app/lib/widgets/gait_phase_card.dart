import 'package:flutter/material.dart';
import '../models/insole_data.dart';

class GaitPhaseCard extends StatelessWidget {
  final InsoleData left;
  final InsoleData right;

  const GaitPhaseCard({super.key, required this.left, required this.right});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('보행 위상',
            style: TextStyle(color: Colors.white38, fontSize: 11, letterSpacing: 1.5)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _PhaseItem('왼발', left.phase)),
              const SizedBox(width: 12),
              Expanded(child: _PhaseItem('오른발', right.phase)),
            ],
          ),
        ],
      ),
    );
  }
}

class _PhaseItem extends StatelessWidget {
  final String foot;
  final GaitPhase phase;

  const _PhaseItem(this.foot, this.phase);

  Color get _color {
    switch (phase) {
      case GaitPhase.swing:          return Colors.white24;
      case GaitPhase.heelStrike:     return const Color(0xFFFF3B30);
      case GaitPhase.midStrike:      return const Color(0xFF34C759);
      case GaitPhase.forefootStrike: return const Color(0xFFFF9F0A);
      case GaitPhase.footFlat:       return const Color(0xFF0A84FF);
      case GaitPhase.toeOff:         return const Color(0xFFBF5AF2);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _color.withValues(alpha: 0.4), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(foot,
            style: const TextStyle(color: Colors.white38, fontSize: 11, letterSpacing: 0.5)),
          const SizedBox(height: 6),
          Text(phase.labelKo,
            style: TextStyle(color: _color, fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
