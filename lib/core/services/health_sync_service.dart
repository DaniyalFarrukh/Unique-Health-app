import 'package:flutter/foundation.dart';

import '../models/scale_models.dart';
import 'health_sync_service_stub.dart'
    if (dart.library.io) 'health_sync_service_io.dart' as impl;

class HealthSyncResult {
  const HealthSyncResult({required this.ok, required this.message});
  final bool ok;
  final String message;
}

class ExternalWeightSample {
  const ExternalWeightSample({
    required this.timestamp,
    required this.weightKg,
    this.bodyFatPercent,
    this.sourceId,
    this.sourceName,
  });

  final DateTime timestamp;
  final double weightKg;
  final double? bodyFatPercent;
  final String? sourceId;
  final String? sourceName;
}

abstract final class HealthSyncService {
  static const String appBundleId = 'com.example.scale';

  static String get platformServiceName =>
      defaultTargetPlatform == TargetPlatform.iOS
          ? 'Apple Health'
          : 'Health Connect';

  /// Only the primary, non-guest profile should sync with the phone's Health app.
  static bool canSyncProfile({
    required UserProfile profile,
    required bool isGuestMode,
  }) =>
      !isGuestMode && profile.isPrimary;

  /// Filters out samples created by this app or within 60s of an existing entry.
  static List<ExternalWeightSample> deduplicateWeightSamples(
    List<ExternalWeightSample> external,
    List<BodyMeasurement> existing, {
    String ownSourceId = appBundleId,
  }) {
    return external.where((sample) {
      if (sample.sourceId == ownSourceId) return false;
      final isDuplicate = existing.any(
        (m) => m.timestamp.difference(sample.timestamp).abs().inSeconds <= 60,
      );
      return !isDuplicate;
    }).toList();
  }

  static Future<HealthSyncResult> requestPermission() =>
      impl.requestHealthPermission();

  static Future<HealthSyncResult> pushMeasurement(BodyMeasurement m) =>
      impl.pushHealthMeasurement(m);

  static Future<HealthSyncResult> pushHeightCm(double heightCm) =>
      impl.pushHealthHeightCm(heightCm);

  static Future<HealthSyncResult> pushMeal(MealLogEntry meal) =>
      impl.pushHealthMeal(meal);

  static Future<List<ExternalWeightSample>> pullRecentWeights({
    Duration lookback = const Duration(days: 30),
  }) =>
      impl.pullRecentHealthWeights(lookback: lookback);
}
