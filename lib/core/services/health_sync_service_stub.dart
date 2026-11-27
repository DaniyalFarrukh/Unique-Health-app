import '../models/scale_models.dart';
import 'health_sync_service.dart';

Future<HealthSyncResult> requestHealthPermission() async =>
    const HealthSyncResult(
      ok: false,
      message: 'Health Connect / Apple Health requires Android or iOS.',
    );

Future<HealthSyncResult> pushHealthMeasurement(BodyMeasurement m) async =>
    const HealthSyncResult(ok: false, message: 'Health sync skipped on web.');

Future<HealthSyncResult> pushHealthHeightCm(double heightCm) async =>
    const HealthSyncResult(ok: false, message: 'Health sync skipped on web.');

Future<HealthSyncResult> pushHealthMeal(MealLogEntry meal) async =>
    const HealthSyncResult(ok: false, message: 'Health sync skipped on web.');

Future<List<ExternalWeightSample>> pullRecentHealthWeights({
  Duration lookback = const Duration(days: 30),
}) async =>
    const [];
