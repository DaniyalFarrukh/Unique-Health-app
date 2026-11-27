import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/models/scale_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/health_widgets.dart';
import '../ble/select_device_screen.dart';
import '../ble/weigh_in_sheet.dart';
import '../measurement/deep_report_screen.dart';
import '../measurement/measurement_detail_screen.dart';
import '../more/more_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _sortAscending = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final profile = state.activeProfile;
    final unit = state.unit;
    final history = state.activeMeasurements;
    final latest = history.isEmpty ? null : history.first;
    final prev = history.length > 1 ? history[1] : null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tileBg = isDark ? ScaleColors.tileDark : ScaleColors.tileLight;

    final bodyDataItems = <(String label, String value, String keyId)>[
      (
        'Fat Ratio',
        latest == null ? '--' : '${latest.bodyFatPercent.toStringAsFixed(1)}%',
        'body_fat',
      ),
      (
        'Muscle Mass',
        latest == null ? '--' : unit.format(latest.skeletalMuscleMassKg),
        'muscle',
      ),
      (
        'Water Ratio',
        latest == null
            ? '--'
            : '${latest.totalBodyWaterPercent.toStringAsFixed(1)}%',
        'water',
      ),
      (
        'Protein Ratio',
        latest == null ? '--' : '${latest.proteinPercent.toStringAsFixed(1)}%',
        'protein',
      ),
    ];
    if (_sortAscending) {
      bodyDataItems.sort((a, b) => a.$1.compareTo(b.$1));
    }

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

              // Weight Card (IF LOGS IN UI / homeapge.jpeg)
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => showWeighInSheet(context),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Weight',
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (latest != null)
                                  Text(
                                    _deltaLine(latest, prev, unit),
                                    style: kTabularStyle.copyWith(
                                      fontSize: 12,
                                      color: ScaleColors.textMuted,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              latest == null ? '--' : unit.format(latest.weightKg),
                              style: kTabularStyle.copyWith(
                                fontSize: 32,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(),
                    _HomeActionRow(
                      icon: Icons.library_books_outlined,
                      label: 'All records',
                      onTap: () => _openAllRecordsSheet(context, history, unit),
                    ),
                    const Divider(),
                    _HomeActionRow(
                      icon: Icons.assessment_outlined,
                      label: 'Measurement result',
                      onTap: () => _openDetailsOrWeighIn(context, latest),
                    ),
                    const Divider(),
                    _HomeActionRow(
                      icon: Icons.speed_outlined,
                      label: 'Data details',
                      onTap: () => _openDetailsOrWeighIn(context, latest),
                    ),
                    const Divider(),
                    _HomeActionRow(
                      icon: Icons.assignment_outlined,
                      label: 'Measurement report',
                      onTap: () => _openReportOrWeighIn(context, latest),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Body Composition Card (homeapge.jpeg + homepage1.jpeg)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Body Composition',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            flex: 5,
                            child: SizedBox(
                              height: 310,
                              child: CustomPaint(
                                painter: _BodyAnatomyPainter(
                                  active: latest != null,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            flex: 6,
                            child: Column(
                              children: [
                                _CompositionSubTile(
                                  bg: tileBg,
                                  value: latest == null
                                      ? '--'
                                      : '${latest.bodyFatPercent.toStringAsFixed(1)}%',
                                  label: 'Fat Ratio',
                                  onTap: () => _openDetailsOrWeighIn(
                                    context,
                                    latest,
                                    metricKey: 'body_fat',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _CompositionSubTile(
                                  bg: tileBg,
                                  value: latest == null
                                      ? '--'
                                      : '${latest.totalBodyWaterPercent.toStringAsFixed(1)}%',
                                  label: 'Body water percentage',
                                  onTap: () => _openDetailsOrWeighIn(
                                    context,
                                    latest,
                                    metricKey: 'water',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _CompositionSubTile(
                                  bg: tileBg,
                                  value: latest == null
                                      ? '--'
                                      : '${latest.proteinPercent.toStringAsFixed(1)}%',
                                  label: 'Protein Ratio',
                                  onTap: () => _openDetailsOrWeighIn(
                                    context,
                                    latest,
                                    metricKey: 'protein',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _CompositionSubTile(
                                  bg: tileBg,
                                  value: latest == null
                                      ? '--'
                                      : unit.format(latest.boneMassKg),
                                  label: 'Bone Mass',
                                  onTap: () => _openDetailsOrWeighIn(
                                    context,
                                    latest,
                                    metricKey: 'bone',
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
              const SizedBox(height: 18),

              // Body data 2x2 grid (homepage1.jpeg + body data.jpeg)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Body data',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w500),
                  ),
                  IconButton(
                    tooltip: 'Sort body metrics',
                    icon: const Icon(Icons.sort_rounded),
                    onPressed: () =>
                        setState(() => _sortAscending = !_sortAscending),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: bodyDataItems.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.25,
                ),
                itemBuilder: (context, index) {
                  final item = bodyDataItems[index];
                  return Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _openDetailsOrWeighIn(
                        context,
                        latest,
                        metricKey: item.$3,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              item.$2,
                              style: kTabularStyle.copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              item.$1,
                              style: const TextStyle(
                                fontSize: 14.5,
                                color: ScaleColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),

              // Health tools (body data.jpeg)
              const Text(
                'Health tools',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      leading: const Icon(Icons.library_books_outlined),
                      title: const Text(
                        'Shared Health',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      subtitle: const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                          'Health sharing among relatives and friends',
                          style: TextStyle(
                            color: ScaleColors.textMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right,
                        color: ScaleColors.textMuted,
                      ),
                      onTap: () => _showSharedHealthSheet(context, state),
                    ),
                    const Divider(),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      leading: const Icon(Icons.person_outline),
                      title: const Text(
                        'Guest mode',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      subtitle: const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                          'No device binding required; ready for immediate use.',
                          style: TextStyle(
                            color: ScaleColors.textMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right,
                        color: ScaleColors.textMuted,
                      ),
                      onTap: () => showWeighInSheet(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _deltaLine(
    BodyMeasurement latest,
    BodyMeasurement? prev,
    WeightUnit unit,
  ) {
    final date = DateFormat('MMM d, HH:mm').format(latest.timestamp);
    if (prev == null) return date;
    final diff = unit.fromKg(latest.weightKg) - unit.fromKg(prev.weightKg);
    final sign = diff > 0 ? '+' : '';
    return '$sign${diff.toStringAsFixed(1)} ${unit.label} • $date';
  }

  void _openDetailsOrWeighIn(
    BuildContext context,
    BodyMeasurement? latest, {
    String? metricKey,
  }) {
    if (latest == null) {
      showWeighInSheet(context);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MeasurementDetailScreen(
          measurement: latest,
          initialMetricKey: metricKey,
        ),
      ),
    );
  }

  void _openReportOrWeighIn(BuildContext context, BodyMeasurement? latest) {
    if (latest == null) {
      showWeighInSheet(context);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DeepReportScreen(measurement: latest),
      ),
    );
  }

  void _openAllRecordsSheet(
    BuildContext context,
    List<BodyMeasurement> history,
    WeightUnit unit,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: history.isEmpty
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
                      'No measurement records yet. Step on your scale or tap + to add one.',
                      textAlign: TextAlign.center,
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
                        itemCount: history.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (context, idx) {
                          final m = history[idx];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              unit.format(m.weightKg),
                              style: kTabularStyle.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${DateFormat('yyyy-MM-dd HH:mm').format(m.timestamp)} • Fat ${m.bodyFatPercent.toStringAsFixed(1)}%',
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

  void _showSharedHealthSheet(BuildContext context, AppDataState state) {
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
                'Shared Health',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text(
                'Family members in this archive can switch profiles cleanly, and the primary account can export PDF reports from Measurement report -> Share Data (PDF).',
                style: TextStyle(
                  color: ScaleColors.textMuted,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Active members: ${state.profiles.length}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showProfileSwitcher(BuildContext context, AppDataState state) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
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
                  title: Text(
                    p.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${p.sex.label}, ${p.age}yo, ${p.heightCm.round()}cm • ${p.mode.label}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (p.id == state.activeProfileId)
                        const Icon(Icons.check, color: ScaleColors.primary),
                      IconButton(
                        tooltip: 'Edit profile',
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed: () {
                          Navigator.pop(context);
                          showProfileEditorSheet(
                            this.context,
                            ref,
                            existing: p,
                          );
                        },
                      ),
                    ],
                  ),
                  onTap: () {
                    ref.read(appStateProvider.notifier).switchProfile(p.id);
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeActionRow extends StatelessWidget {
  const _HomeActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      leading: Icon(icon, size: 20, color: ScaleColors.textMuted),
      title: Text(
        label,
        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w400),
      ),
      trailing: const Icon(
        Icons.chevron_right,
        size: 18,
        color: ScaleColors.textMuted,
      ),
      onTap: onTap,
    );
  }
}

class _CompositionSubTile extends StatelessWidget {
  const _CompositionSubTile({
    required this.bg,
    required this.value,
    required this.label,
    required this.onTap,
  });

  final Color bg;
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: kTabularStyle.copyWith(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: ScaleColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BodyAnatomyPainter extends CustomPainter {
  const _BodyAnatomyPainter({required this.active});
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final topColor =
        active ? const Color(0xFF38BDF8) : const Color(0xFF2563EB);
    final bottomColor =
        active ? const Color(0xFF34D399) : const Color(0xFF2DD4BF);
    final rect = Offset.zero & size;
    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          topColor.withValues(alpha: 0.72),
          bottomColor.withValues(alpha: 0.65),
        ],
      ).createShader(rect);

    // Head
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, 24), width: 32, height: 38),
      bodyPaint,
    );
    // Neck + Shoulders + Torso
    final torso = Path()
      ..moveTo(cx - 10, 42)
      ..lineTo(cx + 10, 42)
      ..quadraticBezierTo(cx + 38, 48, cx + 44, 68)
      ..lineTo(cx + 54, 152)
      ..lineTo(cx + 42, 156)
      ..lineTo(cx + 30, 86)
      ..lineTo(cx + 26, 158)
      ..lineTo(cx + 28, 294)
      ..quadraticBezierTo(cx + 18, 304, cx + 10, 296)
      ..lineTo(cx + 4, 174)
      ..lineTo(cx - 4, 174)
      ..lineTo(cx - 10, 296)
      ..quadraticBezierTo(cx - 18, 304, cx - 28, 294)
      ..lineTo(cx - 26, 158)
      ..lineTo(cx - 30, 86)
      ..lineTo(cx - 42, 156)
      ..lineTo(cx - 54, 152)
      ..lineTo(cx - 44, 68)
      ..quadraticBezierTo(cx - 38, 48, cx - 10, 42)
      ..close();
    canvas.drawPath(torso, bodyPaint);

    // Inner subtle muscular contour lines
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(cx, 60), Offset(cx, 154), linePaint);
    canvas.drawArc(
      Rect.fromCenter(center: Offset(cx - 14, 78), width: 22, height: 14),
      0.1,
      2.8,
      false,
      linePaint,
    );
    canvas.drawArc(
      Rect.fromCenter(center: Offset(cx + 14, 78), width: 22, height: 14),
      0.2,
      2.8,
      false,
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _BodyAnatomyPainter oldDelegate) =>
      oldDelegate.active != active;
}
