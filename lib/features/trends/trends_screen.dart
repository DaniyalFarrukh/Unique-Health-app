import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/models/scale_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/health_widgets.dart';
import '../ble/select_device_screen.dart';
import '../measurement/deep_report_screen.dart';

enum TrendRange {
  all('All', 0),
  day('D', 1),
  week('W', 7),
  d30('30D', 30),
  d90('90D', 90);

  const TrendRange(this.label, this.days);
  final String label;
  final int days;
}

enum TrendMetric {
  weight('Weight'),
  bodyFat('Body Fat %'),
  muscle('Muscle %'),
  bmi('BMI'),
  water('Water %');

  const TrendMetric(this.label);
  final String label;
}

enum TimeOfDayFilter {
  allDay('All day long'),
  morning('Morning'),
  evening('Evening');

  const TimeOfDayFilter(this.label);
  final String label;
}

class TrendsScreen extends ConsumerStatefulWidget {
  const TrendsScreen({super.key});

  @override
  ConsumerState<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends ConsumerState<TrendsScreen> {
  TrendRange _range = TrendRange.all;
  TrendMetric _metric = TrendMetric.weight;
  TimeOfDayFilter _timeFilter = TimeOfDayFilter.allDay;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final profile = state.activeProfile;
    final unit = state.unit;
    final all = state.activeMeasurements;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tileBg = isDark ? ScaleColors.tileDark : ScaleColors.tileLight;

    final now = DateTime.now();
    final filtered = all.where((m) {
      if (_range.days > 0) {
        final cutoff = now.subtract(Duration(days: _range.days));
        if (!m.timestamp.isAfter(cutoff)) return false;
      }
      if (_timeFilter == TimeOfDayFilter.morning && m.timestamp.hour >= 12) {
        return false;
      }
      if (_timeFilter == TimeOfDayFilter.evening && m.timestamp.hour < 12) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final rangeStart = filtered.isEmpty
        ? (_range.days > 0 ? now.subtract(Duration(days: _range.days)) : now)
        : filtered.first.timestamp;
    final rangeEnd = filtered.isEmpty ? now : filtered.last.timestamp;
    final dateSpan =
        '${DateFormat('yyyy-MM-dd').format(rangeStart)}~${DateFormat('yyyy-MM-dd').format(rangeEnd)}';

    final values = filtered.map((m) => _extractValue(m, unit)).toList();
    final highestText = values.isEmpty
        ? '--'
        : _formatMetricValue(values.reduce(math.max), unit);
    final lowestText = values.isEmpty
        ? '--'
        : _formatMetricValue(values.reduce(math.min), unit);
    final avgText = values.isEmpty
        ? '--'
        : _formatMetricValue(
            values.reduce((a, b) => a + b) / values.length,
            unit,
          );
    final changeText = values.length < 2
        ? '--'
        : () {
            final d = values.last - values.first;
            final sign = d >= 0 ? '+' : '';
            return '$sign${_formatMetricValue(d, unit)}';
          }();

    final latest = all.isEmpty ? null : all.first;
    final prev = all.length > 1 ? all[1] : null;

    return Scaffold(
      body: DashboardBackdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              DashboardProfileBanner(
                profile: profile,
                hasPairedDevice: state.devices.isNotEmpty,
                onSwitchProfile: () => _showProfileSwitcher(context, state),
                onTapDevice: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SelectDeviceScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),

              // Time range & Chart Card (Trend.jpeg)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: tileBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            for (final r in TrendRange.values)
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() => _range = r),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 8),
                                    decoration: BoxDecoration(
                                      color: _range == r
                                          ? (isDark
                                              ? ScaleColors.surfaceDark
                                              : Colors.white)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      r.label,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: _range == r
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: _pickMetric,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _metric.label,
                                  style: const TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.arrow_drop_down, size: 22),
                              ],
                            ),
                          ),
                          const Spacer(),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: _pickTimeFilter,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _timeFilter.label,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: ScaleColors.textMuted,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.unfold_more_rounded,
                                  size: 16,
                                  color: ScaleColors.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        dateSpan,
                        style: kTabularStyle.copyWith(
                          color: ScaleColors.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        height: 210,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: tileBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: filtered.isEmpty
                            ? EdgeInsets.zero
                            : const EdgeInsets.fromLTRB(8, 16, 16, 10),
                        child: filtered.isEmpty
                            ? const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.warning_rounded,
                                    size: 52,
                                    color: ScaleColors.textMuted,
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'No data available.',
                                    style: TextStyle(
                                      color: ScaleColors.textMuted,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              )
                            : _buildLineChart(filtered, unit),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Data analysis Card (Trend.jpeg)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Data analysis',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: const Icon(
                              Icons.help_outline,
                              size: 18,
                              color: ScaleColors.textMuted,
                            ),
                            onPressed: () {
                              showDialog<void>(
                                context: context,
                                builder: (dialogCtx) => AlertDialog(
                                  title: const Text('Data analysis'),
                                  content: const Text(
                                    'Displays the highest, lowest, average, and net change for the selected metric and date range.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogCtx),
                                      child: const Text('OK'),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${profile.mode.label} | ${_timeFilter.label}',
                        style: const TextStyle(
                          color: ScaleColors.textMuted,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _AnalysisCell(
                              label: 'Highest',
                              value: highestText,
                            ),
                          ),
                          Expanded(
                            child: _AnalysisCell(
                              label: 'Lowest',
                              value: lowestText,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _AnalysisCell(
                              label: 'Average',
                              value: avgText,
                            ),
                          ),
                          Expanded(
                            child: _AnalysisCell(
                              label: 'Change',
                              value: changeText,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // All records Card (trend1.jpeg)
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  title: const Text(
                    'All records',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
                  ),
                  subtitle: const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'View all generated historical records in reverse chronological order.',
                      style: TextStyle(
                        color: ScaleColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: ScaleColors.textMuted,
                  ),
                  onTap: () => _openAllRecordsSheet(context, all, unit),
                ),
              ),
              const SizedBox(height: 14),

              // Comparative analysis Card (trend1.jpeg)
              Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: all.length >= 2
                      ? () => _openCompareSheet(context, all, unit)
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: const [
                            Text(
                              'Comparative analysis',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Icon(
                              Icons.chevron_right,
                              color: ScaleColors.textMuted,
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    prev == null
                                        ? '--'
                                        : unit.format(prev.weightKg),
                                    style: kTabularStyle.copyWith(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Last weight',
                                    style: TextStyle(
                                      color: ScaleColors.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 42,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFFE5E7EB)
                                    : ScaleColors.primarySoft,
                                shape: BoxShape.circle,
                              ),
                              child: const Text(
                                'VS',
                                style: TextStyle(
                                  color: ScaleColors.textPrimaryLight,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    latest == null
                                        ? '--'
                                        : unit.format(latest.weightKg),
                                    style: kTabularStyle.copyWith(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Current weight',
                                    style: TextStyle(
                                      color: ScaleColors.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Targets Card (trend1.jpeg)
              Card(
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 4,
                      ),
                      title: const Text('Goal weight'),
                      trailing: Text(
                        unit.format(profile.targetWeightKg),
                        style: kTabularStyle.copyWith(
                          color: ScaleColors.textMuted,
                          fontSize: 15,
                        ),
                      ),
                      onTap: () => _editGoalWeight(
                        context,
                        profile.targetWeightKg,
                        unit,
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 4,
                      ),
                      title: const Text('Target body fat percentage'),
                      trailing: Text(
                        '${state.targetBodyFatPercent.toStringAsFixed(1)}%',
                        style: kTabularStyle.copyWith(
                          color: ScaleColors.textMuted,
                          fontSize: 15,
                        ),
                      ),
                      onTap: () => _editTargetFat(
                        context,
                        state.targetBodyFatPercent,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Disclaimer Card (trend1.jpeg)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Disclaimer',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 10),
                      Text(
                        'All parameters are measured based on bioimpedance analysis technology. The data provided by this product are for reference in health promotion, body shape tracking, and long-term fitness guidance, and are not intended as medical data.',
                        style: TextStyle(
                          color: ScaleColors.textMuted,
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  double _extractValue(BodyMeasurement m, WeightUnit unit) {
    return switch (_metric) {
      TrendMetric.weight => unit.fromKg(m.weightKg),
      TrendMetric.bodyFat => m.bodyFatPercent,
      TrendMetric.muscle => m.muscleRatePercent,
      TrendMetric.bmi => m.bmi,
      TrendMetric.water => m.totalBodyWaterPercent,
    };
  }

  String _formatMetricValue(double v, WeightUnit unit) {
    return switch (_metric) {
      TrendMetric.weight => '${v.toStringAsFixed(1)} ${unit.label}',
      TrendMetric.bodyFat ||
      TrendMetric.muscle ||
      TrendMetric.water =>
        '${v.toStringAsFixed(1)}%',
      TrendMetric.bmi => v.toStringAsFixed(1),
    };
  }

  Widget _buildLineChart(List<BodyMeasurement> data, WeightUnit unit) {
    final spots = <FlSpot>[
      for (var i = 0; i < data.length; i++)
        FlSpot(i.toDouble(), _extractValue(data[i], unit)),
    ];
    final values = spots.map((s) => s.y).toList();
    final minY = math.max(0.0, (values.reduce(math.min) - 1.0).floorToDouble());
    final rawMax = (values.reduce(math.max) + 1.0).ceilToDouble();
    final yInterval = math.max(1.0, ((rawMax - minY) / 4).ceilToDouble());
    final steps = ((rawMax - minY) / yInterval).ceil().clamp(2, 6);
    final maxY = minY + yInterval * steps;

    return LineChart(
      LineChartData(
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: yInterval,
          getDrawingHorizontalLine: (_) => FlLine(
            color: Colors.grey.withValues(alpha: 0.16),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              interval: yInterval,
              getTitlesWidget: (v, _) => Text(
                v.toStringAsFixed(0),
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: math.max(1, (data.length / 4).ceilToDouble()),
              getTitlesWidget: (v, _) {
                final idx = v.round();
                if (idx < 0 || idx >= data.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    DateFormat('M/d').format(data[idx].timestamp),
                    style: const TextStyle(fontSize: 10),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: ScaleColors.primary,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: ScaleColors.primary.withValues(alpha: 0.14),
            ),
          ),
        ],
      ),
    );
  }

  void _pickMetric() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in TrendMetric.values)
              ListTile(
                title: Text(m.label),
                trailing: _metric == m
                    ? const Icon(Icons.check, color: ScaleColors.primary)
                    : null,
                onTap: () {
                  setState(() => _metric = m);
                  Navigator.pop(sheetCtx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _pickTimeFilter() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final f in TimeOfDayFilter.values)
              ListTile(
                title: Text(f.label),
                trailing: _timeFilter == f
                    ? const Icon(Icons.check, color: ScaleColors.primary)
                    : null,
                onTap: () {
                  setState(() => _timeFilter = f);
                  Navigator.pop(sheetCtx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _openAllRecordsSheet(
    BuildContext context,
    List<BodyMeasurement> all,
    WeightUnit unit,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: all.isEmpty
              ? const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(height: 12),
                    Text(
                      'All records',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'No measurement history recorded yet.',
                      style: TextStyle(color: ScaleColors.textMuted),
                    ),
                    SizedBox(height: 16),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'All records',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: all.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (context, idx) {
                          final m = all[idx];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(unit.format(m.weightKg)),
                            subtitle: Text(
                              '${DateFormat('yyyy-MM-dd HH:mm').format(m.timestamp)} • BMI ${m.bmi.toStringAsFixed(1)}',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Navigator.pop(sheetCtx);
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      DeepReportScreen(measurement: m),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  void _openCompareSheet(
    BuildContext context,
    List<BodyMeasurement> all,
    WeightUnit unit,
  ) {
    final latest = all.first;
    final prev = all[1];
    final diffW = unit.fromKg(latest.weightKg) - unit.fromKg(prev.weightKg);
    final diffFat = latest.bodyFatPercent - prev.bodyFatPercent;
    final diffMuscle =
        unit.fromKg(latest.skeletalMuscleMassKg) -
        unit.fromKg(prev.skeletalMuscleMassKg);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Comparative analysis',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              _CompareLine(
                label: 'Weight',
                prev: unit.format(prev.weightKg),
                curr: unit.format(latest.weightKg),
                delta: '${diffW >= 0 ? '+' : ''}${diffW.toStringAsFixed(1)}',
              ),
              _CompareLine(
                label: 'Body Fat %',
                prev: '${prev.bodyFatPercent.toStringAsFixed(1)}%',
                curr: '${latest.bodyFatPercent.toStringAsFixed(1)}%',
                delta:
                    '${diffFat >= 0 ? '+' : ''}${diffFat.toStringAsFixed(1)}%',
              ),
              _CompareLine(
                label: 'Muscle Mass',
                prev: unit.format(prev.skeletalMuscleMassKg),
                curr: unit.format(latest.skeletalMuscleMassKg),
                delta:
                    '${diffMuscle >= 0 ? '+' : ''}${diffMuscle.toStringAsFixed(1)}',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editGoalWeight(
    BuildContext context,
    double currentKg,
    WeightUnit unit,
  ) async {
    final ctrl = TextEditingController(
      text: unit.fromKg(currentKg).toStringAsFixed(1),
    );
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Goal weight (${unit.label})'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () {
              final v = double.tryParse(ctrl.text.trim());
              if (v != null && v > 0) {
                final kg = switch (unit) {
                  WeightUnit.kg => v,
                  WeightUnit.lb => v / 2.20462262,
                  WeightUnit.st => v / 0.15747304,
                };
                ref.read(appStateProvider.notifier).setTargetWeightKg(kg);
              }
              Navigator.pop(dialogCtx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _editTargetFat(BuildContext context, double currentPct) async {
    final ctrl = TextEditingController(text: currentPct.toStringAsFixed(1));
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Target body fat (%)'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () {
              final v = double.tryParse(ctrl.text.trim());
              if (v != null) {
                ref
                    .read(appStateProvider.notifier)
                    .setTargetBodyFatPercent(v);
              }
              Navigator.pop(dialogCtx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showProfileSwitcher(BuildContext context, AppDataState state) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Switch Member',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              for (final p in state.profiles)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: ProfileAvatar(
                    profile: p,
                    radius: 20,
                    filled: p.id == state.activeProfileId,
                  ),
                  title: Text(p.name),
                  onTap: () {
                    ref.read(appStateProvider.notifier).switchProfile(p.id);
                    Navigator.pop(sheetCtx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnalysisCell extends StatelessWidget {
  const _AnalysisCell({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: ScaleColors.textMuted, fontSize: 13.5),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: kTabularStyle.copyWith(
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _CompareLine extends StatelessWidget {
  const _CompareLine({
    required this.label,
    required this.prev,
    required this.curr,
    required this.delta,
  });

  final String label;
  final String prev;
  final String curr;
  final String delta;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
          Expanded(
            flex: 2,
            child: Text(prev, style: kTabularStyle.copyWith(fontSize: 13)),
          ),
          Expanded(
            flex: 2,
            child: Text(
              curr,
              style: kTabularStyle.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            delta,
            style: kTabularStyle.copyWith(
              fontSize: 13,
              color: ScaleColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
