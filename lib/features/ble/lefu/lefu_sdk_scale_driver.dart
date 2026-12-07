import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pp_bluetooth_kit_flutter/ble/pp_bluetooth_kit_manager.dart';
import 'package:pp_bluetooth_kit_flutter/ble/pp_peripheral_borre.dart';
import 'package:pp_bluetooth_kit_flutter/ble/pp_peripheral_torre.dart';
import 'package:pp_bluetooth_kit_flutter/enums/pp_scale_enums.dart';
import 'package:pp_bluetooth_kit_flutter/model/pp_body_base_model.dart';
import 'package:pp_bluetooth_kit_flutter/model/pp_device_model.dart';

import '../../../core/models/scale_models.dart';
import '../../../core/services/bia_calculator.dart';
import '../scale_driver.dart';
import 'lefu_cloud_calculator.dart';

/// Scale driver built on Lefu's official Flutter SDK (`pp_bluetooth_kit_flutter`).
///
/// The SDK scans, connects and decodes the scale (CF2005_G is a Borre/Torre
/// device). When a measurement completes, the encrypted 8-electrode
/// impedances go to Lefu's cloud library for the official body composition.
/// If that call fails (library not approved yet, offline...), the app's own
/// [BiaCalculator] estimate is saved instead.
class LefuSdkScaleDriver implements ScaleDriver {
  LefuSdkScaleDriver({LefuCloudCalculator? cloud})
      : _cloud = cloud ?? LefuCloudCalculator();

  final LefuCloudCalculator _cloud;
  final _controller = StreamController<ScaleSessionSnapshot>.broadcast();
  final Map<String, PPDeviceModel> _found = {};
  final Map<String, DiscoveredScale> _discovered = {};

  ScaleDevice? _device;
  UserProfile? _profile;
  bool _completed = false;
  bool _listenersAdded = false;

  @override
  Stream<ScaleSessionSnapshot> get sessionStream => _controller.stream;

  void _emit(ScaleSessionSnapshot s) {
    if (!_controller.isClosed) _controller.add(s);
  }

  void _ensureListeners() {
    if (_listenersAdded) return;
    _listenersAdded = true;
    PPBluetoothKitManager.addBlePermissionListener(callBack: (state) {
      if (state == PPBlePermissionState.off) {
        _emit(const ScaleSessionSnapshot(
          phase: ScaleSessionPhase.error,
          statusMessage: 'Bluetooth is turned off',
          errorMessage: 'Please enable Bluetooth to use your scale.',
        ));
      } else if (state == PPBlePermissionState.unauthorized) {
        _emit(const ScaleSessionSnapshot(
          phase: ScaleSessionPhase.error,
          statusMessage: 'Bluetooth permission required',
          errorMessage:
              'Grant Nearby Devices / Bluetooth permission to use your scale.',
        ));
      }
    });
    PPBluetoothKitManager.addMeasurementListener(callBack: _onMeasurement);
  }

  static DiscoveredScale _toDiscovered(PPDeviceModel d) {
    final calc = d.deviceCalculateType?.value ?? 0;
    final eight = const {4, 7, 8, 11, 12, 13, 14}.contains(calc);
    return DiscoveredScale(
      id: d.deviceMac ?? '',
      name: (d.customDeviceName?.isNotEmpty ?? false)
          ? d.customDeviceName!
          : (d.deviceName ?? 'Lefu scale'),
      rssi: d.rssi ?? -70,
      protocolType: ScaleProtocolType.lefuSdk,
      electrodeType: eight
          ? ScaleElectrodeType.eightElectrode
          : ScaleElectrodeType.fourElectrode,
    );
  }

