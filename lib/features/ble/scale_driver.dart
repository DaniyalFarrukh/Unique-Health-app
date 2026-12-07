import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:universal_ble/universal_ble.dart';

import '../../core/models/scale_models.dart';
import '../../core/services/bia_calculator.dart';
import 'ble_protocol.dart';
import 'torre_protocol.dart';

enum ScaleSessionPhase {
  idle,
  scanning,
  connecting,
  measuringWeight,
  measuringImpedance,
  completed,
  error,
}

class DiscoveredScale {
  const DiscoveredScale({
    required this.id,
    required this.name,
    required this.rssi,
    required this.protocolType,
    required this.electrodeType,
  });

  final String id;
  final String name;
  final int rssi;
  final ScaleProtocolType protocolType;
  final ScaleElectrodeType electrodeType;
}

class ScaleSessionSnapshot {
  const ScaleSessionSnapshot({
    this.phase = ScaleSessionPhase.idle,
    this.liveWeightKg = 0.0,
    this.progress = 0.0,
    this.statusMessage = 'Ready to weigh in',
    this.discoveredDevices = const [],
    this.completedMeasurement,
    this.errorMessage,
  });

  final ScaleSessionPhase phase;
  final double liveWeightKg;
  final double progress;
  final String statusMessage;
  final List<DiscoveredScale> discoveredDevices;
  final BodyMeasurement? completedMeasurement;
  final String? errorMessage;

  bool get isActive =>
      phase == ScaleSessionPhase.scanning ||
      phase == ScaleSessionPhase.connecting ||
      phase == ScaleSessionPhase.measuringWeight ||
      phase == ScaleSessionPhase.measuringImpedance;

