import 'dart:typed_data';

/// Unique Health CF2005_G (Lefu "Torre"/"Borre" family) BLE protocol.
///
/// Decoded from the real scale (BLE MAC CF:EA:09:21:40:45, fw 003.007.001.000).
/// Full spec: docs/scale-protocol/Unique_Health_Scale_BLE_Protocol.pdf.
///
/// Service 0xFFF0:
///   FFF1  commands + replies (write with response, notify)
///   FFF2  data channel (write without response, notify)
///   FFF3  live measurement notifications
class TorreUuids {
  TorreUuids._();

  static const String service = '0000fff0-0000-1000-8000-00805f9b34fb';
  static const String cmdChar = '0000fff1-0000-1000-8000-00805f9b34fb';
  static const String dataChar = '0000fff2-0000-1000-8000-00805f9b34fb';
  static const String liveChar = '0000fff3-0000-1000-8000-00805f9b34fb';

  /// Lefu manufacturer-data company id seen in the CF2005_G advertisement.
  static const int manufacturerId = 0xCF64;
}

enum TorreWeightState { measuring, locked, overload, leftScale }

enum TorreSubState { notMeasured, measuring, ok, failed }

/// One 0x01 live frame from FFF3 (15 bytes).
class TorreLiveFrame {
  const TorreLiveFrame({
    required this.weightKg,
    required this.unitCode,
    required this.weightState,
    required this.impedanceState,
    required this.heartRateState,
    required this.heartRateBpm,
    required this.measurementComplete,
    required this.poweringOff,
  });

  /// Always kilograms; [unitCode] only says how the scale displays it.
  final double weightKg;

  /// 0 kg, 1 lb, 2 jin, 3 st, 4 st:lb.
  final int unitCode;
  final TorreWeightState weightState;
  final TorreSubState impedanceState;
  final TorreSubState heartRateState;
  final int? heartRateBpm;
  final bool measurementComplete;
  final bool poweringOff;
}

/// Plain segment impedance from a 0x03 packet, in ohms.
/// Order: rightArm, leftArm, trunk, rightLeg, leftLeg.
class TorreSegmentImpedance {
  const TorreSegmentImpedance(this.index, this.ohms);

  /// Frequency slot reported by the scale (1 and 3 seen in captures).
  final int index;
  final List<double> ohms;

  double get rightArm => ohms[0];
  double get leftArm => ohms[1];
  double get trunk => ohms[2];
  double get rightLeg => ohms[3];
  double get leftLeg => ohms[4];

  /// Approximate whole-body (hand-to-foot) impedance: arm + trunk + leg.
  double get wholeBody =>
      (rightArm + leftArm) / 2 + trunk + (rightLeg + leftLeg) / 2;
}

sealed class TorrePacket {
  const TorrePacket();
}

class TorreLivePacket extends TorrePacket {
  const TorreLivePacket(this.frame);
  final TorreLiveFrame frame;
}

class TorreImpedancePacket extends TorrePacket {
  const TorreImpedancePacket(this.segments);
  final TorreSegmentImpedance segments;
}

/// 0x02 encrypted impedance; only Lefu's calculation library can use it.
class TorreEncryptedImpedancePacket extends TorrePacket {
  const TorreEncryptedImpedancePacket(this.raw);
  final Uint8List raw;
}

/// 0x16 impedance failure: a hand or foot lost contact.
class TorreImpedanceErrorPacket extends TorrePacket {
  const TorreImpedanceErrorPacket(this.limbMask);
  final int limbMask;
}

class TorreUnknownPacket extends TorrePacket {
  const TorreUnknownPacket(this.raw);
  final Uint8List raw;
}

class TorreCodec {
  TorreCodec._();

  static int _u16(List<int> d, int o) => d[o] | (d[o + 1] << 8);

  static TorreLiveFrame? parseLive(List<int> d) {
    if (d.length < 12 || (d[0] != 0x01 && d[0] != 0x11)) return null;
    final f1 = d[2];
    final f2 = d[3];
    final w = f1 & 0x0C;
    final imp = f1 & 0x30;
    final hr = f1 & 0xC0;
    TorreSubState sub(int v, int measuring, int ok, int failed) =>
        v == failed
            ? TorreSubState.failed
            : v == ok
                ? TorreSubState.ok
                : v == measuring
                    ? TorreSubState.measuring
                    : TorreSubState.notMeasured;
    final hrState = sub(hr, 0x40, 0x80, 0xC0);
    return TorreLiveFrame(
      weightKg: _u16(d, 4) / 100.0,
      unitCode: d[6],
      weightState: switch (w) {
        0x0C => TorreWeightState.leftScale,
        0x08 => TorreWeightState.overload,
        0x04 => TorreWeightState.locked,
        _ => TorreWeightState.measuring,
      },
      impedanceState: sub(imp, 0x10, 0x20, 0x30),
      heartRateState: hrState,
      heartRateBpm: hrState == TorreSubState.ok && d[7] != 0 && d[7] != 0xFF
          ? d[7]
          : null,
      measurementComplete: (f2 & 0x80) != 0,
      poweringOff: (f2 & 0x40) != 0,
    );
  }

  static TorrePacket parse(List<int> data) {
    final d = Uint8List.fromList(data);
    if (d.isEmpty) return TorreUnknownPacket(d);
    switch (d[0]) {
      case 0x01:
      case 0x11:
        final live = parseLive(d);
        return live == null ? TorreUnknownPacket(d) : TorreLivePacket(live);
      case 0x03:
        if (d.length < 14) return TorreUnknownPacket(d);
        return TorreImpedancePacket(
          TorreSegmentImpedance(
            d[3],
            [for (var i = 0; i < 5; i++) _u16(d, 4 + i * 2) / 10.0],
          ),
        );
      case 0x02:
        return TorreEncryptedImpedancePacket(d);
      case 0x16:
        return TorreImpedanceErrorPacket(d.length > 4 ? d[4] : 0);
      default:
        return TorreUnknownPacket(d);
    }
  }
}

/// Collects FFF3 packets for one weigh-in and says when it is finished.
class TorreMeasurementAccumulator {
  TorreLiveFrame? last;
  final Map<int, TorreSegmentImpedance> segments = {};
  bool impedanceFailed = false;
  int? heartRateBpm;

  /// Returns true when this packet completes the measurement.
  bool add(TorrePacket p) {
    switch (p) {
      case TorreLivePacket(:final frame):
        last = frame;
        if (frame.heartRateBpm != null) heartRateBpm = frame.heartRateBpm;
        if (frame.impedanceState == TorreSubState.failed) {
          impedanceFailed = true;
        }
        return frame.measurementComplete && frame.weightKg > 0;
      case TorreImpedancePacket(:final segments):
        this.segments[segments.index] = segments;
      case TorreImpedanceErrorPacket():
        impedanceFailed = true;
      default:
        break;
    }
    return false;
  }

  /// Whole-body impedance estimate (average of the frequency slots seen).
  double? get wholeBodyImpedanceOhm {
    if (impedanceFailed || segments.isEmpty) return null;
    final values = segments.values.map((s) => s.wholeBody).toList();
    return values.reduce((a, b) => a + b) / values.length;
  }

  void reset() {
    last = null;
    segments.clear();
    impedanceFailed = false;
    heartRateBpm = null;
  }
}