  @override
  Future<void> scanForScales() async {
    _ensureListeners();
    _found.clear();
    _discovered.clear();
    _emit(const ScaleSessionSnapshot(
      phase: ScaleSessionPhase.scanning,
      statusMessage: 'Scanning for Unique Health scales...',
    ));
    try {
      await PPBluetoothKitManager.startScan((device) {
        final mac = device.deviceMac;
        if (mac == null || mac.isEmpty) return;
        _found[mac] = device;
        _discovered[mac] = _toDiscovered(device);
        _emit(ScaleSessionSnapshot(
          phase: ScaleSessionPhase.scanning,
          statusMessage: 'Scanning (${_discovered.length} found)...',
          discoveredDevices: _discovered.values.toList(),
        ));
      });
    } catch (e) {
      _emit(ScaleSessionSnapshot(
        phase: ScaleSessionPhase.error,
        statusMessage: 'Bluetooth scan failed',
        errorMessage: e.toString(),
      ));
    }
  }

  @override
  Future<void> stopScan() async {
    try {
      await PPBluetoothKitManager.stopScan();
    } catch (_) {}
  }

  /// Scans until the saved scale (by MAC) shows up, so the SDK has its model.
  Future<PPDeviceModel?> _findDevice(String mac, Duration timeout) async {
    final cached = _found[mac];
    if (cached != null) return cached;
    final completer = Completer<PPDeviceModel?>();
    await PPBluetoothKitManager.startScan((device) {
      if (device.deviceMac == null) return;
      _found[device.deviceMac!] = device;
      if (device.deviceMac!.toUpperCase() == mac.toUpperCase() &&
          !completer.isCompleted) {
        completer.complete(device);
      }
    });
    final result = await completer.future
        .timeout(timeout, onTimeout: () => null);
    await stopScan();
    return result;
  }

  @override
  Future<void> startWeighIn({
    required ScaleDevice device,
    required UserProfile profile,
    required WeightUnit unit,
  }) async {
    _ensureListeners();
    _device = device;
    _profile = profile;
    _completed = false;

    _emit(ScaleSessionSnapshot(
      phase: ScaleSessionPhase.connecting,
      progress: 0.1,
      statusMessage: 'Looking for ${device.name}... step on the scale to wake it',
    ));

    final model = await _findDevice(device.macAddress.isNotEmpty
        ? device.macAddress
        : device.id, const Duration(seconds: 30));
    if (model == null) {
      _emit(ScaleSessionSnapshot(
        phase: ScaleSessionPhase.error,
        statusMessage: 'Scale not found',
        errorMessage:
            'Could not find ${device.name}. Step on the scale so its display turns on, keep your phone nearby, and try again.',
      ));
      return;
    }

    _emit(ScaleSessionSnapshot(
      phase: ScaleSessionPhase.connecting,
      progress: 0.2,
      statusMessage: 'Connecting to ${device.name}...',
    ));

    PPBluetoothKitManager.connectDevice(model, callBack: (state) async {
      switch (state) {
        case PPDeviceConnectionState.connected:
          await _afterConnect(model, unit);
          _emit(const ScaleSessionSnapshot(
            phase: ScaleSessionPhase.measuringWeight,
            progress: 0.3,
            statusMessage: 'Step on the scale barefoot and hold the handles...',
          ));
        case PPDeviceConnectionState.error:
          _emit(ScaleSessionSnapshot(
            phase: ScaleSessionPhase.error,
            statusMessage: 'Scale connection error',
            errorMessage: 'Could not connect to ${device.name}. Try again.',
          ));
        case PPDeviceConnectionState.disconnected:
          if (!_completed) {
            _emit(const ScaleSessionSnapshot(
              phase: ScaleSessionPhase.idle,
              statusMessage: 'Scale disconnected',
            ));
          }
        default:
          break;
      }
    });
  }

  Future<void> _afterConnect(PPDeviceModel model, WeightUnit unit) async {
    final ppUnit = switch (unit) {
      WeightUnit.kg => PPUnitType.Unit_KG,
      WeightUnit.lb => PPUnitType.Unit_LB,
      WeightUnit.st => PPUnitType.UnitST_LB,
    };
    try {
      switch (model.getDevicePeripheralType()) {
        case PPDevicePeripheralType.borre:
          await PPPeripheralBorre.syncTime();
          await PPPeripheralBorre.syncUnit(ppUnit);
        case PPDevicePeripheralType.torre:
          await PPPeripheralTorre.syncTime();
          await PPPeripheralTorre.syncUnit(ppUnit);
        default:
          break;
      }
    } catch (e) {
      debugPrint('Lefu: post-connect sync failed: $e');
    }
  }

