import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/models/scale_models.dart';
import 'lefu_config.dart';

/// Encrypted 8-electrode impedances as delivered by the Lefu SDK.
class Lefu8ElectrodeImpedance {
  const Lefu8ElectrodeImpedance({
    required this.z20LeftArm,
    required this.z20LeftLeg,
    required this.z20RightArm,
    required this.z20RightLeg,
    required this.z20Trunk,
    required this.z100LeftArm,
    required this.z100LeftLeg,
    required this.z100RightArm,
    required this.z100RightLeg,
    required this.z100Trunk,
  });

  final int z20LeftArm, z20LeftLeg, z20RightArm, z20RightLeg, z20Trunk;
  final int z100LeftArm, z100LeftLeg, z100RightArm, z100RightLeg, z100Trunk;

  bool get isValid => [
        z20LeftArm, z20LeftLeg, z20RightArm, z20RightLeg, z20Trunk,
        z100LeftArm, z100LeftLeg, z100RightArm, z100RightLeg, z100Trunk,
      ].every((v) => v > 0);

  Map<String, String> toQuery() => {
        'z20KhzLeftArmEnCode': '$z20LeftArm',
        'z20KhzLeftLegEnCode': '$z20LeftLeg',
        'z20KhzRightArmEnCode': '$z20RightArm',
        'z20KhzRightLegEnCode': '$z20RightLeg',
        'z20KhzTrunkEnCode': '$z20Trunk',
        'z100KhzLeftArmEnCode': '$z100LeftArm',
        'z100KhzLeftLegEnCode': '$z100LeftLeg',
        'z100KhzRightArmEnCode': '$z100RightArm',
        'z100KhzRightLegEnCode': '$z100RightLeg',
        'z100KhzTrunkEnCode': '$z100Trunk',
      };
}

class LefuCloudException implements Exception {
  LefuCloudException(this.code, this.message);
  final int code;
  final String message;
  @override
  String toString() => 'Lefu cloud error $code: $message';
}