  ScaleSessionSnapshot copyWith({
    ScaleSessionPhase? phase,
    double? liveWeightKg,
    double? progress,
    String? statusMessage,
    List<DiscoveredScale>? discoveredDevices,
    BodyMeasurement? completedMeasurement,
    String? errorMessage,
  }) {
    return ScaleSessionSnapshot(
      phase: phase ?? this.phase,
      liveWeightKg: liveWeightKg ?? this.liveWeightKg,
      progress: progress ?? this.progress,
      statusMessage: statusMessage ?? this.statusMessage,
      discoveredDevices: discoveredDevices ?? this.discoveredDevices,
      completedMeasurement: completedMeasurement ?? this.completedMeasurement,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

abstract class ScaleDriver {
  Stream<ScaleSessionSnapshot> get sessionStream;
  Future<void> scanForScales();
  Future<void> stopScan();
  Future<void> startWeighIn({
    required ScaleDevice device,
    required UserProfile profile,
    required WeightUnit unit,
  });
  Future<void> cancelWeighIn();
  void dispose();
}

/// Offline BLE scale simulator for development, UI verification, and tests.
class MockScaleDriver implements ScaleDriver {
  MockScaleDriver({this.stepDuration = const Duration(milliseconds: 220)});

  final Duration stepDuration;
  final _controller = StreamController<ScaleSessionSnapshot>.broadcast();
  Timer? _timer;
  bool _cancelled = false;

  @override
  Stream<ScaleSessionSnapshot> get sessionStream => _controller.stream;

  @override
  Future<void> scanForScales() async {
    _controller.add(
      const ScaleSessionSnapshot(
        phase: ScaleSessionPhase.scanning,
        statusMessage: 'Scanning for nearby smart scales...',
      ),
    );
    await Future<void>.delayed(stepDuration);
    if (_cancelled) return;
    _controller.add(
      const ScaleSessionSnapshot(
        phase: ScaleSessionPhase.idle,
        statusMessage: 'Found 2 compatible scales',
        discoveredDevices: [
          DiscoveredScale(
            id: 'CF625_PRO_G',
            name: 'Scale Pro 8-Electrode',
            rssi: -52,
            protocolType: ScaleProtocolType.lefuFfb0,
            electrodeType: ScaleElectrodeType.eightElectrode,
          ),
          DiscoveredScale(
            id: 'LEFU_CF587',
            name: 'Scale Lite 4-Electrode',
            rssi: -64,
            protocolType: ScaleProtocolType.standardSig,
            electrodeType: ScaleElectrodeType.fourElectrode,
          ),
        ],
      ),
    );
  }

  @override
  Future<void> stopScan() async {
    _timer?.cancel();
  }

  @override
  Future<void> startWeighIn({
    required ScaleDevice device,
    required UserProfile profile,
    required WeightUnit unit,
  }) async {
    _timer?.cancel();
    _cancelled = false;

    _controller.add(
      ScaleSessionSnapshot(
        phase: ScaleSessionPhase.connecting,
        progress: 0.1,
        statusMessage: 'Connecting to ${device.name}...',
      ),
    );

    await Future<void>.delayed(stepDuration);
    if (_cancelled) return;

    final random = math.Random();
    final targetWeight =
        (profile.targetWeightKg + (random.nextDouble() * 3.0 - 1.2))
            .clamp(38.0, 145.0);

    // Phase 1: Live weight stabilization
    final weightTicks = [0.68, 0.91, 1.03, 0.99, 1.0];
    for (var i = 0; i < weightTicks.length; i++) {
      if (_cancelled) return;
      final w = ((targetWeight * weightTicks[i]) * 10).roundToDouble() / 10.0;
      _controller.add(
        ScaleSessionSnapshot(
          phase: ScaleSessionPhase.measuringWeight,
          liveWeightKg: w,
          progress: 0.2 + (i + 1) * 0.08,
          statusMessage: 'Stabilizing weight...',
        ),
      );
      await Future<void>.delayed(stepDuration);
    }

    if (_cancelled) return;

    // Phase 2: BIA impedance capture (skipped in Pregnancy Mode)
    if (profile.mode != ProfileMode.pregnancy) {
      final isEight = device.electrodeType == ScaleElectrodeType.eightElectrode;
      final steps = isEight ? 4 : 2;
      for (var s = 1; s <= steps; s++) {
        if (_cancelled) return;
        _controller.add(
          ScaleSessionSnapshot(
            phase: ScaleSessionPhase.measuringImpedance,
            liveWeightKg: (targetWeight * 10).roundToDouble() / 10.0,
            progress: 0.6 + (s / steps) * 0.35,
            statusMessage: isEight
                ? 'Hold handles steady — analyzing 8-electrode segments...'
                : 'Stand barefoot — measuring body composition...',
          ),
        );
        await Future<void>.delayed(stepDuration);
      }
    }

    if (_cancelled) return;

    final impedance = 485.0 + random.nextDouble() * 60.0;
    final heartRate =
        device.electrodeType == ScaleElectrodeType.eightElectrode
            ? 66 + random.nextInt(14)
            : null;

    final measurement = BiaCalculator.compute(
      id: 'm_${DateTime.now().millisecondsSinceEpoch}',
      profile: profile,
      weightKg: targetWeight,
      timestamp: DateTime.now(),
      impedanceOhm: impedance,
      heartRateBpm: heartRate,
      deviceName: device.name,
      includeSegmental:
          device.electrodeType == ScaleElectrodeType.eightElectrode,
    );

    _controller.add(
      ScaleSessionSnapshot(
        phase: ScaleSessionPhase.completed,
        liveWeightKg: measurement.weightKg,
        progress: 1.0,
        statusMessage: 'Measurement complete',
        completedMeasurement: measurement,
      ),
    );
  }

  @override
  Future<void> cancelWeighIn() async {
    _cancelled = true;
    _timer?.cancel();
    _controller.add(const ScaleSessionSnapshot(phase: ScaleSessionPhase.idle));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.close();
  }
}

/// Real hardware BLE driver powered by `universal_ble`.
///
/// Supports `0xFFB0` (Lefu / Unique Scales style) and standard Bluetooth SIG
/// Weight Scale (`0x181D`) peripherals.
class UniversalBleScaleDriver implements ScaleDriver {
  final _controller = StreamController<ScaleSessionSnapshot>.broadcast();
  StreamSubscription<BleDevice>? _scanSub;
  StreamSubscription<Uint8List>? _notifySub;
  StreamSubscription<Uint8List>? _indicateSub;
  StreamSubscription<Uint8List>? _torreLiveSub;
  final _torre = TorreMeasurementAccumulator();
  bool _torreDone = false;
  final Map<String, DiscoveredScale> _found = {};
  String? _activeDeviceId;

  @override
  Stream<ScaleSessionSnapshot> get sessionStream => _controller.stream;

  @override
  Future<void> scanForScales() async {
    _found.clear();
    try {
      var hasPerm = await UniversalBle.hasPermissions();
      if (!hasPerm) {
        await UniversalBle.requestPermissions();
        hasPerm = await UniversalBle.hasPermissions();
      }
      if (!hasPerm) {
        _controller.add(
          const ScaleSessionSnapshot(
            phase: ScaleSessionPhase.error,
            statusMessage: 'Bluetooth permission required',
            errorMessage:
                'Grant Nearby Devices / Bluetooth permission to scan for your scale.',
          ),
        );
        return;
      }
      final availability = await UniversalBle.getBluetoothAvailabilityState();
      if (availability != AvailabilityState.poweredOn) {
        _controller.add(
          const ScaleSessionSnapshot(
            phase: ScaleSessionPhase.error,
            statusMessage: 'Bluetooth is turned off',
            errorMessage: 'Please enable Bluetooth to scan for your scale.',
          ),
        );
        return;
      }

      _controller.add(
        const ScaleSessionSnapshot(
          phase: ScaleSessionPhase.scanning,
          statusMessage: 'Scanning for Bluetooth scales...',
        ),
      );

      await _scanSub?.cancel();
      _scanSub = UniversalBle.scanStream.listen((bleDevice) {
        final name = bleDevice.name ?? 'Unknown BLE Device';
        final lower = name.toLowerCase();
        final services = bleDevice.services.map((s) => s.toLowerCase()).toList();
        final isLefu =
            services.any((s) => s.contains('ffb0') || s.contains('fff0')) ||
                lower.contains('lefu') ||
            lower.contains('cf') ||
            lower.contains('scale') ||
            lower.contains('unique');
        final isSig = services.any(
          (s) => s.contains('181d') || s.contains('181b'),
        );
        final isTorre = lower.startsWith('cf2005') ||
            services.any((s) => s.contains('fff0')) ||
            bleDevice.manufacturerDataList.any(
              (m) => m.companyId == TorreUuids.manufacturerId,
            );
        if (!kIsWeb && !isLefu && !isSig && bleDevice.name == null) return;

        // Capture passive advertisement weight if broadcasted while scanning.
        if (!isTorre && bleDevice.manufacturerDataList.isNotEmpty) {
          final mData = bleDevice.manufacturerDataList.first.payload;
          final adKg = Ffb0FrameCodec.tryParsePassiveAdWeightKg(mData);
          if (adKg != null) {
            _controller.add(
              ScaleSessionSnapshot(
                phase: ScaleSessionPhase.scanning,
                liveWeightKg: adKg,
                statusMessage: 'Detected $name (${adKg.toStringAsFixed(1)} kg)',
                discoveredDevices: _found.values.toList(),
              ),
            );
          }
        }

        _found[bleDevice.deviceId] = DiscoveredScale(
          id: bleDevice.deviceId,
          name: name,
          rssi: bleDevice.rssi ?? -70,
          protocolType: isTorre
              ? ScaleProtocolType.lefuTorreFff0
              : isSig
                  ? ScaleProtocolType.standardSig
                  : ScaleProtocolType.lefuFfb0,
          electrodeType:
              isTorre || lower.contains('625') || lower.contains('8')
                  ? ScaleElectrodeType.eightElectrode
                  : ScaleElectrodeType.fourElectrode,
        );

        _controller.add(
          ScaleSessionSnapshot(
            phase: ScaleSessionPhase.scanning,
            statusMessage: 'Scanning (${_found.length} found)...',
            discoveredDevices: _found.values.toList(),
          ),
        );
      });

      await UniversalBle.startScan(
        skipDuplicates: true,
        platformConfig: PlatformConfig(
          web: WebOptions(
            optionalServices: const [
              ScaleBleUuids.lefuService,
              ScaleBleUuids.weightScaleService,
              ScaleBleUuids.bodyCompositionService,
              '0000fff0-0000-1000-8000-00805f9b34fb',
            ],
          ),
        ),
      );
    } catch (e) {
      debugPrint('BLE scan error: $e');
      _controller.add(
        ScaleSessionSnapshot(
          phase: ScaleSessionPhase.error,
          statusMessage: 'Bluetooth scan failed',
          errorMessage: e.toString(),
        ),
      );
    }
  }

  @override
  Future<void> stopScan() async {
    await _scanSub?.cancel();
    _scanSub = null;
    try {
      await UniversalBle.stopScan();
    } catch (_) {}
  }

  @override
  Future<void> startWeighIn({
    required ScaleDevice device,
    required UserProfile profile,
    required WeightUnit unit,
  }) async {
    _activeDeviceId = device.id;
    try {
      await stopScan();
      _controller.add(
        ScaleSessionSnapshot(
          phase: ScaleSessionPhase.connecting,
          progress: 0.15,
          statusMessage: 'Connecting to ${device.name}...',
        ),
      );

      try {
        await UniversalBle.disconnect(device.id);
      } catch (_) {}
      await UniversalBle.connect(device.id);
      final services = await UniversalBle.discoverServices(device.id);
      final serviceIds = services.map((s) => s.uuid.toLowerCase()).toSet();

      if (serviceIds.contains(TorreUuids.service)) {
        await _runTorreSession(device, profile);
      } else if (serviceIds.contains(ScaleBleUuids.lefuService)) {
        await _runLefuSession(device, profile, unit);
      } else if (serviceIds.contains(ScaleBleUuids.bodyCompositionService)) {
        await _runSigBodyCompositionSession(device, profile);
      } else if (serviceIds.contains(ScaleBleUuids.weightScaleService)) {
        await _runSigSession(device, profile);
      } else {
        throw StateError(
          'Scale does not expose 0xFFF0, 0xFFB0, 0x181B, or 0x181D weight services.',
        );
      }
    } catch (e) {
      try {
        await UniversalBle.disconnect(device.id);
      } catch (_) {}
      final raw = e.toString();
      final isTimeout = raw.contains('Timeout') ||
          raw.contains('Connection Failed') ||
          raw.contains('Synchronization');
      _controller.add(
        ScaleSessionSnapshot(
          phase: ScaleSessionPhase.error,
          statusMessage: 'Scale connection error',
          errorMessage: isTimeout
              ? 'Could not reach ${device.name}. Step on the scale so its display turns on, keep your phone nearby, and try Connect & Weigh again.'
              : raw,
        ),
      );
    }
  }

  Future<void> _runLefuSession(
    ScaleDevice device,
    UserProfile profile,
    WeightUnit unit,
  ) async {
    // 0xFFB0 requires subscribing to Indications (0xFFB3) first, then Notify (0xFFB2).
    await UniversalBle.subscribeIndications(
      device.id,
      ScaleBleUuids.lefuService,
      ScaleBleUuids.lefuIndicateChar,
    );
    await UniversalBle.subscribeNotifications(
      device.id,
      ScaleBleUuids.lefuService,
      ScaleBleUuids.lefuNotifyChar,
    );

    await _notifySub?.cancel();
    _notifySub = UniversalBle.characteristicValueStream(
      device.id,
      ScaleBleUuids.lefuNotifyChar,
      serviceId: ScaleBleUuids.lefuService,
    ).listen((bytes) {
      final frame = Ffb0FrameCodec.tryParseFrame(bytes);
      if (frame != null && frame.payload.length >= 2) {
        final rawWeight = (frame.payload[0] << 8) | frame.payload[1];
        final kg = rawWeight / 100.0;
        _controller.add(
          ScaleSessionSnapshot(
            phase: ScaleSessionPhase.measuringWeight,
            liveWeightKg: kg,
            progress: 0.55,
            statusMessage: 'Measuring weight...',
          ),
        );
      }
    });

    await _indicateSub?.cancel();
    _indicateSub = UniversalBle.characteristicValueStream(
      device.id,
      ScaleBleUuids.lefuIndicateChar,
      serviceId: ScaleBleUuids.lefuService,
    ).listen((bytes) {
      final frame = Ffb0FrameCodec.tryParseFrame(bytes);
      if (frame == null || frame.payload.length < 4) return;
      final kg = ((frame.payload[0] << 8) | frame.payload[1]) / 100.0;
      final impedance = ((frame.payload[2] << 8) | frame.payload[3]).toDouble();
      final measurement = BiaCalculator.compute(
        id: 'm_${DateTime.now().millisecondsSinceEpoch}',
        profile: profile,
        weightKg: kg,
        timestamp: DateTime.now(),
        impedanceOhm: impedance > 0 ? impedance : null,
        deviceName: device.name,
        includeSegmental:
            device.electrodeType == ScaleElectrodeType.eightElectrode,
      );
      _controller.add(
        ScaleSessionSnapshot(
          phase: ScaleSessionPhase.completed,
          liveWeightKg: measurement.weightKg,
          progress: 1.0,
          statusMessage: 'Measurement complete',
          completedMeasurement: measurement,
        ),
      );
    });

    final handshake = Ffb0FrameCodec.buildFrame(
      seq: 1,
      part: 1,
      type: 0x01,
      payload: Ffb0FrameCodec.buildUserProfilePayload(profile, unit),
    );
    await UniversalBle.write(
      device.id,
      ScaleBleUuids.lefuService,
      ScaleBleUuids.lefuWriteChar,
      handshake,
    );

    _controller.add(
      const ScaleSessionSnapshot(
        phase: ScaleSessionPhase.measuringWeight,
        progress: 0.35,
        statusMessage: 'Step on the scale barefoot...',
      ),
    );
  }

  /// Unique Health CF2005_G (Lefu Torre/Borre, service 0xFFF0).
  ///
  /// The scale streams on FFF3 without any handshake: live weight frames,
  /// then impedance packets (0x02 encrypted, 0x03 plain segments) and the
  /// heart rate, then a frame with the "measurement complete" flag.
  Future<void> _runTorreSession(ScaleDevice device, UserProfile profile) async {
    _torre.reset();
    _torreDone = false;
    for (final c in [TorreUuids.cmdChar, TorreUuids.dataChar]) {
      try {
        await UniversalBle.subscribeNotifications(
            device.id, TorreUuids.service, c);
      } catch (e) {
        debugPrint('Torre: subscribe $c failed: $e');
      }
    }
    await UniversalBle.subscribeNotifications(
      device.id,
      TorreUuids.service,
      TorreUuids.liveChar,
    );

    await _torreLiveSub?.cancel();
    _torreLiveSub = UniversalBle.characteristicValueStream(
      device.id,
      TorreUuids.liveChar,
      serviceId: TorreUuids.service,
    ).listen((bytes) => _onTorrePacket(bytes, device, profile));

    _controller.add(
      const ScaleSessionSnapshot(
        phase: ScaleSessionPhase.measuringWeight,
        progress: 0.3,
        statusMessage: 'Step on the scale barefoot and hold the handles...',
      ),
    );
  }

  void _onTorrePacket(Uint8List bytes, ScaleDevice device, UserProfile profile) {
    if (_torreDone) return;
    final packet = TorreCodec.parse(bytes);
    final complete = _torre.add(packet);
    final frame = _torre.last;
    if (frame == null) return;

    if (complete) {
      _torreDone = true;
      final measurement = BiaCalculator.compute(
        id: 'm_${DateTime.now().millisecondsSinceEpoch}',
        profile: profile,
        weightKg: frame.weightKg,
        timestamp: DateTime.now(),
        impedanceOhm: _torre.wholeBodyImpedanceOhm,
        heartRateBpm: _torre.heartRateBpm,
        deviceName: device.name,
        includeSegmental: _torre.wholeBodyImpedanceOhm != null,
      );
      _controller.add(
        ScaleSessionSnapshot(
          phase: ScaleSessionPhase.completed,
          liveWeightKg: measurement.weightKg,
          progress: 1.0,
          statusMessage: _torre.impedanceFailed
              ? 'Weight recorded. Body composition failed: stand barefoot and hold both handles.'
              : 'Measurement complete',
          completedMeasurement: measurement,
        ),
      );
      return;
    }

    if (packet is! TorreLivePacket) return;
    if (frame.weightState == TorreWeightState.overload) {
      _controller.add(
        const ScaleSessionSnapshot(
          phase: ScaleSessionPhase.error,
          statusMessage: 'Overload',
          errorMessage: 'The weight is above the scale\'s limit.',
        ),
      );
      return;
    }
    final locked = frame.weightState == TorreWeightState.locked;
    final analysing = locked &&
        (frame.impedanceState == TorreSubState.measuring ||
            frame.heartRateState == TorreSubState.measuring);
    _controller.add(
      ScaleSessionSnapshot(
        phase: analysing
            ? ScaleSessionPhase.measuringImpedance
            : ScaleSessionPhase.measuringWeight,
        liveWeightKg: frame.weightKg,
        progress: analysing ? 0.75 : (locked ? 0.6 : 0.45),
        statusMessage: analysing
            ? 'Hold the handles steady, analysing body composition...'
            : locked
                ? 'Weight locked'
                : 'Measuring weight...',
      ),
    );
  }

  Future<void> _runSigSession(ScaleDevice device, UserProfile profile) async {
    await UniversalBle.subscribeIndications(
      device.id,
      ScaleBleUuids.weightScaleService,
      ScaleBleUuids.weightMeasurementChar,
    );

    await _indicateSub?.cancel();
    _indicateSub = UniversalBle.characteristicValueStream(
      device.id,
      ScaleBleUuids.weightMeasurementChar,
      serviceId: ScaleBleUuids.weightScaleService,
    ).listen((bytes) {
      final kg = Ffb0FrameCodec.tryParseSigWeightKg(bytes);
      if (kg == null) return;
      final measurement = BiaCalculator.compute(
        id: 'm_${DateTime.now().millisecondsSinceEpoch}',
        profile: profile,
        weightKg: kg,
        timestamp: DateTime.now(),
        deviceName: device.name,
        includeSegmental: false,
      );
      _controller.add(
        ScaleSessionSnapshot(
          phase: ScaleSessionPhase.completed,
          liveWeightKg: measurement.weightKg,
          progress: 1.0,
          statusMessage: 'Weight recorded',
          completedMeasurement: measurement,
        ),
      );
    });
  }

  Future<void> _runSigBodyCompositionSession(
    ScaleDevice device,
    UserProfile profile,
  ) async {
    await UniversalBle.subscribeIndications(
      device.id,
      ScaleBleUuids.bodyCompositionService,
      ScaleBleUuids.bodyCompositionChar,
    );

    await _indicateSub?.cancel();
    _indicateSub = UniversalBle.characteristicValueStream(
      device.id,
      ScaleBleUuids.bodyCompositionChar,
      serviceId: ScaleBleUuids.bodyCompositionService,
    ).listen((bytes) {
      final sample = Ffb0FrameCodec.tryParseSigBodyComposition(bytes);
      if (sample == null || sample.weightKg == null) return;
      final measurement = BiaCalculator.compute(
        id: 'm_${DateTime.now().millisecondsSinceEpoch}',
        profile: profile,
        weightKg: sample.weightKg!,
        timestamp: DateTime.now(),
        deviceName: device.name,
        includeSegmental: false,
      );
      _controller.add(
        ScaleSessionSnapshot(
          phase: ScaleSessionPhase.completed,
          liveWeightKg: measurement.weightKg,
          progress: 1.0,
          statusMessage: 'Body composition recorded',
          completedMeasurement: measurement,
        ),
      );
    });
  }

  @override
  Future<void> cancelWeighIn() async {
    await _torreLiveSub?.cancel();
    await _notifySub?.cancel();
    await _indicateSub?.cancel();
    if (_activeDeviceId != null) {
      try {
        await UniversalBle.disconnect(_activeDeviceId!);
      } catch (_) {}
      _activeDeviceId = null;
    }
    _controller.add(const ScaleSessionSnapshot(phase: ScaleSessionPhase.idle));
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    _torreLiveSub?.cancel();
    _notifySub?.cancel();
    _indicateSub?.cancel();
    _controller.close();
  }
}
