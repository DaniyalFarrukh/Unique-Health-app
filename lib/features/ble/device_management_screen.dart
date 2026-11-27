import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/scale_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import 'ble_protocol.dart';

class DeviceManagementScreen extends ConsumerStatefulWidget {
  const DeviceManagementScreen({super.key});

  @override
  ConsumerState<DeviceManagementScreen> createState() =>
      _DeviceManagementScreenState();
}

class _DeviceManagementScreenState
    extends ConsumerState<DeviceManagementScreen> {
  late PageController _pageController;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.82);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final devices = state.devices;
    if (devices.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Device management')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.monitor_weight_outlined,
                  size: 48,
                  color: ScaleColors.textMuted,
                ),
                const SizedBox(height: 12),
                const Text(
                  'No smart devices paired yet',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Pair a weighing scale to start recording body composition readings.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: ScaleColors.textMuted),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () => _openScannerSheet(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Device'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (_currentPage >= devices.length) {
      _currentPage = 0;
    }
    final activeDevice = devices[_currentPage];

    return Scaffold(
      appBar: AppBar(title: const Text('Device management')),
      body: Column(
        children: [
          const SizedBox(height: 8),
          SizedBox(
            height: 204,
            child: PageView.builder(
              controller: _pageController,
              itemCount: devices.length,
              onPageChanged: (index) {
                setState(() => _currentPage = index);
                ref
                    .read(appStateProvider.notifier)
                    .selectDevice(devices[index].id);
              },
              itemBuilder: (context, index) {
                return AnimatedScale(
                  scale: index == _currentPage ? 1.0 : 0.93,
                  duration: const Duration(milliseconds: 200),
                  child: _ScaleHardwareCard(device: devices[index]),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < devices.length; i++)
                Container(
                  width: i == _currentPage ? 16 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: i == _currentPage
                        ? ScaleColors.primary
                        : ScaleColors.primarySoft,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        title: Text(
                          activeDevice.modelName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(activeDevice.electrodeType.label),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showDeviceDetails(context, activeDevice),
                      ),
                      const Divider(),
                      ListTile(
                        title: Text(
                          activeDevice.name,
                          style: const TextStyle(
                            color: ScaleColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          'Protocol: ${activeDevice.protocolType.label}',
                        ),
                        trailing: Text(
                          activeDevice.macAddress,
                          style: kTabularStyle.copyWith(
                            fontSize: 12,
                            color: ScaleColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        secondary: const Icon(Icons.record_voice_over_outlined),
                        title: const Text('Voice broadcast'),
                        subtitle: const Text(
                          'Saves spoken-result preference per scale (audio output not active yet)',
                        ),
                        value: activeDevice.voiceBroadcastEnabled,
                        onChanged: (v) {
                          ref
                              .read(appStateProvider.notifier)
                              .toggleVoiceBroadcast(activeDevice.id, v);
                        },
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.star_outline),
                        title: const Text('Set as Primary Scale'),
                        trailing: state.activeDeviceId == activeDevice.id
                            ? const Icon(
                                Icons.check_circle,
                                color: ScaleColors.statusStandard,
                              )
                            : const Icon(Icons.chevron_right),
                        onTap: () {
                          ref
                              .read(appStateProvider.notifier)
                              .selectDevice(activeDevice.id);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${activeDevice.name} set as primary scale',
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.memory_outlined),
                        title: const Text('Device Details'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showDeviceDetails(context, activeDevice),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: FilledButton.icon(
              onPressed: () => _openScannerSheet(context),
              icon: const Icon(Icons.add),
              label: const Text('Add device'),
            ),
          ),
        ],
      ),
    );
  }

  void _showDeviceDetails(BuildContext context, ScaleDevice device) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              device.name,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            _DetailLine('Model', device.modelName),
            _DetailLine('MAC / ID', device.macAddress),
            _DetailLine('Hardware', device.electrodeType.label),
            _DetailLine('BLE Profile', device.protocolType.label),
            _DetailLine('Service UUID', ScaleBleUuids.lefuService),
            const SizedBox(height: 14),
            if (ref.read(appStateProvider).devices.length > 1)
              OutlinedButton.icon(
                onPressed: () {
                  ref.read(appStateProvider.notifier).removeDevice(device.id);
                  Navigator.pop(context);
                },
                icon: const Icon(
                  Icons.delete_outline,
                  color: ScaleColors.statusHigh,
                ),
                label: const Text(
                  'Unpair Device',
                  style: TextStyle(color: ScaleColors.statusHigh),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openScannerSheet(BuildContext context) {
    ref.read(scaleSessionProvider.notifier).scanForScales();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final session = ref.watch(scaleSessionProvider);
          final useSim = ref.watch(
            appStateProvider.select((s) => s.useSimulatorBle),
          );
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Add Smart Scale',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      useSim ? 'Simulator' : 'Live BLE',
                      style: const TextStyle(
                        fontSize: 12,
                        color: ScaleColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  session.statusMessage,
                  style: const TextStyle(color: ScaleColors.textMuted),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () =>
                      ref.read(scaleSessionProvider.notifier).scanForScales(),
                  icon: const Icon(Icons.bluetooth_searching, size: 18),
                  label: const Text('Scan / Pick Bluetooth Device'),
                ),
                const SizedBox(height: 12),
                if (session.discoveredDevices.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  for (final d in session.discoveredDevices)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: ScaleColors.primarySoft,
                        child: Icon(
                          Icons.monitor_weight_outlined,
                          color: ScaleColors.primary,
                        ),
                      ),
                      title: Text(
                        d.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${d.electrodeType.label} • RSSI ${d.rssi} dBm',
                      ),
                      trailing: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(72, 36),
                        ),
                        onPressed: () {
                          ref.read(appStateProvider.notifier).addDevice(
                                ScaleDevice(
                                  id: d.id,
                                  name: d.name,
                                  modelName: d.id,
                                  macAddress: d.id,
                                  electrodeType: d.electrodeType,
                                  protocolType: d.protocolType,
                                ),
                              );
                          Navigator.pop(context);
                        },
                        child: const Text('Pair'),
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ScaleHardwareCard extends StatelessWidget {
  const _ScaleHardwareCard({required this.device});

  final ScaleDevice device;

  @override
  Widget build(BuildContext context) {
    final isEight = device.electrodeType == ScaleElectrodeType.eightElectrode;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isEight ? const Color(0xFF1E2430) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isEight ? const Color(0xFF334155) : ScaleColors.hairlineLight,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Body fat scale',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: isEight ? Colors.white70 : ScaleColors.textMuted,
                ),
              ),
              if (isEight)
                const Icon(
                  Icons.accessibility_new,
                  color: Colors.white70,
                  size: 17,
                ),
            ],
          ),
          const Spacer(),
          Container(
            width: 108,
            height: 108,
            decoration: BoxDecoration(
              color: isEight
                  ? const Color(0xFF11161F)
                  : const Color(0xFFE9EEF5),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isEight ? const Color(0xFF334155) : Colors.white,
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 54,
                  height: 20,
                  decoration: BoxDecoration(
                    color: ScaleColors.primary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '00.0',
                    style: kTabularStyle.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: ScaleColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  device.modelName,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: isEight ? Colors.white60 : ScaleColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: ScaleColors.textMuted)),
          Text(
            value,
            style: kTabularStyle.copyWith(fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