/// Calls Lefu's cloud body-composition library (AC 8-electrode algorithm).
///
/// Needs the AC_H8 library approved for our AppKey on the open platform;
/// until then the API answers code 4016 and the app falls back to its own
/// estimate.
class LefuCloudCalculator {
  LefuCloudCalculator({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  String? _token;
  DateTime _tokenExpiry = DateTime.fromMillisecondsSinceEpoch(0);

  /// CF2005_G reports calculate type alternate8_3 (12), which maps to product 5.
  static int productForCalculateType(int calculateType) => switch (calculateType) {
        4 => 1, // alternate8
        7 => 4, // alternate8_0
        8 => 3, // alternate8_1
        11 => 7, // alternate8_2
        12 => 5, // alternate8_3
        13 || 14 => 6, // alternate8_4 / alternate8_5
        _ => 5,
      };

  Future<String> _getToken() async {
    if (_token != null && DateTime.now().isBefore(_tokenExpiry)) return _token!;
    final res = await _client.post(
      Uri.parse('${LefuConfig.apiBase}/openapi/user/refreshToken'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'appKey': LefuConfig.appKey,
        'appSecret': LefuConfig.appSecret,
      }),
    );
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (body['code'] != 200) {
      throw LefuCloudException(body['code'] as int? ?? -1, '${body['msg']}');
    }
    final data = body['data'] as Map<String, dynamic>;
    _token = data['token'] as String;
    final exp = (data['expireTime'] as num?)?.toInt() ?? 0;
    _tokenExpiry = DateTime.fromMillisecondsSinceEpoch(exp * 1000)
        .subtract(const Duration(minutes: 5));
    return _token!;
  }

  /// Returns the metric values keyed by Lefu `bodyParamKey`.
  Future<Map<String, double>> calculate8Electrode({
    required UserProfile profile,
    required double weightKg,
    required int heartRate,
    required Lefu8ElectrodeImpedance impedance,
    int product = 5,
  }) async {
    final token = await _getToken();
    final uri = Uri.parse(
      '${LefuConfig.apiBase}/openapi-bodydata/bodyData/V1_7_1/getAcLfBodyData8',
    ).replace(queryParameters: {
      'age': '${profile.age.clamp(6, 99)}',
      'sex': profile.sex == BiologicalSex.male ? '1' : '0',
      'height': profile.heightCm.clamp(90, 220).toStringAsFixed(1),
      'weightKg': weightKg.clamp(10, 200).toStringAsFixed(2),
      'heartRate': '$heartRate',
      'product': '$product',
      'standardType': '1',
      ...impedance.toQuery(),
    });
    final res = await _client.get(
      uri,
      headers: {'token': token, 'Accept-Language': 'en'},
    );
    return parseResponse(res.body);
  }

  /// Parses `{code, data: {errorType, lefuBodyData: [{bodyParamKey, currentValue}]}}`.
  @visibleForTesting
  static Map<String, double> parseResponse(String responseBody) {
    final body = jsonDecode(responseBody) as Map<String, dynamic>;
    if (body['code'] != 200) {
      throw LefuCloudException(body['code'] as int? ?? -1, '${body['msg']}');
    }
    final data = body['data'] as Map<String, dynamic>;
    final err = data['errorType'];
    if (err != null && err != 'PP_ERROR_TYPE_NONE') {
      throw LefuCloudException(-2, '$err');
    }
    final out = <String, double>{};
    for (final item in (data['lefuBodyData'] as List? ?? const [])) {
      final m = item as Map<String, dynamic>;
      final key = m['bodyParamKey'] as String?;
      final v = m['currentValue'];
      if (key != null && v is num) out[key] = v.toDouble();
    }
    return out;
  }

  /// Overlays Lefu's values on an app-computed [base] measurement. Any metric
  /// Lefu did not return keeps the app's own value.
  static BodyMeasurement applyToMeasurement(
    BodyMeasurement base,
    Map<String, double> v,
  ) {
    double? pick(List<String> keys) {
      for (final k in keys) {
        final x = v[k];
        if (x != null) return x;
      }
      return null;
    }

    final fatPct = pick(['ppFat']) ?? base.bodyFatPercent;
    final fatKg = pick(['ppBodyfatKg', 'ppFatMass']) ?? base.weightKg * fatPct / 100;
    final waterKg = pick(['ppWaterKg', 'ppWaterMass']) ?? base.totalBodyWaterKg;
    final muscleKg = pick(['ppBodySkeletalKg', 'ppSkeletalMuscleMass']) ??
        base.skeletalMuscleMassKg;
    final proteinKg = pick(['ppProteinKg']) ?? base.proteinMassKg;

    SegmentalMetrics? seg = base.segmental;
    final segKeys = [
      'ppMuscleKgLeftArm', 'ppMuscleKgRightArm', 'ppMuscleKgTrunk',
      'ppMuscleKgLeftLeg', 'ppMuscleKgRightLeg', 'ppBodyFatKgLeftArm',
      'ppBodyFatKgRightArm', 'ppBodyFatKgTrunk', 'ppBodyFatKgLeftLeg',
      'ppBodyFatKgRightLeg',
    ];
    if (segKeys.every(v.containsKey)) {
      seg = SegmentalMetrics(
        leftArmMuscleKg: v['ppMuscleKgLeftArm']!,
        rightArmMuscleKg: v['ppMuscleKgRightArm']!,
        trunkMuscleKg: v['ppMuscleKgTrunk']!,
        leftLegMuscleKg: v['ppMuscleKgLeftLeg']!,
        rightLegMuscleKg: v['ppMuscleKgRightLeg']!,
        leftArmFatKg: v['ppBodyFatKgLeftArm']!,
        rightArmFatKg: v['ppBodyFatKgRightArm']!,
        trunkFatKg: v['ppBodyFatKgTrunk']!,
        leftLegFatKg: v['ppBodyFatKgLeftLeg']!,
        rightLegFatKg: v['ppBodyFatKgRightLeg']!,
      );
    }

    return BodyMeasurement(
      id: base.id,
      profileId: base.profileId,
      timestamp: base.timestamp,
      weightKg: base.weightKg,
      bmi: pick(['ppBMI', 'ppBmi']) ?? base.bmi,
      bodyFatPercent: fatPct,
      fatMassKg: fatKg,
      leanBodyMassKg:
          pick(['ppLoseFatWeightKg', 'ppLbm', 'ppFfm']) ?? base.weightKg - fatKg,
      skeletalMuscleMassKg: muscleKg,
      muscleRatePercent: pick(['ppBodySkeletal', 'ppSkeletalMusclePercentage']) ??
          muscleKg / base.weightKg * 100,
      totalBodyWaterPercent:
          pick(['ppWaterPercentage']) ?? waterKg / base.weightKg * 100,
      totalBodyWaterKg: waterKg,
      intracellularWaterKg: pick(['ppWaterICWKg']) ?? base.intracellularWaterKg,
      extracellularWaterKg: pick(['ppWaterECWKg']) ?? base.extracellularWaterKg,
      proteinMassKg: proteinKg,
      proteinPercent: pick(['ppProteinPercentage', 'ppProtein']) ??
          proteinKg / base.weightKg * 100,
      boneMassKg: pick(['ppBoneKg', 'ppBoneMass']) ?? base.boneMassKg,
      visceralFatIndex:
          pick(['ppVisceralFat', 'ppVisceralFatLevel']) ?? base.visceralFatIndex,
      subcutaneousFatPercent:
          pick(['ppBodyFatSubCutPercentage', 'ppSubcutaneousFat']) ??
              base.subcutaneousFatPercent,
      bmrKcal: (pick(['ppBMR', 'ppBmr']) ?? base.bmrKcal.toDouble()).round(),
      metabolicAge: (pick(['ppBodyAge']) ?? base.metabolicAge.toDouble()).round(),
      bodyScore: (pick(['ppBodyScore']) ?? base.bodyScore.toDouble()).round(),
      bodyTypeLabel: base.bodyTypeLabel,
      bodyTypeRow: base.bodyTypeRow,
      bodyTypeCol: base.bodyTypeCol,
      heartRateBpm: base.heartRateBpm,
      impedanceOhm: base.impedanceOhm,
      deviceName: base.deviceName,
      isPregnancySafe: base.isPregnancySafe,
      segmental: seg,
    );
  }
}
