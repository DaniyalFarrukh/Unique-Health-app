import 'dart:math' as math;

import '../models/scale_models.dart';

/// Clean-room BIA (Bioelectrical Impedance Analysis) calculation engine.
///
/// Computes body composition indicators from raw weight, optional electrical
/// impedance (4-electrode or 8-electrode), and user demographics.
/// When an OEM vendor library (e.g., PPCalculateKit) is integrated later,
/// it can replace or calibrate these formulas behind the same interface.
class BiaCalculator {
  const BiaCalculator._();

  static BodyMeasurement compute({
    required String id,
    required UserProfile profile,
    required double weightKg,
    required DateTime timestamp,
    double? impedanceOhm,
    int? heartRateBpm,
    String? deviceName,
    bool includeSegmental = true,
  }) {
    final heightM = (profile.heightCm / 100.0).clamp(0.8, 2.3);
    final bmi = weightKg / (heightM * heightM);

    // Pregnancy mode avoids BIA body-fat judgments and records safe weight tracking.
    final isPregnancy = profile.mode == ProfileMode.pregnancy;
    final sexFactor = switch (profile.sex) {
      BiologicalSex.male => 1.0,
      BiologicalSex.female => 0.0,
      BiologicalSex.other => 0.5,
    };
    final athleteOffset = profile.mode == ProfileMode.athlete ? -3.2 : 0.0;

    // Combine impedance (when available) with Deurenberg-inspired estimation.
    final baseFat = (1.20 * bmi) +
        (0.23 * profile.age) -
        (10.8 * sexFactor) -
        5.4 +
        athleteOffset;
    final impedanceAdjustment =
        impedanceOhm == null ? 0.0 : ((impedanceOhm - 500.0) / 85.0);

    final bodyFatPercent = isPregnancy
        ? 0.0
        : (baseFat + impedanceAdjustment).clamp(5.0, 55.0);
    final fatMassKg = isPregnancy ? 0.0 : weightKg * (bodyFatPercent / 100.0);
    final leanBodyMassKg = weightKg - fatMassKg;

    final waterFraction = switch (profile.sex) {
      BiologicalSex.male => 0.725,
      BiologicalSex.female => 0.705,
      BiologicalSex.other => 0.715,
    };
    final totalBodyWaterKg =
        isPregnancy ? weightKg * 0.56 : leanBodyMassKg * waterFraction;
    final totalBodyWaterPercent = (totalBodyWaterKg / weightKg) * 100.0;
    final intracellularWaterKg = totalBodyWaterKg * 0.62;
    final extracellularWaterKg = totalBodyWaterKg * 0.38;

    final boneMassKg = (isPregnancy
            ? weightKg * 0.045
            : (leanBodyMassKg * 0.056).clamp(
                math.min(0.2, leanBodyMassKg * 0.056),
                math.max(0.2, 5.5),
              ))
        .toDouble();
    final maxProteinKg = math.max(0.0, weightKg * 0.3);
    final proteinMassKg = (isPregnancy
            ? weightKg * 0.16
            : (leanBodyMassKg - totalBodyWaterKg - boneMassKg).clamp(
                math.min(4.0, maxProteinKg),
                maxProteinKg,
              ))
        .toDouble();
    final proteinPercent = (proteinMassKg / weightKg) * 100.0;

    final skeletalMuscleFactor = switch (profile.sex) {
      BiologicalSex.male => 0.565,
      BiologicalSex.female => 0.525,
      BiologicalSex.other => 0.545,
    };
    final maxMuscleKg = math.max(0.0, leanBodyMassKg * 0.72);
    final rawMuscleKg = leanBodyMassKg * skeletalMuscleFactor +
        (profile.mode == ProfileMode.athlete ? 2.1 : 0.0);
    final skeletalMuscleMassKg = (isPregnancy
            ? leanBodyMassKg * 0.48
            : rawMuscleKg.clamp(math.min(8.0, maxMuscleKg), maxMuscleKg))
        .toDouble();
    final muscleRatePercent = (skeletalMuscleMassKg / weightKg) * 100.0;

    final visceralFatIndex = isPregnancy
        ? 0.0
        : ((bmi - 14.0) * 0.55 + (bodyFatPercent - 12.0) * 0.18)
            .clamp(1.0, 28.0);
    final subcutaneousFatPercent =
        isPregnancy ? 0.0 : (bodyFatPercent * 0.84).clamp(4.0, 48.0);

    // Mifflin-St Jeor BMR
    final bmrSexOffset = switch (profile.sex) {
      BiologicalSex.male => 5.0,
      BiologicalSex.female => -161.0,
      BiologicalSex.other => -78.0,
    };
    final bmrRaw = (10.0 * weightKg) +
        (6.25 * profile.heightCm) -
        (5.0 * profile.age) +
        bmrSexOffset;
    final bmrKcal = bmrRaw.round().clamp(900, 3800);

    final baselineFat = switch (profile.sex) {
      BiologicalSex.male => 17.0,
      BiologicalSex.female => 24.0,
      BiologicalSex.other => 20.5,
    };
    final fatDelta = bodyFatPercent - baselineFat;
    final metabolicAge = isPregnancy
        ? profile.age
        : (profile.age + (fatDelta * 0.35).round()).clamp(16, 85);

    // Body Type 3x3 matrix
    final idealFatMin = switch (profile.sex) {
      BiologicalSex.male => 11.0,
      BiologicalSex.female => 18.0,
      BiologicalSex.other => 14.5,
    };
    final idealFatMax = switch (profile.sex) {
      BiologicalSex.male => 21.0,
      BiologicalSex.female => 28.0,
      BiologicalSex.other => 24.5,
    };
    final fatCol = bodyFatPercent < idealFatMin
        ? 0
        : (bodyFatPercent <= idealFatMax ? 1 : 2);

    final idealMuscleMin = switch (profile.sex) {
      BiologicalSex.male => 40.0,
      BiologicalSex.female => 34.0,
      BiologicalSex.other => 37.0,
    };
    final idealMuscleMax = switch (profile.sex) {
      BiologicalSex.male => 49.0,
      BiologicalSex.female => 42.0,
      BiologicalSex.other => 45.5,
    };
    final muscleRow = muscleRatePercent > idealMuscleMax
        ? 0
        : (muscleRatePercent >= idealMuscleMin ? 1 : 2);

    final bodyTypeLabel = _bodyTypeMatrix[muscleRow][fatCol];

    // Overall Body Score (0-100)
    final bmiPenalty = ((bmi - 21.5).abs() * 2.2).clamp(0.0, 25.0);
    final fatPenalty = isPregnancy
        ? 0.0
        : ((bodyFatPercent - baselineFat).abs() * 1.1).clamp(0.0, 25.0);
    final bodyScore =
        (98.0 - bmiPenalty - fatPenalty).round().clamp(45, 99);

    SegmentalMetrics? segmental;
    if (includeSegmental && !isPregnancy) {
      segmental = SegmentalMetrics(
        leftArmMuscleKg: _round1(skeletalMuscleMassKg * 0.095),
        rightArmMuscleKg: _round1(skeletalMuscleMassKg * 0.098),
        trunkMuscleKg: _round1(skeletalMuscleMassKg * 0.452),
        leftLegMuscleKg: _round1(skeletalMuscleMassKg * 0.176),
        rightLegMuscleKg: _round1(skeletalMuscleMassKg * 0.179),
        leftArmFatKg: _round1(fatMassKg * 0.065),
        rightArmFatKg: _round1(fatMassKg * 0.066),
        trunkFatKg: _round1(fatMassKg * 0.515),
        leftLegFatKg: _round1(fatMassKg * 0.176),
        rightLegFatKg: _round1(fatMassKg * 0.178),
      );
    }

    return BodyMeasurement(
      id: id,
      profileId: profile.id,
      timestamp: timestamp,
      weightKg: _round1(weightKg),
      bmi: _round1(bmi),
      bodyFatPercent: _round1(bodyFatPercent),
      fatMassKg: _round1(fatMassKg),
      leanBodyMassKg: _round1(leanBodyMassKg),
      skeletalMuscleMassKg: _round1(skeletalMuscleMassKg),
      muscleRatePercent: _round1(muscleRatePercent),
      totalBodyWaterPercent: _round1(totalBodyWaterPercent),
      totalBodyWaterKg: _round1(totalBodyWaterKg),
      intracellularWaterKg: _round1(intracellularWaterKg),
      extracellularWaterKg: _round1(extracellularWaterKg),
      proteinMassKg: _round1(proteinMassKg),
      proteinPercent: _round1(proteinPercent),
      boneMassKg: _round1(boneMassKg),
      visceralFatIndex: _round1(visceralFatIndex),
      subcutaneousFatPercent: _round1(subcutaneousFatPercent),
      bmrKcal: bmrKcal,
      metabolicAge: metabolicAge,
      bodyScore: bodyScore,
      bodyTypeLabel: bodyTypeLabel,
      bodyTypeRow: muscleRow,
      bodyTypeCol: fatCol,
      heartRateBpm: heartRateBpm,
      impedanceOhm: impedanceOhm == null ? null : _round1(impedanceOhm),
      deviceName: deviceName,
      isPregnancySafe: isPregnancy,
      segmental: segmental,
    );
  }

