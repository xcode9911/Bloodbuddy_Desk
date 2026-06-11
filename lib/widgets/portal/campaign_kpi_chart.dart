import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';

class CampaignKpiChart extends StatelessWidget {
  const CampaignKpiChart({
    super.key,
    required this.attendees,
    required this.unitsCollected,
    required this.donorGoalHit,
    required this.unitGoalHit,
    required this.liveCampaigns,
  });

  final int attendees;
  final int unitsCollected;
  final double donorGoalHit;
  final double unitGoalHit;
  final int liveCampaigns;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _DonutChart(
                title: 'Donor Goal',
                centerLabel: '${donorGoalHit.toStringAsFixed(0)}%',
                sections: _goalSections(
                  donorGoalHit,
                  const Color(0xFFD11B31),
                  const Color(0xFFFECDD3),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _DonutChart(
                title: 'Unit Goal',
                centerLabel: '${unitGoalHit.toStringAsFixed(0)}%',
                sections: _goalSections(
                  unitGoalHit,
                  const Color(0xFF7C3AED),
                  const Color(0xFFEDE9FE),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _OverviewPie(
          attendees: attendees,
          unitsCollected: unitsCollected,
          liveCampaigns: liveCampaigns,
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            _LegendDot(
              color: const Color(0xFFD11B31),
              label: 'Attendees ($attendees)',
            ),
            _LegendDot(
              color: const Color(0xFF2563EB),
              label: 'Units ($unitsCollected)',
            ),
            _LegendDot(
              color: const Color(0xFF7C3AED),
              label: 'Live campaigns ($liveCampaigns)',
            ),
          ],
        ),
      ],
    );
  }

  List<PieChartSectionData> _goalSections(
    double hit,
    Color achieved,
    Color remaining,
  ) {
    final achievedVal = hit.clamp(0, 100).toDouble();
    final remainingVal = (100 - achievedVal).clamp(0, 100).toDouble();
    if (achievedVal <= 0 && remainingVal <= 0) {
      return [
        PieChartSectionData(
          value: 1,
          color: remaining,
          radius: 42,
          showTitle: false,
        ),
      ];
    }
    return [
      PieChartSectionData(
        value: achievedVal == 0 ? 0.001 : achievedVal,
        color: achieved,
        radius: 46,
        showTitle: false,
      ),
      PieChartSectionData(
        value: remainingVal == 0 ? 0.001 : remainingVal,
        color: remaining,
        radius: 42,
        showTitle: false,
      ),
    ];
  }
}

class _DonutChart extends StatelessWidget {
  const _DonutChart({
    required this.title,
    required this.centerLabel,
    required this.sections,
  });

  final String title;
  final String centerLabel;
  final List<PieChartSectionData> sections;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 130,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 36,
                  sections: sections,
                  startDegreeOffset: -90,
                ),
              ),
              Text(
                centerLabel,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OverviewPie extends StatelessWidget {
  const _OverviewPie({
    required this.attendees,
    required this.unitsCollected,
    required this.liveCampaigns,
  });

  final int attendees;
  final int unitsCollected;
  final int liveCampaigns;

  @override
  Widget build(BuildContext context) {
    final a = attendees.toDouble();
    final u = unitsCollected.toDouble();
    final c = liveCampaigns.toDouble();
    final total = a + u + c;

    final sections = total <= 0
        ? [
            PieChartSectionData(
              value: 1,
              color: const Color(0xFFF3F4F6),
              radius: 52,
              title: '',
            ),
          ]
        : [
            PieChartSectionData(
              value: a == 0 ? 0.001 : a,
              color: const Color(0xFFD11B31),
              radius: 52,
              title: a > 0 ? '${a.toInt()}' : '',
              titleStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            PieChartSectionData(
              value: u == 0 ? 0.001 : u,
              color: const Color(0xFF2563EB),
              radius: 48,
              title: u > 0 ? '${u.toInt()}' : '',
              titleStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            PieChartSectionData(
              value: c == 0 ? 0.001 : c,
              color: const Color(0xFF7C3AED),
              radius: 44,
              title: c > 0 ? '${c.toInt()}' : '',
              titleStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Campaign Overview',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 160,
          child: PieChart(
            PieChartData(
              sectionsSpace: 3,
              centerSpaceRadius: 0,
              sections: sections,
              startDegreeOffset: -90,
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
