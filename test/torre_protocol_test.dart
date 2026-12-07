import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:scale/features/ble/torre_protocol.dart';

Uint8List _hex(String h) => Uint8List.fromList([
      for (var i = 0; i < h.length; i += 2)
        int.parse(h.substring(i, i + 2), radix: 16),
    ]);

void main() {
  // Real FFF3 captures from the CF2005_G (see docs/scale-protocol).
  test('decodes live, locked and complete frames', () {
    final rising = TorreCodec.parseLive(_hex('010d01005825000000000000000000'))!;
    expect(rising.weightKg, 95.60);
    expect(rising.weightState, TorreWeightState.measuring);

    final locked = TorreCodec.parseLive(_hex('010d05005825000000000000000000'))!;
    expect(locked.weightState, TorreWeightState.locked);

    final failed = TorreCodec.parseLive(_hex('010d35805825000000000000000000'))!;
    expect(failed.impedanceState, TorreSubState.failed);
    expect(failed.measurementComplete, isTrue);

    final off = TorreCodec.parseLive(_hex('010d0d400000000000000000000000'))!;
    expect(off.weightState, TorreWeightState.leftScale);
    expect(off.poweringOff, isTrue);
  });

  test('full 8-electrode capture yields weight, impedance and heart rate', () {
    final acc = TorreMeasurementAccumulator();
    final capture = [
      '010d25004925000000140603640000',
      '030c1f01860cf10c0b01f40b1c0c',
      '030c1f03e40a630bd900850abd0b',
      '0212030006080c00ccdc3c5041017d2054666d50',
      '02120c00a3a4da00f4102140dface431d111dc40',
      '020a1000ac58f121a7d60b20',
      '010da5804925006300140603640000',
    ];
    var done = false;
    for (final h in capture) {
      done = acc.add(TorreCodec.parse(_hex(h)));
    }
    expect(done, isTrue);
    expect(acc.last!.weightKg, 95.45);
    expect(acc.heartRateBpm, 99);
    expect(acc.segments[1]!.rightArm, closeTo(320.6, 0.01));
    expect(acc.segments[1]!.trunk, closeTo(26.7, 0.01));
    expect(acc.wholeBodyImpedanceOhm, isNotNull);
    expect(acc.wholeBodyImpedanceOhm!, inInclusiveRange(450, 750));
  });

  test('impedance error packet marks the measurement as failed', () {
    final acc = TorreMeasurementAccumulator();
    acc.add(TorreCodec.parse(_hex('030c1f01860cf10c0b01f40b1c0c')));
    acc.add(TorreCodec.parse(_hex('1603000000')));
    expect(acc.impedanceFailed, isTrue);
    expect(acc.wholeBodyImpedanceOhm, isNull);
  });
}
