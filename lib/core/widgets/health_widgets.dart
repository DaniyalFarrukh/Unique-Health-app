import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/scale_models.dart';
import '../theme/app_theme.dart';

/// Shared circular profile avatar showing user's photo or fallback initial.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.profile,
    this.radius = 20,
    this.filled = false,
  });

  final UserProfile profile;
  final double radius;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final bytes = profile.avatarBytes;
    if (bytes != null) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: MemoryImage(bytes),
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: filled ? ScaleColors.primary : ScaleColors.primarySoft,
      child: Text(
        profile.name.isEmpty
            ? '?'
            : profile.name.characters.first.toUpperCase(),
        style: TextStyle(
          color: filled ? Colors.white : ScaleColors.primary,
          fontWeight: FontWeight.w600,
          fontSize: radius * 0.78,
        ),
      ),
    );
  }
}

/// Picks and downscales a profile photo as base64 for cross-platform storage.
Future<String?> pickProfilePhotoBase64() async {
  try {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 320,
      maxHeight: 320,
      imageQuality: 78,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return base64Encode(bytes);
  } catch (_) {
    return null;
  }
}

Color statusColorFor(MetricStatusLevel level) => switch (level) {
      MetricStatusLevel.slightlyLow => ScaleColors.statusLow,
      MetricStatusLevel.standard => ScaleColors.statusStandard,
      MetricStatusLevel.slightlyHigh => ScaleColors.statusSlightlyHigh,
      MetricStatusLevel.high => ScaleColors.statusHigh,
    };

/// Quiet status indicator: 6px dot + muted label (avoids pill noise on grids).
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.status,
    this.boxed = false,
  });

  final MetricStatusLevel status;
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final color = statusColorFor(status);
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          status.label,
          style: TextStyle(
            color: boxed ? color : ScaleColors.textMuted,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
    if (!boxed) return row;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: row,
    );
  }
}

/// Segmented horizontal gauge bar with piecewise-linear threshold alignment.
class MetricThresholdBar extends StatelessWidget {
  const MetricThresholdBar({super.key, required this.insight});

  final MetricInsight insight;