  void _onMeasurement(
    PPMeasurementDataState state,
    PPBodyBaseModel data,
    PPDeviceModel device,
  ) {
    if (_completed) return;
    final kg = data.weight / 100.0;
    switch (state) {
      case PPMeasurementDataState.processData:
        _emit(ScaleSessionSnapshot(
          phase: ScaleSessionPhase.measuringWeight,
          liveWeightKg: kg,
          progress: 0.5,
          statusMessage: data.isOverload ? 'Overload' : 'Measuring weight...',
        ));
      case PPMeasurementDataState.measuringBodyFat:
      case PPMeasurementDataState.measuringHeartRate:
        _emit(ScaleSessionSnapshot(
          phase: ScaleSessionPhase.measuringImpedance,
          liveWeightKg: kg,
          progress: 0.75,
          statusMessage:
              'Hold the handles steady, analysing body composition...',
        ));
      case PPMeasurementDataState.completed:
        _completed = true;
        _finish(data, device);
    }
  }

  Future<void> _finish(PPBodyBaseModel data, PPDeviceModel device) async {
    final profile = _profile;
    if (profile == null) return;
    final kg = data.weight / 100.0;
    final hr = data.heartRate > 0 ? data.heartRate : null;

    _emit(ScaleSessionSnapshot(
      phase: ScaleSessionPhase.measuringImpedance,
      liveWeightKg: kg,
      progress: 0.9,
      statusMessage: 'Calculating body composition...',
    ));

    final imp = Lefu8ElectrodeImpedance(
      z20LeftArm: data.z20KhzLeftArmEnCode,
      z20LeftLeg: data.z20KhzLeftLegEnCode,
      z20RightArm: data.z20KhzRightArmEnCode,
      z20RightLeg: data.z20KhzRightLegEnCode,
      z20Trunk: data.z20KhzTrunkEnCode,
      z100LeftArm: data.z100KhzLeftArmEnCode,
      z100LeftLeg: data.z100KhzLeftLegEnCode,
      z100RightArm: data.z100KhzRightArmEnCode,
      z100RightLeg: data.z100KhzRightLegEnCode,
      z100Trunk: data.z100KhzTrunkEnCode,
    );

    var measurement = BiaCalculator.compute(
      id: 'm_${DateTime.now().millisecondsSinceEpoch}',
      profile: profile,
      weightKg: kg,
      timestamp: DateTime.now(),
      heartRateBpm: hr,
      deviceName: _device?.name ?? device.deviceName,
      includeSegmental: imp.isValid,
    );
    var status = 'Measurement complete';

    if (!imp.isValid) {
      status =
          'Weight recorded. Body composition failed: stand barefoot and hold both handles.';
    } else if (profile.mode != ProfileMode.pregnancy) {
      try {
        final values = await _cloud.calculate8Electrode(
          profile: profile,
          weightKg: kg,
          heartRate: hr ?? 0,
          impedance: imp,
          product: LefuCloudCalculator.productForCalculateType(
            device.deviceCalculateType?.value ?? 12,
          ),
        );
        measurement = LefuCloudCalculator.applyToMeasurement(measurement, values);
      } catch (e) {
        debugPrint('Lefu cloud calculation failed: $e');
        status = 'Measurement complete (estimated body composition)';
      }
    }

    _emit(ScaleSessionSnapshot(
      phase: ScaleSessionPhase.completed,
      liveWeightKg: measurement.weightKg,
      progress: 1.0,
      statusMessage: status,
      completedMeasurement: measurement,
    ));
  }

  @override
  Future<void> cancelWeighIn() async {
    _completed = true;
    await stopScan();
    try {
      PPBluetoothKitManager.disconnect();
    } catch (_) {}
    _emit(const ScaleSessionSnapshot(phase: ScaleSessionPhase.idle));
  }

  @override
  void dispose() {
    try {
      PPBluetoothKitManager.disconnect();
    } catch (_) {}
    _controller.close();
  }
}
