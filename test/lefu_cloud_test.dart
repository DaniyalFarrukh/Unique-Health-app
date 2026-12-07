import 'package:flutter_test/flutter_test.dart';
import 'package:scale/core/models/scale_models.dart';
import 'package:scale/core/services/bia_calculator.dart';
import 'package:scale/features/ble/lefu/lefu_cloud_calculator.dart';

void main() {
  const profile = UserProfile(
    id: 'u1',
    name: 'Test',
    sex: BiologicalSex.male,
    age: 30,
    heightCm: 178,
    targetWeightKg: 85,
  );

  test('parses Lefu cloud response and overlays values', () {
    const body = '{"code":200,"msg":"ok","data":{"version":"AC_8E","errorType":"PP_ERROR_TYPE_NONE","lefuBodyData":['
        '{"bodyParamKey":"ppFat","currentValue":27.4},'
        '{"bodyParamKey":"ppBMR","currentValue":1890},'
        '{"bodyParamKey":"ppBoneKg","currentValue":3.6},'
        '{"bodyParamKey":"ppVisceralFat","currentValue":12}]}}';
    final values = LefuCloudCalculator.parseResponse(body);
    expect(values['ppFat'], 27.4);

    final base = BiaCalculator.compute(
      id: 'm1',
      profile: profile,
      weightKg: 95.45,
      timestamp: DateTime(2026, 12, 7),
      heartRateBpm: 99,
    );
    final m = LefuCloudCalculator.applyToMeasurement(base, values);
    expect(m.bodyFatPercent, 27.4);
    expect(m.fatMassKg, closeTo(base.weightKg * 0.274, 0.01));
    expect(m.bmrKcal, 1890);
    expect(m.boneMassKg, 3.6);
    expect(m.visceralFatIndex, 12);
    expect(m.weightKg, base.weightKg);
    expect(m.heartRateBpm, 99);
  });

  test('throws on unauthorised library (code 4016)', () {
    expect(
      () => LefuCloudCalculator.parseResponse('{"code":4016,"msg":"contact support"}'),
      throwsA(isA<LefuCloudException>()),
    );
  });

  test('CF2005_G calculate type 12 maps to product 5', () {
    expect(LefuCloudCalculator.productForCalculateType(12), 5);
  });
}