  static const List<List<String>> _bodyTypeMatrix = [
    ['Muscular Lean', 'Athletic Standard', 'Overweight Muscular'],
    ['Lean Standard', 'Standard', 'Latent Obesity'],
    ['Underweight Thin', 'Lack of Exercise', 'Obese'],
  ];

  static double _round1(double v) => (v * 10).roundToDouble() / 10.0;

  /// Generates categorized metric insights with gauge thresholds & advice.
  static List<MetricInsight> buildInsights(
    BodyMeasurement m,
    UserProfile profile,
    WeightUnit unit,
  ) {
    final heightM = (profile.heightCm / 100.0).clamp(0.8, 2.3);
    final stdWeightLowKg = 18.5 * heightM * heightM;
    final stdWeightHighKg = 24.9 * heightM * heightM;

    final weightLow = _round1(unit.fromKg(stdWeightLowKg));
    final weightHigh = _round1(unit.fromKg(stdWeightHighKg));
    final displayWeight = _round1(unit.fromKg(m.weightKg));

    final fatLow = switch (profile.sex) {
      BiologicalSex.male => 11.0,
      BiologicalSex.female => 18.0,
      BiologicalSex.other => 14.5,
    };
    final fatHigh = switch (profile.sex) {
      BiologicalSex.male => 21.0,
      BiologicalSex.female => 28.0,
      BiologicalSex.other => 24.5,
    };

    final waterLow = switch (profile.sex) {
      BiologicalSex.male => 55.0,
      BiologicalSex.female => 50.0,
      BiologicalSex.other => 52.5,
    };
    final waterHigh = switch (profile.sex) {
      BiologicalSex.male => 65.0,
      BiologicalSex.female => 60.0,
      BiologicalSex.other => 62.5,
    };

    final muscleLow = switch (profile.sex) {
      BiologicalSex.male => 40.0,
      BiologicalSex.female => 34.0,
      BiologicalSex.other => 37.0,
    };
    final muscleHigh = switch (profile.sex) {
      BiologicalSex.male => 50.0,
      BiologicalSex.female => 44.0,
      BiologicalSex.other => 47.0,
    };

    final insights = <MetricInsight>[
      _makeInsight(
        keyId: 'weight',
        category: 'Body Weight and Basic Indicators',
        title: 'Weight',
        value: displayWeight,
        unit: unit.label,
        description:
            'Total body weight measured in ${unit.label}. Evaluate alongside height, body shape, and body fat percentage for a balanced picture.',
        thresholds: [weightLow, weightHigh],
        zoneLabels: const ['Slightly low', 'Standard', 'Slightly high'],
        lowSummary:
            'Weight is below the standard range for your height; ensure adequate calorie and protein intake.',
        stdSummary:
            'Your weight sits right inside the healthy standard range for your height.',
        highSummary:
            'Weight is above the standard range; combine balanced nutrition with regular aerobic activity.',
        tips:
            'Maintain consistent meal timing, hit daily protein targets, and pair cardio with resistance training.',
      ),
      _makeInsight(
        keyId: 'bmi',
        category: 'Body Weight and Basic Indicators',
        title: 'BMI (Body Mass Index)',
        value: m.bmi,
        unit: '',
        description:
            'BMI compares weight to height squared. It is a quick screening index and should be interpreted alongside muscle mass.',
        thresholds: const [18.5, 25.0, 30.0],
        zoneLabels: const ['Underweight', 'Standard', 'Overweight', 'Obese'],
        lowSummary:
            'BMI is under 18.5, indicating lower overall mass relative to height.',
        stdSummary: 'BMI is within the healthy 18.5–24.9 standard range.',
        highSummary:
            'BMI is elevated above 25.0; check body fat % to distinguish muscle from excess fat.',
        tips:
            'Aim for steady 0.3–0.5 kg weekly adjustments rather than rapid crash diets.',
      ),
    ];

    if (m.isPregnancySafe) {
      return insights;
    }

    insights.addAll([
      _makeInsight(
        keyId: 'body_fat',
        category: 'Fat Analysis',
        title: 'Fat Ratio',
        value: m.bodyFatPercent,
        unit: '%',
        description:
            'Percentage of total body weight composed of adipose tissue, estimated via bioelectrical impedance.',
        thresholds: [fatLow, fatHigh],
        zoneLabels: const ['Under', 'Standard', 'High'],
        lowSummary:
            'Body fat percentage is below the standard baseline; avoid overly aggressive calorie deficits.',
        stdSummary: 'Body fat percentage is well balanced for your profile.',
        highSummary:
            'Body fat percentage is above standard; gradual calorie control and daily movement help reduce fat stores.',
        tips:
            'Prioritize whole foods, 7–8 hours of sleep, and 150+ minutes of weekly moderate exercise.',
      ),
      _makeInsight(
        keyId: 'fat_mass',
        category: 'Fat Analysis',
        title: 'Fat Mass',
        value: _round1(unit.fromKg(m.fatMassKg)),
        unit: unit.label,
        description:
            'Total absolute weight of body fat stored across subcutaneous and visceral compartments.',
        thresholds: [
          _round1(unit.fromKg(m.weightKg * fatLow / 100.0)),
          _round1(unit.fromKg(m.weightKg * fatHigh / 100.0)),
        ],
        zoneLabels: const ['Low', 'Standard', 'High'],
        lowSummary: 'Absolute fat mass is below the typical reference zone.',
        stdSummary: 'Fat mass is proportional to your total body weight.',
        highSummary:
            'Fat mass is elevated; progressive resistance training helps preserve muscle while reducing fat.',
        tips:
            'Track weekly waist and fat mass trends rather than reacting to daily water fluctuations.',
      ),
      _makeInsight(
        keyId: 'subcutaneous_fat',
        category: 'Fat Analysis',
        title: 'Subcutaneous Fat Ratio',
        value: m.subcutaneousFatPercent,
        unit: '%',
        description:
            'Fat stored directly beneath the skin. Healthy levels insulate the body and store energy.',
        thresholds: [fatLow * 0.82, fatHigh * 0.88],
        zoneLabels: const ['Insufficient', 'Standard', 'High'],
        lowSummary: 'Subcutaneous fat reserves are slightly low.',
        stdSummary: 'Subcutaneous fat is in a healthy standard zone.',
        highSummary:
            'Subcutaneous fat is slightly elevated; steady aerobic sessions help mobilize stored energy.',
        tips:
            'Combine daily step goals (8,000+) with strength training twice a week.',
      ),
      _makeInsight(
        keyId: 'visceral_fat',
        category: 'Fat Analysis',
        title: 'Visceral Fat Index',
        value: m.visceralFatIndex,
        unit: '',
        description:
            'Index of fat surrounding internal abdominal organs. Keeping this under 10 supports long-term cardiometabolic health.',
        thresholds: const [1.0, 9.5, 14.5],
        zoneLabels: const ['Low', 'Standard', 'Elevated', 'High'],
        lowSummary: 'Visceral fat index is very low.',
        stdSummary: 'Visceral fat index is within the healthy range (≤ 9).',
        highSummary:
            'Visceral fat index is elevated; reducing refined sugars and adding brisk cardio is highly effective.',
        tips:
            'Limit liquid calories, manage evening stress, and stay consistent with aerobic workouts.',
      ),
      _makeInsight(
        keyId: 'muscle_rate',
        category: 'Muscle & Hydration',
        title: 'Skeletal Muscle Rate',
        value: m.muscleRatePercent,
        unit: '%',
        description:
            'Proportion of skeletal muscle attached to bones that drives posture, strength, and resting metabolism.',
        thresholds: [muscleLow, muscleHigh],
        zoneLabels: const ['Low', 'Standard', 'High'],
        lowSummary:
            'Muscle ratio is below standard; progressive resistance exercise and protein intake can raise it.',
        stdSummary: 'Healthy skeletal muscle ratio supporting daily strength.',
        highSummary:
            'Strong skeletal muscle ratio—typical of consistent athletic training.',
        tips:
            'Aim for 1.4–1.8 g protein per kg of body weight and 2–4 resistance sessions weekly.',
      ),
      _makeInsight(
        keyId: 'water',
        category: 'Muscle & Hydration',
        title: 'Total Body Water',
        value: m.totalBodyWaterPercent,
        unit: '%',
        description:
            'Percentage of body weight made up of water, supporting nutrient transport, temperature control, and recovery.',
        thresholds: [waterLow, waterHigh],
        zoneLabels: const ['Low', 'Standard', 'High'],
        lowSummary:
            'Hydration percentage is slightly low; increase water intake across the day.',
        stdSummary: 'Body hydration level is well balanced.',
        highSummary:
            'Body water percentage is high (common in lean/muscular physiques or after hydration).',
        tips:
            'Drink water steadily throughout the day and weigh in at a consistent morning time.',
      ),
      _makeInsight(
        keyId: 'protein',
        category: 'Muscle & Hydration',
        title: 'Protein Ratio',
        value: m.proteinPercent,
        unit: '%',
        description:
            'Reflects body protein stores essential for muscle repair, enzymes, and immune function.',
        thresholds: const [15.5, 20.5],
        zoneLabels: const ['Low', 'Standard', 'High'],
        lowSummary:
            'Protein ratio is slightly low; consider adding lean protein sources to each meal.',
        stdSummary: 'Body protein levels are in the standard range.',
        highSummary: 'Protein stores are strong.',
        tips:
            'Include eggs, yogurt, fish, poultry, tofu, or legumes across main meals.',
      ),
      _makeInsight(
        keyId: 'bone_mass',
        category: 'Bone & Metabolic',
        title: 'Bone Mass',
        value: _round1(unit.fromKg(m.boneMassKg)),
        unit: unit.label,
        description:
            'Estimated mineral content of the skeleton. Weight-bearing movement helps maintain bone density.',
        thresholds: [
          _round1(unit.fromKg(profile.sex == BiologicalSex.male ? 2.4 : 1.8)),
          _round1(unit.fromKg(profile.sex == BiologicalSex.male ? 3.6 : 2.9)),
        ],
        zoneLabels: const ['Low', 'Standard', 'Strong'],
        lowSummary:
            'Estimated bone mineral mass is slightly below average; prioritize vitamin D, calcium, and resistance exercise.',
        stdSummary: 'Bone mass is within the normal range.',
        highSummary: 'Strong estimated skeletal bone mass.',
        tips:
            'Include weight-bearing movement (walking, squats, stairs) and calcium-rich foods.',
      ),
      _makeInsight(
        keyId: 'bmr',
        category: 'Bone & Metabolic',
        title: 'Basal Metabolic Rate',
        value: m.bmrKcal.toDouble(),
        unit: 'kcal',
        description:
            'Estimated daily energy your body burns at complete rest to sustain breathing, circulation, and organs.',
        thresholds: [
          profile.sex == BiologicalSex.male ? 1450 : 1150,
          profile.sex == BiologicalSex.male ? 2050 : 1650,
        ],
        zoneLabels: const ['Low', 'Standard', 'High'],
        lowSummary:
            'Resting energy burn is relatively low; building lean muscle gently increases BMR.',
        stdSummary: 'Basal metabolic rate aligns well with your body size.',
        highSummary: 'High resting calorie burn driven by larger lean mass.',
        tips:
            'Use your BMR + activity multiplier to set realistic daily nutrition goals in the Diet tab.',
      ),
    ]);

    return insights;
  }

