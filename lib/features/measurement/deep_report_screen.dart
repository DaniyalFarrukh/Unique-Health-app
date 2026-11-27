import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import '../../core/models/scale_models.dart';
import '../../core/services/report_pdf_builder.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/health_widgets.dart';

class DeepReportScreen extends ConsumerStatefulWidget {
  const DeepReportScreen({super.key, required this.measurement});

  final BodyMeasurement measurement;

  @override
  ConsumerState<DeepReportScreen> createState() => _DeepReportScreenState();
}

class _DeepReportScreenState extends ConsumerState<DeepReportScreen> {
  bool _showMuscleSegments = true;
  bool _exporting = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final profile = state.activeProfile;
    final unit = state.unit;
    final m = widget.measurement;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Deep analysis'),
        actions: [
          IconButton(
            tooltip: 'Share PDF report',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _exporting
                ? null
                : () => _sharePdfReport(context, m, profile, unit),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          // Quiet header card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  ProfileAvatar(profile: profile, radius: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${profile.name} • ${profile.sex.label}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Age ${profile.age} • ${profile.heightCm.round()} cm • ${DateFormat('dd-MM-yyyy HH:mm').format(m.timestamp)}',
                          style: kTabularStyle.copyWith(
                            color: ScaleColors.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${m.bodyScore}',
                        style: kTabularStyle.copyWith(
                          color: ScaleColors.primary,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Text(
                        'Score',
                        style: TextStyle(
                          color: ScaleColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Body Composition Analysis',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      BodyScoreRing(
                        score: m.bodyScore,
                        centerValue: unit.fromKg(m.weightKg).toStringAsFixed(1),
                        centerLabel: 'Weight (${unit.label})',
                        size: 104,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          children: [
                            _CompositionRow(
                              color: ScaleColors.primary,
                              label: 'Total Body Water',
                              value: unit.format(m.totalBodyWaterKg),
                            ),
                            _CompositionRow(
                              color: ScaleColors.statusLow,
                              label: 'Protein Mass',
                              value: unit.format(m.proteinMassKg),
                            ),
                            _CompositionRow(
                              color: ScaleColors.statusInfo,
                              label: 'Minerals / Bone',
                              value: unit.format(m.boneMassKg),
                            ),
                            _CompositionRow(
                              color: ScaleColors.statusHigh,
                              label: 'Fat Mass',
                              value: unit.format(m.fatMassKg),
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
          const SizedBox(height: 12),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Muscle-Fat & Obesity Analysis',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  _BarComparisonRow(
                    label: 'Weight',
                    valueText: unit.format(m.weightKg),
                    ratio: (m.weightKg / 95.0).clamp(0.15, 0.95),
                    color: ScaleColors.primary,
                  ),
                  const SizedBox(height: 10),
                  _BarComparisonRow(
                    label: 'Skeletal Muscle',
                    valueText: unit.format(m.skeletalMuscleMassKg),
                    ratio: (m.skeletalMuscleMassKg / 45.0).clamp(0.15, 0.95),
                    color: ScaleColors.statusStandard,
                  ),
                  const SizedBox(height: 10),
                  _BarComparisonRow(
                    label: 'Body Fat %',
                    valueText: '${m.bodyFatPercent.toStringAsFixed(1)}%',
                    ratio: (m.bodyFatPercent / 45.0).clamp(0.15, 0.95),
                    color: ScaleColors.statusLow,
                  ),
                  const SizedBox(height: 10),
                  _BarComparisonRow(
                    label: 'BMI',
                    valueText: m.bmi.toStringAsFixed(1),
                    ratio: (m.bmi / 38.0).clamp(0.15, 0.95),
                    color: ScaleColors.statusInfo,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Body Type',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        m.bodyTypeLabel,
                        style: const TextStyle(
                          color: ScaleColors.primary,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  BodyTypeMatrixGrid(
                    activeRow: m.bodyTypeRow,
                    activeCol: m.bodyTypeCol,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          if (m.segmental != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            '8-Electrode Segmental Analysis',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(value: true, label: Text('Muscle')),
                            ButtonSegment(value: false, label: Text('Fat')),
                          ],
                          selected: {_showMuscleSegments},
                          onSelectionChanged: (set) => setState(
                            () => _showMuscleSegments = set.first,
                          ),
                          style: const ButtonStyle(
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SegmentalSilhouetteWidget(
                      segmental: m.segmental!,
                      unit: unit,
                      showMuscle: _showMuscleSegments,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 16,
                runSpacing: 12,
                children: [
                  _MiniStat(label: 'BMR', value: '${m.bmrKcal} kcal'),
                  _MiniStat(
                    label: 'Metabolic Age',
                    value: '${m.metabolicAge} yrs',
                  ),
                  _MiniStat(
                    label: 'Visceral Fat',
                    value: m.visceralFatIndex.toStringAsFixed(1),
                  ),
                  if (m.heartRateBpm != null)
                    _MiniStat(
                      label: 'Heart Rate',
                      value: '${m.heartRateBpm} bpm',
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          FilledButton.icon(
            onPressed: _exporting
                ? null
                : () => _sharePdfReport(context, m, profile, unit),
            icon: _exporting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: Text(_exporting ? 'Preparing PDF...' : 'Share Data (PDF)'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Smart scale metrics are for wellness tracking only and are not intended for medical diagnosis.',
            textAlign: TextAlign.center,
            style: TextStyle(color: ScaleColors.textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Future<void> _sharePdfReport(
    BuildContext context,
    BodyMeasurement m,
    UserProfile profile,
    WeightUnit unit,
  ) async {
    setState(() => _exporting = true);
    try {
      final bytes = await ReportPdfBuilder.buildPdf(
        measurement: m,
        profile: profile,
        unit: unit,
      );
      final filename = ReportPdfBuilder.suggestedFileName(profile, m);
      final ok = await Printing.sharePdf(bytes: bytes, filename: filename);
      if (!context.mounted) return;
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF sharing is not available on this platform.'),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not export PDF: $e')),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}

class _CompositionRow extends StatelessWidget {
  const _CompositionRow({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 12.5)),
          ),
          Text(
            value,
            style: kTabularStyle.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _BarComparisonRow extends StatelessWidget {
  const _BarComparisonRow({
    required this.label,
    required this.valueText,
    required this.ratio,
    required this.color,
  });

  final String label;
  final String valueText;
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
            Text(
              valueText,
              style: kTabularStyle.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: ScaleColors.primarySoft,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 140,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: ScaleColors.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: kTabularStyle.copyWith(
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
