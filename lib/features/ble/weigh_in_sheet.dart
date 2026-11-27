import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/scale_models.dart';
import '../../core/services/bia_calculator.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import 'scale_driver.dart';

Future<void> showWeighInSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _WeighInSheet(),
  );
}

class _WeighInSheet extends ConsumerStatefulWidget {
  const _WeighInSheet();

  @override
  ConsumerState<_WeighInSheet> createState() => _WeighInSheetState();
}

class _WeighInSheetState extends ConsumerState<_WeighInSheet> {
  int _tab = 0; // 0: Scale Weigh-In, 1: Manual / Tare
  final _manualWeightCtrl = TextEditingController();
  final _adultWeightCtrl = TextEditingController();
  final _combinedWeightCtrl = TextEditingController();
  String? _inputError;

  double? _parseDecimal(String raw) =>
      double.tryParse(raw.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    _manualWeightCtrl.dispose();
    _adultWeightCtrl.dispose();
    _combinedWeightCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    final session = ref.watch(scaleSessionProvider);
    final unit = appState.unit;
    final profile = appState.activeProfile;
    final device = appState.activeDevice;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                icon: Icon(Icons.bluetooth),
                label: Text('Smart Scale'),
              ),
              ButtonSegment(
                value: 1,
                icon: Icon(Icons.edit_outlined),
                label: Text('Manual / Baby'),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (set) => setState(() => _tab = set.first),
          ),
          const SizedBox(height: 16),
          if (_tab == 0) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          device?.name ?? 'No Scale Paired',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          appState.useSimulatorBle ? 'Simulator' : 'Real BLE',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ScaleColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      session.liveWeightKg > 0
                          ? unit.format(session.liveWeightKg)
                          : '0.0 ${unit.label}',
                      style: kTabularStyle.copyWith(
                        fontSize: 36,
                        fontWeight: FontWeight.w600,
                        color: ScaleColors.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      session.statusMessage,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        color: ScaleColors.textMuted,
                      ),
                    ),
                    if (session.errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        session.errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: ScaleColors.statusHigh,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: session.isActive ||
                                session.phase == ScaleSessionPhase.completed
                            ? session.progress
                            : 0,
                        minHeight: 6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (session.isActive)
              OutlinedButton(
                onPressed: () =>
                    ref.read(scaleSessionProvider.notifier).cancelWeighIn(),
                child: const Text('Cancel Weigh-In'),
              )
            else if (session.phase == ScaleSessionPhase.completed)
              FilledButton(
                onPressed: () {
                  ref.read(scaleSessionProvider.notifier).resetSession();
                  Navigator.pop(context);
                },
                child: const Text('Done & View Result'),
              )
            else
              FilledButton.icon(
                onPressed: () =>
                    ref.read(scaleSessionProvider.notifier).startWeighIn(),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  appState.useSimulatorBle
                      ? 'Start Simulated Weigh-In (${profile.name})'
                      : 'Connect & Weigh (${profile.name})',
                ),
              ),
          ] else ...[
            if (profile.mode == ProfileMode.babyOrPet) ...[
              const Text(
                'Baby / Pet Tare Mode: enter adult weight alone, then combined weight holding baby/pet.',
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _adultWeightCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Adult weight (${unit.label})',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _combinedWeightCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Adult + Baby/Pet (${unit.label})',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  final a = _parseDecimal(_adultWeightCtrl.text);
                  final c = _parseDecimal(_combinedWeightCtrl.text);
                  if (a == null || c == null || c <= a) {
                    setState(
                      () => _inputError =
                          'Enter adult weight and a higher combined weight.',
                    );
                    return;
                  }
                  final diff = c - a;
                  final kg = unit == WeightUnit.kg
                      ? diff
                      : (unit == WeightUnit.lb
                          ? diff / 2.20462262
                          : diff / 0.15747304);
                  _saveManualWeight(kg, profile, unit);
                },
                child: const Text('Save Tare Weight'),
              ),
            ] else ...[
              TextField(
                controller: _manualWeightCtrl,
                onChanged: (_) {
                  if (_inputError != null) setState(() => _inputError = null);
                },
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Weight (${unit.label})',
                  hintText: 'e.g. 52.4',
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_inputError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _inputError!,
                  style: const TextStyle(
                    color: ScaleColors.statusHigh,
                    fontSize: 12.5,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  final val = _parseDecimal(_manualWeightCtrl.text);
                  if (val == null || val <= 0) {
                    setState(
                      () => _inputError = 'Please enter a valid positive weight.',
                    );
                    return;
                  }
                  final kg = unit == WeightUnit.kg
                      ? val
                      : (unit == WeightUnit.lb
                          ? val / 2.20462262
                          : val / 0.15747304);
                  _saveManualWeight(kg, profile, unit);
                },
                child: const Text('Save Measurement'),
              ),
            ],
          ],
        ],
      ),
    );
  }

  void _saveManualWeight(double kg, UserProfile profile, WeightUnit unit) {
    final measurement = BiaCalculator.compute(
      id: 'manual_${DateTime.now().millisecondsSinceEpoch}',
      profile: profile,
      weightKg: kg,
      timestamp: DateTime.now(),
      deviceName: 'Manual Entry',
      includeSegmental: false,
    );
    ref.read(appStateProvider.notifier).addMeasurement(measurement);
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(content: Text('Saved ${unit.format(kg)} measurement')),
    );
  }
}