  static MetricInsight _makeInsight({
    required String keyId,
    required String category,
    required String title,
    required double value,
    required String unit,
    required String description,
    required List<double> thresholds,
    required List<String> zoneLabels,
    required String lowSummary,
    required String stdSummary,
    required String highSummary,
    required String tips,
  }) {
    final MetricStatusLevel status;
    final String summary;

    if (value < thresholds.first) {
      status = MetricStatusLevel.slightlyLow;
      summary = lowSummary;
    } else if (thresholds.length == 2) {
      if (value <= thresholds[1]) {
        status = MetricStatusLevel.standard;
        summary = stdSummary;
      } else {
        status = MetricStatusLevel.slightlyHigh;
        summary = highSummary;
      }
    } else {
      // 4-zone bar (3 thresholds)
      if (value <= thresholds[1]) {
        status = MetricStatusLevel.standard;
        summary = stdSummary;
      } else if (value <= thresholds[2]) {
        status = MetricStatusLevel.slightlyHigh;
        summary = highSummary;
      } else {
        status = MetricStatusLevel.high;
        summary = highSummary;
      }
    }

    final span = math.max(1.0, thresholds.last - thresholds.first);
    final minBound = math.max(0.0, thresholds.first - span * 0.5);
    final maxBound = thresholds.last + span * 0.5;

    final formatted =
        unit.isEmpty ? value.toStringAsFixed(1) : '${value.toStringAsFixed(1)} $unit';

    return MetricInsight(
      keyId: keyId,
      category: category,
      title: title,
      formattedValue: formatted,
      numericValue: value,
      unit: unit,
      description: description,
      status: status,
      statusSummary: summary,
      tips: tips,
      thresholds: thresholds,
      zoneLabels: zoneLabels,
      minBound: minBound,
      maxBound: maxBound,
    );
  }
}
