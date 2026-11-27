import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/scale_models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import 'scale_driver.dart';

/// Matches IF LOGS IN UI / weighing scale.jpeg ("Select device").
class SelectDeviceScreen extends ConsumerStatefulWidget {
  const SelectDeviceScreen({super.key});

  @override
  ConsumerState<SelectDeviceScreen> createState() =>
      _SelectDeviceScreenState();
}

class _SelectDeviceScreenState extends ConsumerState<SelectDeviceScreen> {
  final PageController _carouselCtrl = PageController(viewportFraction: 0.62);
  int _index = 0;

  @override
  void dispose() {
    _carouselCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? ScaleColors.surfaceDark : ScaleColors.surfaceLight;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                  IconButton(
                    tooltip: 'Scan nearby Bluetooth scales',
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    onPressed: () => _openScannerSheet(
                      context,
                      title: 'Body fat/Weighing scale',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  'Select device',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(height: 18),
              const Center(
                child: Text(
                  'Add your smart device',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 210,
                child: PageView(
                  controller: _carouselCtrl,
                  onPageChanged: (i) => setState(() => _index = i),
                  children: [
                    AnimatedScale(
                      scale: _index == 0 ? 1.0 : 0.85,
                      duration: const Duration(milliseconds: 220),
                      child: const Center(
                        child: SizedBox(
                          width: 196,
                          height: 196,
                          child: CustomPaint(painter: _BodyScaleArtPainter()),
                        ),
                      ),
                    ),
                    AnimatedScale(
                      scale: _index == 1 ? 1.0 : 0.85,
                      duration: const Duration(milliseconds: 220),
                      child: const Center(
                        child: SizedBox(
                          width: 164,
                          height: 196,
                          child: CustomPaint(
                            painter: _KitchenScaleArtPainter(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              _DeviceCategoryCard(
                color: cardColor,
                iconPainter: const _BodyScaleArtPainter(),
                label: 'Body fat/Weighing scale',
                onTap: () => _openScannerSheet(
                  context,
                  title: 'Body fat/Weighing scale',
                ),
              ),
              const SizedBox(height: 12),
              _DeviceCategoryCard(
                color: cardColor,
                iconPainter: const _KitchenScaleArtPainter(),
                label: 'Kitchen/nutrition/coffee scale',
                onTap: () => _openScannerSheet(
                  context,
                  title: 'Kitchen/nutrition/coffee scale',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openScannerSheet(BuildContext context, {required String title}) {
    ref.read(scaleSessionProvider.notifier).scanForScales();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _BlePairSheet(title: title),
    );
  }
}

class _DeviceCategoryCard extends StatelessWidget {
  const _DeviceCategoryCard({
    required this.color,
    required this.iconPainter,
    required this.label,
    required this.onTap,
  });

  final Color color;
  final CustomPainter iconPainter;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                height: 44,
                child: CustomPaint(painter: iconPainter),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: ScaleColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BlePairSheet extends ConsumerWidget {
  const _BlePairSheet({required this.title});
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(scaleSessionProvider);
    final useSim = ref.watch(appStateProvider.select((s) => s.useSimulatorBle));

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('Sim')),
                    ButtonSegment(value: false, label: Text('BLE')),
                  ],
                  selected: {useSim},
                  onSelectionChanged: (set) {
                    ref
                        .read(appStateProvider.notifier)
                        .setUseSimulatorBle(set.first);
                    Future.microtask(
                      () => ref
                          .read(scaleSessionProvider.notifier)
                          .scanForScales(),
                    );
                  },
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    session.phase == ScaleSessionPhase.error
                        ? (session.errorMessage ?? session.statusMessage)
                        : session.statusMessage,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: session.phase == ScaleSessionPhase.error
                          ? ScaleColors.statusHigh
                          : ScaleColors.textMuted,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      ref.read(scaleSessionProvider.notifier).scanForScales(),
                  child: const Text('Rescan'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (session.discoveredDevices.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Wake up your scale by stepping on it, then tap Rescan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: ScaleColors.textMuted),
                  ),
                ),
              )
            else
              for (final d in session.discoveredDevices)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.monitor_weight_outlined,
                    color: ScaleColors.primary,
                  ),
                  title: Text(d.name),
                  subtitle: Text('${d.electrodeType.label} • RSSI ${d.rssi}'),
                  trailing: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(76, 36),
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
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Paired ${d.name}')),
                      );
                    },
                    child: const Text('Pair'),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _BodyScaleArtPainter extends CustomPainter {
  const _BodyScaleArtPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(size.width * 0.04),
      Radius.circular(size.width * 0.14),
    );
    canvas.drawRRect(rrect, Paint()..color = const Color(0xFFF3F4F6));
    final linePaint = Paint()
      ..color = const Color(0xFFD1D5DB)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(rrect.left, size.height * 0.5),
      Offset(rrect.right, size.height * 0.5),
      linePaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.5, rrect.top),
      Offset(size.width * 0.5, rrect.bottom),
      linePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.width * 0.5, size.height * 0.16),
          width: size.width * 0.24,
          height: size.height * 0.11,
        ),
        Radius.circular(size.width * 0.03),
      ),
      Paint()..color = const Color(0xFF9CA3AF),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _KitchenScaleArtPainter extends CustomPainter {
  const _KitchenScaleArtPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final insetX = size.width * 0.1;
    final rect = Rect.fromLTWH(insetX, 4, size.width - insetX * 2, size.height - 8);
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.width * 0.14),
    );
    canvas.drawRRect(rrect, Paint()..color = const Color(0xFFF3F4F6));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.width * 0.5, size.height * 0.78),
          width: size.width * 0.34,
          height: size.height * 0.11,
        ),
        Radius.circular(size.width * 0.025),
      ),
      Paint()..color = const Color(0xFFCBD5E1),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
