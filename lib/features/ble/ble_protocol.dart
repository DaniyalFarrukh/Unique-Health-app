import 'dart:typed_data';

import '../../core/models/scale_models.dart';

/// Bluetooth GATT UUIDs and packet codecs for compatible smart scales.
class ScaleBleUuids {
  ScaleBleUuids._();

  // Lefu / Unique Scales / Fitdays proprietary GATT profile (0xFFB0 family)
  static const String lefuService = '0000ffb0-0000-1000-8000-00805f9b34fb';
  static const String lefuWriteChar = '0000ffb1-0000-1000-8000-00805f9b34fb';
  static const String lefuNotifyChar = '0000ffb2-0000-1000-8000-00805f9b34fb';
  static const String lefuIndicateChar = '0000ffb3-0000-1000-8000-00805f9b34fb';

  // Standard Bluetooth SIG Weight Scale & Body Composition Services
  static const String weightScaleService =
      '0000181d-0000-1000-8000-00805f9b34fb';
  static const String weightMeasurementChar =
      '00002a9d-0000-1000-8000-00805f9b34fb';
  static const String bodyCompositionService =
      '0000181b-0000-1000-8000-00805f9b34fb';
  static const String bodyCompositionChar =
      '00002a9c-0000-1000-8000-00805f9b34fb';
}

class ParsedFfb0Frame {
  const ParsedFfb0Frame({
    required this.seq,
    required this.part,
    required this.type,
    required this.payload,
  });

  final int seq;
  final int part;
  final int type;
  final Uint8List payload;
}

class SigBodyCompositionSample {
  const SigBodyCompositionSample({
    required this.bodyFatPercent,
    this.weightKg,
  });

  final double bodyFatPercent;
  final double? weightKg;
}

/// Binary packet codec for 0xFFB0, Bluetooth SIG 0x181D/0x181B, and passive ads.
class Ffb0FrameCodec {
  const Ffb0FrameCodec._();

  static Uint8List buildFrame({
    required int seq,
    required int part,
    required int type,
    required List<int> payload,
  }) {
    final len = payload.length + 1;
    final bytes = <int>[
      seq & 0xFF,
      (len >> 8) & 0xFF,
      len & 0xFF,
      part & 0xFF,
      type & 0xFF,
      ...payload.map((b) => b & 0xFF),
    ];
    bytes.add(_xorChecksum(bytes));
    return Uint8List.fromList(bytes);
  }

  static ParsedFfb0Frame? tryParseFrame(Uint8List data) {
    if (data.length < 6) return null;
    if (data.last != _xorChecksum(data.sublist(0, data.length - 1))) {
      return null;
    }
    return ParsedFfb0Frame(
      seq: data[0],
      part: data[3],
      type: data[4],
      payload: Uint8List.fromList(data.sublist(5, data.length - 1)),
    );
  }

  static Uint8List buildUserProfilePayload(
    UserProfile profile,
    WeightUnit unit,
  ) {
    final sexByte = profile.sex == BiologicalSex.male ? 0x01 : 0x00;
    final ageByte = profile.age.clamp(5, 99);
    final heightByte = profile.heightCm.round().clamp(80, 220);
    final unitByte = switch (unit) {
      WeightUnit.kg => 0x00,
      WeightUnit.lb => 0x01,
      WeightUnit.st => 0x02,
    };
    return Uint8List.fromList([sexByte, ageByte, heightByte, unitByte]);
  }

  /// Parses Bluetooth SIG Weight Measurement (0x2A9D) characteristic bytes.
  static double? tryParseSigWeightKg(Uint8List bytes) {
    if (bytes.length < 3) return null;
    final isImperial = (bytes[0] & 0x01) != 0;
    final raw = bytes[1] | (bytes[2] << 8);
    return isImperial ? (raw * 0.01) * 0.45359237 : raw * 0.005;
  }

  /// Parses Bluetooth SIG Body Composition Measurement (0x2A9C) mandatory fields
  /// and optional trailing Weight when flag bit 0x0100 is set.
  static SigBodyCompositionSample? tryParseSigBodyComposition(Uint8List bytes) {
    if (bytes.length < 4) return null;
    final flags = bytes[0] | (bytes[1] << 8);
    final isImperial = (flags & 0x0001) != 0;
    final bodyFat = (bytes[2] | (bytes[3] << 8)) * 0.1;

    var offset = 4;
    if ((flags & 0x0002) != 0) offset += 7; // Time Stamp
    if ((flags & 0x0004) != 0) offset += 1; // User ID
    if ((flags & 0x0008) != 0) offset += 2; // Basal Metabolism
    if ((flags & 0x0010) != 0) offset += 2; // Muscle Percentage
    if ((flags & 0x0020) != 0) offset += 2; // Muscle Mass
    if ((flags & 0x0040) != 0) offset += 2; // Fat Free Mass
    if ((flags & 0x0080) != 0) offset += 2; // Soft Lean Mass
    if ((flags & 0x0100) != 0) offset += 2; // Body Water Mass
    if ((flags & 0x0200) != 0) offset += 2; // Impedance

    double? weightKg;
    if ((flags & 0x0400) != 0 && bytes.length >= offset + 2) {
      final rawW = bytes[offset] | (bytes[offset + 1] << 8);
      weightKg = isImperial ? (rawW * 0.01) * 0.45359237 : rawW * 0.005;
    }
    return SigBodyCompositionSample(
      bodyFatPercent: bodyFat,
      weightKg: weightKg,
    );
  }

  /// Parses passive big-endian weight (0.01 kg units) from scale ads.
  static double? tryParsePassiveAdWeightKg(Uint8List manufacturerData) {
    if (manufacturerData.length < 2) return null;
    final raw = (manufacturerData[0] << 8) | manufacturerData[1];
    final kg = raw / 100.0;
    return (kg >= 5.0 && kg <= 250.0) ? kg : null;
  }

  static int _xorChecksum(List<int> bytes) {
    var acc = 0;
    for (final b in bytes) {
      acc ^= b & 0xFF;
    }
    return acc & 0xFF;
  }
}
