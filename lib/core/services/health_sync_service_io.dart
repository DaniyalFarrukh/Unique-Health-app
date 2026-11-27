import 'dart:io' show Platform;

import 'package:health/health.dart' as hk;

import '../models/scale_models.dart';
import 'health_sync_service.dart';

final hk.Health _health = hk.Health();
bool _configured = false;

List<hk.HealthDataType> _typesForPlatform() => [
      hk.HealthDataType.WEIGHT,
      hk.HealthDataType.BODY_FAT_PERCENTAGE,
      hk.HealthDataType.LEAN_BODY_MASS,
      hk.HealthDataType.HEART_RATE,
      hk.HealthDataType.HEIGHT,
      hk.HealthDataType.NUTRITION,
      if (Platform.isIOS) hk.HealthDataType.BODY_MASS_INDEX,
    ];

Future<void> _ensureConfigured() async {
  if (_configured) return;
  await _health.configure();
  _configured = true;
}

hk.RecordingMethod _recordingMethodFor(BodyMeasurement m) =>
    m.deviceName == 'Manual Entry'
        ? hk.RecordingMethod.manual
        : hk.RecordingMethod.automatic;

hk.MealType _toHkMealType(MealType type) => switch (type) {
      MealType.breakfast => hk.MealType.BREAKFAST,
      MealType.lunch => hk.MealType.LUNCH,
      MealType.dinner => hk.MealType.DINNER,
      MealType.snack => hk.MealType.SNACK,
    };

Future<HealthSyncResult> requestHealthPermission() async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return const HealthSyncResult(
      ok: false,
      message: 'Health sync is available on Android and iOS.',
    );
  }
  try {
    await _ensureConfigured();
    if (Platform.isAndroid) {
      final status = await _health.getHealthConnectSdkStatus();
      if (status == hk.HealthConnectSdkStatus.sdkUnavailable) {
        return const HealthSyncResult(
          ok: false,
          message: 'Health Connect is unavailable on this device.',
        );
      }
      if (status ==
          hk.HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired) {
        await _health.installHealthConnect();
        return const HealthSyncResult(
          ok: false,
          message: 'Install or update Health Connect, then retry.',
        );
      }
    }

    final types = _typesForPlatform();
    final perms = List<hk.HealthDataAccess>.filled(
      types.length,
      hk.HealthDataAccess.READ_WRITE,
    );
    final granted =
        await _health.requestAuthorization(types, permissions: perms);
    return HealthSyncResult(
      ok: granted,
      message: granted
          ? 'Health permissions granted.'
          : 'Health permissions were declined.',
    );
  } catch (e) {
    return HealthSyncResult(ok: false, message: 'Health error: $e');
  }
}

Future<HealthSyncResult> pushHealthMeasurement(BodyMeasurement m) async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return const HealthSyncResult(ok: false, message: 'Skipped on desktop.');
  }
  try {
    await _ensureConfigured();
    final t = m.timestamp;
    final method = _recordingMethodFor(m);

    var ok = await _health.writeHealthData(
      value: m.weightKg,
      type: hk.HealthDataType.WEIGHT,
      startTime: t,
      endTime: t,
      recordingMethod: method,
    );

    if (!m.isPregnancySafe) {
      // Apple HealthKit HKUnit.percent() expects 0.0..1.0; Android expects 0..100.
      final bodyFatValue =
          Platform.isIOS ? m.bodyFatPercent / 100.0 : m.bodyFatPercent;
      ok = await _health.writeHealthData(
            value: bodyFatValue,
            type: hk.HealthDataType.BODY_FAT_PERCENTAGE,
            startTime: t,
            endTime: t,
            recordingMethod: method,
          ) &&
          ok;
      ok = await _health.writeHealthData(
            value: m.leanBodyMassKg,
            type: hk.HealthDataType.LEAN_BODY_MASS,
            startTime: t,
            endTime: t,
            recordingMethod: method,
          ) &&
          ok;
      if (Platform.isIOS) {
        await _health.writeHealthData(
          value: m.bmi,
          type: hk.HealthDataType.BODY_MASS_INDEX,
          startTime: t,
          endTime: t,
          recordingMethod: method,
        );
      }
    }

    if (m.heartRateBpm != null) {
      await _health.writeHealthData(
        value: m.heartRateBpm!.toDouble(),
        type: hk.HealthDataType.HEART_RATE,
        startTime: t,
        endTime: t,
        recordingMethod: method,
      );
    }

    return HealthSyncResult(
      ok: ok,
      message: ok ? 'Synced to system health.' : 'Partial health sync.',
    );
  } catch (e) {
    return HealthSyncResult(ok: false, message: 'Sync failed: $e');
  }
}

