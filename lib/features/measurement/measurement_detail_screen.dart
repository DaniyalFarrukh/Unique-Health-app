import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/models/scale_models.dart';
import '../../core/services/bia_calculator.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/health_widgets.dart';
import 'deep_report_screen.dart';

class MeasurementDetailScreen extends ConsumerStatefulWidget {
  const MeasurementDetailScreen({
    super.key,
    required this.measurement,
    this.initialMetricKey,
  });

  final BodyMeasurement measurement;
  final String? initialMetricKey;

  @override
  ConsumerState<MeasurementDetailScreen> createState() =>
      _MeasurementDetailScreenState();
}

class _MeasurementDetailScreenState
    extends ConsumerState<MeasurementDetailScreen> {
  late int _selectedIndex;
  late ScrollController _tabScroll;

  @override
  void initState() {
    super.initState();
    _selectedIndex = 0;
    _tabScroll = ScrollController();
  }

  @override
  void dispose() {
    _tabScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final insights = BiaCalculator.buildInsights(
      widget.measurement,
      state.activeProfile,
      state.unit,
    );

    if (widget.initialMetricKey != null && _selectedIndex == 0) {
      final idx =
          insights.indexWhere((i) => i.keyId == widget.initialMetricKey);
      if (idx >= 0) {
        _selectedIndex = idx;
      }
    }

    final safeIndex = _selectedIndex.clamp(0, insights.length - 1);
    final active = insights[safeIndex];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Data details'),
        actions: [
          IconButton(
            tooltip: '8-Electrode Deep Report',
            icon: const Icon(Icons.assignment_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      DeepReportScreen(measurement: widget.measurement),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Top horizontal metric tab strip matching Screenshot 230026 & 230118
          SizedBox(
            height: 46,
            child: ListView.separated(
              controller: _tabScroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: insights.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final item = insights[index];
                final selected = index == safeIndex;
                return ChoiceChip(
                  label: Text(item.title),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedIndex = index),
                  selectedColor: ScaleColors.primarySoft,
                  labelStyle: TextStyle(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? ScaleColors.primary : null,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                // Featured selected metric card
                _InsightDetailCard(insight: active),
                const SizedBox(height: 16),
                Text(
                  'Measured ${DateFormat('MMM d, yyyy • HH:mm').format(widget.measurement.timestamp)}',
                  style: kTabularStyle.copyWith(
                    fontSize: 12,
                    color: ScaleColors.textMuted,
                  ),
                ),
                const SizedBox(height: 12),
                // Remaining metrics stacked below for continuous scrolling
                for (final item in insights)
                  if (item.keyId != active.keyId) ...[
                    _InsightDetailCard(insight: item),
                    const SizedBox(height: 12),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InsightDetailCard extends StatelessWidget {
  const _InsightDetailCard({required this.insight});

  final MetricInsight insight;

  @override
  Widget build(BuildContext context) {
    final statusColor = statusColorFor(insight.status);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: ScaleColors.primary, width: 2.5),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${insight.title} (${insight.formattedValue})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                StatusPill(status: insight.status),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              insight.description,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    height: 1.45,
                  ),
            ),
            const SizedBox(height: 16),
            MetricThresholdBar(insight: insight),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white.withValues(alpha: 0.04)
                    : const Color(0xFFF7F9FC),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.circle, size: 8, color: statusColor),
                      const SizedBox(width: 6),
                      Text(
                        insight.status.label,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    insight.statusSummary,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          height: 1.4,
                        ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    '• Tips',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    insight.tips,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          height: 1.4,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