  @override
  Widget build(BuildContext context) {
    final segments = insight.zoneLabels.length;
    final colors = segments == 4
        ? const [
            ScaleColors.statusLow,
            ScaleColors.statusStandard,
            ScaleColors.statusSlightlyHigh,
            ScaleColors.statusHigh,
          ]
        : const [
            ScaleColors.statusLow,
            ScaleColors.statusStandard,
            ScaleColors.statusHigh,
          ];

    final bounds = <double>[
      math.min(insight.minBound, insight.thresholds.first - 1.0),
      ...insight.thresholds,
      math.max(insight.maxBound, insight.thresholds.last + 1.0),
    ];
    var segIdx = segments - 1;
    for (var i = 0; i < insight.thresholds.length; i++) {
      if (insight.numericValue < insight.thresholds[i]) {
        segIdx = i;
        break;
      }
      if (i == insight.thresholds.length - 1) {
        segIdx = segments - 1;
      } else if (insight.numericValue <= insight.thresholds[i + 1]) {
        segIdx = i + 1;
        break;
      }
    }
    final localT = ((insight.numericValue - bounds[segIdx]) /
            math.max(0.001, bounds[segIdx + 1] - bounds[segIdx]))
        .clamp(0.05, 0.95);
    final fraction = ((segIdx + localT) / segments).clamp(0.03, 0.97);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return SizedBox(
              height: 18,
              child: Stack(
                children: [
                  for (var i = 0; i < insight.thresholds.length; i++)
                    Positioned(
                      left: (width * ((i + 1) / segments) - 24)
                          .clamp(0.0, width - 48),
                      width: 48,
                      child: Text(
                        insight.thresholds[i].toStringAsFixed(1),
                        textAlign: TextAlign.center,
                        style: kTabularStyle.copyWith(
                          fontSize: 11.5,
                          color: ScaleColors.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final dotX = (width * fraction).clamp(8.0, width - 8.0);
            return SizedBox(
              height: 20,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < segments; i++)
                        Expanded(
                          child: Container(
                            height: 6,
                            margin: EdgeInsets.only(
                              right: i == segments - 1 ? 0 : 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors[i],
                              borderRadius: BorderRadius.horizontal(
                                left: i == 0
                                    ? const Radius.circular(4)
                                    : Radius.zero,
                                right: i == segments - 1
                                    ? const Radius.circular(4)
                                    : Radius.zero,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Positioned(
                    key: const ValueKey('threshold_dot'),
                    left: dotX - 8,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardTheme.color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ScaleColors.primary,
                          width: 3.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final label in insight.zoneLabels)
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: ScaleColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Precision single-accent ring for Body Score & Weight.
class BodyScoreRing extends StatelessWidget {
  const BodyScoreRing({
    super.key,
    required this.score,
    required this.centerValue,
    required this.centerLabel,
    this.size = 104,
  });

  final int score;
  final String centerValue;
  final String centerLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final trackColor = Theme.of(context).brightness == Brightness.dark
        ? ScaleColors.hairlineDark
        : const Color(0xFFE5E9F2);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ScoreRingPainter(score: score, trackColor: trackColor),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                centerValue,
                style: kTabularStyle.copyWith(
                  fontSize: size * 0.21,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                centerLabel,
                style: const TextStyle(
                  fontSize: 11,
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

class _ScoreRingPainter extends CustomPainter {
  _ScoreRingPainter({required this.score, required this.trackColor});
  final int score;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 6;
    const stroke = 8.0;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    final sweep = (score.clamp(0, 100) / 100.0) * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = ScaleColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter oldDelegate) =>
      oldDelegate.score != score || oldDelegate.trackColor != trackColor;
}

/// 3x3 Body Type matrix.
class BodyTypeMatrixGrid extends StatelessWidget {
  const BodyTypeMatrixGrid({
    super.key,
    required this.activeRow,
    required this.activeCol,
  });

  final int activeRow;
  final int activeCol;

  static const _labels = [
    ['Muscular\nLean', 'Athletic\nStandard', 'Overweight\nMuscular'],
    ['Lean\nStandard', 'Standard', 'Latent\nObesity'],
    ['Underweight\nThin', 'Lack of\nExercise', 'Obese'],
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final idleBg =
        isDark ? const Color(0xFF222936) : const Color(0xFFF3F5F8);
    final border =
        isDark ? ScaleColors.hairlineDark : ScaleColors.hairlineLight;

    return Column(
      children: [
        for (var r = 0; r < 3; r++)
          Row(
            children: [
              for (var c = 0; c < 3; c++)
                Expanded(
                  child: Container(
                    height: 48,
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: r == activeRow && c == activeCol
                          ? ScaleColors.primary
                          : idleBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: r == activeRow && c == activeCol
                            ? ScaleColors.primary
                            : border,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _labels[r][c],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.15,
                        fontWeight: r == activeRow && c == activeCol
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: r == activeRow && c == activeCol
                            ? Colors.white
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Quiet neutral segmental silhouette diagram for 8-electrode muscle & fat.
class SegmentalSilhouetteWidget extends StatelessWidget {
  const SegmentalSilhouetteWidget({
    super.key,
    required this.segmental,
    required this.unit,
    required this.showMuscle,
  });

  final SegmentalMetrics segmental;
  final WeightUnit unit;
  final bool showMuscle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final leftArm =
        showMuscle ? segmental.leftArmMuscleKg : segmental.leftArmFatKg;
    final rightArm =
        showMuscle ? segmental.rightArmMuscleKg : segmental.rightArmFatKg;
    final trunk = showMuscle ? segmental.trunkMuscleKg : segmental.trunkFatKg;
    final leftLeg =
        showMuscle ? segmental.leftLegMuscleKg : segmental.leftLegFatKg;
    final rightLeg =
        showMuscle ? segmental.rightLegMuscleKg : segmental.rightLegFatKg;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F2633) : const Color(0xFFF1F4F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? ScaleColors.hairlineDark : ScaleColors.hairlineLight,
        ),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 224,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size(140, 204),
              painter: _SilhouettePainter(
                color: isDark
                    ? const Color(0xFF475569)
                    : const Color(0xFFCBD5E1),
              ),
            ),
            Positioned(
              top: 32,
              left: 8,
              child: _SegmentChip(label: 'Left Arm', value: unit.format(leftArm)),
            ),
            Positioned(
              top: 32,
              right: 8,
              child:
                  _SegmentChip(label: 'Right Arm', value: unit.format(rightArm)),
            ),
            Positioned(
              top: 92,
              right: 8,
              child: _SegmentChip(label: 'Trunk', value: unit.format(trunk)),
            ),
            Positioned(
              bottom: 16,
              left: 8,
              child: _SegmentChip(label: 'Left Leg', value: unit.format(leftLeg)),
            ),
            Positioned(
              bottom: 16,
              right: 8,
              child:
                  _SegmentChip(label: 'Right Leg', value: unit.format(rightLeg)),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentChip extends StatelessWidget {
  const _SegmentChip({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? ScaleColors.hairlineDark : ScaleColors.hairlineLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              color: ScaleColors.textMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: kTabularStyle.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SilhouettePainter extends CustomPainter {
  _SilhouettePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final cx = size.width / 2;

    canvas.drawCircle(Offset(cx, 20), 14, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, 74), width: 40, height: 66),
        const Radius.circular(12),
      ),
      paint,
    );
    for (final dx in [-38.0, 24.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx + dx, 44, 14, 60),
          const Radius.circular(7),
        ),
        paint,
      );
    }
    for (final dx in [-18.0, 4.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx + dx, 110, 14, 80),
          const Radius.circular(7),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SilhouettePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Top atmospheric wash shown across Home, Trend, Diet, and More tabs.
class DashboardBackdrop extends StatelessWidget {
  const DashboardBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final topColor =
        isDark ? const Color(0xFF192446) : const Color(0xFFEAF0FE);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.24],
          colors: [topColor, bg],
        ),
      ),
      child: child,
    );
  }
}

/// Top profile card shared across Home, Trend, and Diet tabs (matches IF LOGS IN UI).
class DashboardProfileBanner extends StatelessWidget {
  const DashboardProfileBanner({
    super.key,
    required this.profile,
    required this.hasPairedDevice,
    required this.onSwitchProfile,
    required this.onTapDevice,
  });

  final UserProfile profile;
  final bool hasPairedDevice;
  final VoidCallback onSwitchProfile;
  final VoidCallback onTapDevice;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg =
        isDark ? const Color(0x30FFFFFF) : Colors.white.withValues(alpha: 0.9);
    final circleBg =
        isDark ? const Color(0x28FFFFFF) : ScaleColors.primarySoft;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : ScaleColors.hairlineLight,
        ),
      ),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: onSwitchProfile,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: ScaleColors.primary,
                      width: 2,
                    ),
                  ),
                  child: ProfileAvatar(profile: profile, radius: 24),
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(
                      color: ScaleColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.swap_horiz_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: InkWell(
              onTap: onSwitchProfile,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${profile.sex.label}, ${profile.age}yo, ${profile.heightCm.round()}cm',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: ScaleColors.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Icon(
                        Icons.person,
                        size: 13,
                        color: ScaleColors.textMuted,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Material(
            color: circleBg,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: IconButton(
              tooltip: hasPairedDevice ? 'Manage or add scale' : 'Select device',
              icon: Icon(
                Icons.scale_outlined,
                color: hasPairedDevice
                    ? ScaleColors.primary
                    : (isDark ? Colors.white : ScaleColors.textPrimaryLight),
              ),
              onPressed: onTapDevice,
            ),
          ),
        ],
      ),
    );
  }
}