Future<HealthSyncResult> pushHealthHeightCm(double heightCm) async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return const HealthSyncResult(ok: false, message: 'Skipped on desktop.');
  }
  try {
    await _ensureConfigured();
    final now = DateTime.now();
    final ok = await _health.writeHealthData(
      value: heightCm / 100.0,
      type: hk.HealthDataType.HEIGHT,
      startTime: now,
      endTime: now,
      recordingMethod: hk.RecordingMethod.manual,
    );
    return HealthSyncResult(
      ok: ok,
      message: ok ? 'Height synced.' : 'Height sync failed.',
    );
  } catch (e) {
    return HealthSyncResult(ok: false, message: 'Height sync failed: $e');
  }
}

Future<HealthSyncResult> pushHealthMeal(MealLogEntry meal) async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    return const HealthSyncResult(ok: false, message: 'Skipped on desktop.');
  }
  try {
    await _ensureConfigured();
    final ok = await _health.writeMeal(
      mealType: _toHkMealType(meal.mealType),
      startTime: meal.timestamp,
      endTime: meal.timestamp.add(const Duration(minutes: 1)),
      name: meal.foodName,
      caloriesConsumed: meal.calories,
      protein: meal.proteinG,
      fatTotal: meal.fatG,
      carbohydrates: meal.carbsG,
      recordingMethod: hk.RecordingMethod.manual,
    );
    return HealthSyncResult(
      ok: ok,
      message: ok ? 'Meal synced.' : 'Meal sync failed.',
    );
  } catch (e) {
    return HealthSyncResult(ok: false, message: 'Meal sync failed: $e');
  }
}

Future<List<ExternalWeightSample>> pullRecentHealthWeights({
  Duration lookback = const Duration(days: 30),
}) async {
  if (!Platform.isAndroid && !Platform.isIOS) return const [];
  try {
    await _ensureConfigured();
    final now = DateTime.now();
    final start = now.subtract(lookback);
    final points = await _health.getHealthDataFromTypes(
      types: const [
        hk.HealthDataType.WEIGHT,
        hk.HealthDataType.BODY_FAT_PERCENTAGE,
      ],
      startTime: start,
      endTime: now,
      limit: 50,
    );

    final fats = points
        .where((p) => p.type == hk.HealthDataType.BODY_FAT_PERCENTAGE)
        .toList();

    final results = <ExternalWeightSample>[];
    for (final p in points) {
      if (p.type != hk.HealthDataType.WEIGHT) continue;
      final val = p.value;
      if (val is! hk.NumericHealthValue) continue;

      double? matchedFat;
      for (final f in fats) {
        if (f.dateTo.difference(p.dateTo).abs().inSeconds <= 60 &&
            f.value is hk.NumericHealthValue) {
          final rawFat = (f.value as hk.NumericHealthValue).numericValue.toDouble();
          matchedFat = (Platform.isIOS && rawFat <= 1.0) ? rawFat * 100.0 : rawFat;
          break;
        }
      }

      results.add(
        ExternalWeightSample(
          timestamp: p.dateTo,
          weightKg: val.numericValue.toDouble(),
          bodyFatPercent: matchedFat,
          sourceId: p.sourceId,
          sourceName: p.sourceName,
        ),
      );
    }
    return results;
  } catch (_) {
    return const [];
  }
}
