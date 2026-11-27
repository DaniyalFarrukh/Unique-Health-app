import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/scale_models.dart';
import '../../core/services/health_sync_service.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/health_widgets.dart';
import '../ble/device_management_screen.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key, required this.onJumpToDiet});

  final VoidCallback onJumpToDiet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final profile = state.activeProfile;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headerBg =
        isDark ? const Color(0x30FFFFFF) : Colors.white.withValues(alpha: 0.9);
    final circleBg =
        isDark ? const Color(0x28FFFFFF) : ScaleColors.primarySoft;

    return Scaffold(
      body: DashboardBackdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              // Account card (More.jpeg)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: headerBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : ScaleColors.hairlineLight,
                  ),
                ),
                child: Row(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(28),
                      onTap: () => showProfileEditorSheet(
                        context,
                        ref,
                        existing: profile,
                      ),
                      child: ProfileAvatar(profile: profile, radius: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: InkWell(
                        onTap: () => _openAccountSheet(context, ref, state),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.accountEmail.isNotEmpty
                                  ? state.accountEmail
                                  : profile.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'Account management',
                              style: TextStyle(
                                fontSize: 13,
                                color: ScaleColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Material(
                      color: circleBg,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: IconButton(
                        tooltip: 'Toggle Light / Dark theme',
                        icon: const Icon(Icons.contrast_rounded),
                        onPressed: () => ref
                            .read(appStateProvider.notifier)
                            .toggleThemeMode(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              const _MoreSectionTitle('Archives'),
              _MoreMenuCard(
                icon: Icons.badge_outlined,
                title: 'Member management',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MemberManagementScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              _MoreMenuCard(
                icon: Icons.devices_other_outlined,
                title: 'Device management',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DeviceManagementScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 22),

              const _MoreSectionTitle('Setting'),
              _MoreMenuCard(
                icon: Icons.settings_outlined,
                title: 'General settings',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const GeneralSettingsScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              _MoreMenuCard(
                icon: Icons.verified_user_outlined,
                title: 'Permission management',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PermissionManagementScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              _MoreMenuCard(
                icon: Icons.menu_book_outlined,
                title: 'Food Database',
                onTap: onJumpToDiet,
              ),
              const SizedBox(height: 22),

              const _MoreSectionTitle('Feedback'),
              _MoreMenuCard(
                icon: Icons.mail_outline_rounded,
                title: 'Comments And Feedback',
                onTap: () => _openInfoDialog(
                  context,
                  title: 'Comments And Feedback',
                  body:
                      'For scale model compatibility, app feedback, or export suggestions, contact support or share diagnostic details from your device.',
                ),
              ),
              const SizedBox(height: 10),
              _MoreMenuCard(
                icon: Icons.help_outline_rounded,
                title: 'FAQ',
                onTap: () => _openInfoDialog(
                  context,
                  title: 'FAQ',
                  body:
                      '1. Step on barefoot cleanly with dry feet.\n2. Keep Bluetooth turned on and pair via Select device.\n3. Open Measurement report -> Share Data (PDF) to export a PDF summary.',
                ),
              ),
              const SizedBox(height: 22),

              const _MoreSectionTitle('Data sharing'),
              _MoreMenuCard(
                icon: Icons.shield_outlined,
                title: 'Third-party Services',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const GeneralSettingsScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              _MoreMenuCard(
                icon: Icons.library_books_outlined,
                title: 'Shared Health',
                onTap: () => _openInfoDialog(
                  context,
                  title: 'Shared Health',
                  body:
                      'Active profiles on this device: ${state.profiles.length}. Use Measurement report -> Share Data (PDF) to send reports to family or clinicians.',
                ),
              ),
              const SizedBox(height: 22),

              const _MoreSectionTitle('Other'),
              _MoreMenuCard(
                icon: Icons.error_outline_rounded,
                title: 'Terms of use and privacy policy',
                onTap: () => _openInfoDialog(
                  context,
                  title: 'Terms & Privacy Policy',
                  body:
                      'Measurements and personal profile fields are stored locally on your device. System health sync (${HealthSyncService.platformServiceName}) remains off unless enabled.',
                ),
              ),
              const SizedBox(height: 10),
              _MoreMenuCard(
                icon: Icons.info_outline_rounded,
                title: 'About us',
                onTap: () {
                  showAboutDialog(
                    context: context,
                    applicationName: 'Unique Health',
                    applicationVersion: '1.0.0',
                    children: const [
                      Text(
                        'Cross-platform smart scale and body composition companion built with Flutter.',
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAccountSheet(
    BuildContext context,
    WidgetRef ref,
    AppDataState state,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Account management',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                'Signed in via ${state.authMethod.label}${state.accountEmail.isNotEmpty ? ' • ${state.accountEmail}' : ''}',
                style: const TextStyle(color: ScaleColors.textMuted),
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit Profile (Username & Photo)'),
                subtitle: Text(state.activeProfile.name),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  showProfileEditorSheet(
                    context,
                    ref,
                    existing: state.activeProfile,
                  );
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.replay_outlined),
                title: const Text('Replay Setup Flow'),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  ref.read(appStateProvider.notifier).resetOnboarding();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.logout_rounded,
                  color: ScaleColors.statusHigh,
                ),
                title: const Text(
                  'Sign Out',
                  style: TextStyle(color: ScaleColors.statusHigh),
                ),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  ref.read(appStateProvider.notifier).signOut();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openInfoDialog(
    BuildContext context, {
    required String title,
    required String body,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _MoreSectionTitle extends StatelessWidget {
  const _MoreSectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _MoreMenuCard extends StatelessWidget {
  const _MoreMenuCard({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconBg = isDark ? ScaleColors.tileDark : ScaleColors.primarySoft;

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 6,
        ),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
          child: Icon(icon, size: 20, color: ScaleColors.textMuted),
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500),
        ),
        trailing: const Icon(
          Icons.chevron_right,
          size: 18,
          color: ScaleColors.textMuted,
        ),
        onTap: onTap,
      ),
    );
  }
}

class MemberManagementScreen extends ConsumerWidget {
  const MemberManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Member management')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showProfileEditorSheet(context, ref),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add Member'),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: state.profiles.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final p = state.profiles[index];
          final active = p.id == state.activeProfileId;
          return Card(
            child: ListTile(
              leading: ProfileAvatar(
                profile: p,
                radius: 20,
                filled: active,
              ),
              title: Text(
                p.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${p.sex.label} • ${p.age}y • ${p.heightCm.round()} cm • ${p.mode.label}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.edit_outlined),
                onPressed: () =>
                    showProfileEditorSheet(context, ref, existing: p),
              ),
              onTap: () => ref.read(appStateProvider.notifier).switchProfile(p.id),
            ),
          );
        },
      ),
    );
  }
}

Future<void> showProfileEditorSheet(
  BuildContext context,
  WidgetRef ref, {
  UserProfile? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ProfileEditorSheet(existing: existing),
  );
}

class _ProfileEditorSheet extends ConsumerStatefulWidget {
  const _ProfileEditorSheet({this.existing});
  final UserProfile? existing;

  @override
  ConsumerState<_ProfileEditorSheet> createState() =>
      _ProfileEditorSheetState();
}

class _ProfileEditorSheetState extends ConsumerState<_ProfileEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _heightCtrl;
  late final TextEditingController _targetCtrl;
  late BiologicalSex _sex;
  late ProfileMode _mode;
  String? _avatarBase64;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _ageCtrl = TextEditingController(text: (e?.age ?? 25).toString());
    _heightCtrl =
        TextEditingController(text: (e?.heightCm ?? 168).round().toString());
    _targetCtrl = TextEditingController(
      text: (e?.targetWeightKg ?? 60).toStringAsFixed(1),
    );
    _sex = e?.sex ?? BiologicalSex.female;
    _mode = e?.mode ?? ProfileMode.standard;
    _avatarBase64 = e?.avatarBase64;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              existing == null ? 'New Member Profile' : 'Edit Profile',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: () async {
                      final encoded = await pickProfilePhotoBase64();
                      if (encoded != null && mounted) {
                        setState(() => _avatarBase64 = encoded);
                      }
                    },
                    icon: ProfileAvatar(
                      profile: (existing ??
                              UserProfile(
                                id: 'tmp',
                                name: _nameCtrl.text.isEmpty
                                    ? 'U'
                                    : _nameCtrl.text,
                                sex: _sex,
                                age: 25,
                                heightCm: 168,
                                targetWeightKg: 60,
                              ))
                          .copyWith(
                        avatarBase64: _avatarBase64,
                        clearAvatar: _avatarBase64 == null,
                      ),
                      radius: 24,
                    ),
                    label: Text(
                      _avatarBase64 == null ? 'Add Photo' : 'Change Photo',
                    ),
                  ),
                  if (_avatarBase64 != null)
                    TextButton(
                      onPressed: () => setState(() => _avatarBase64 = null),
                      child: const Text('Remove'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Username / Display Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ageCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Age',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _heightCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Height (cm)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _targetCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Target weight (kg)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<BiologicalSex>(
              initialValue: _sex,
              decoration: const InputDecoration(
                labelText: 'Gender / Biological Sex (for BIA)',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final s in BiologicalSex.values)
                  DropdownMenuItem(value: s, child: Text(s.label)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _sex = v);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ProfileMode>(
              initialValue: _mode,
              decoration: const InputDecoration(
                labelText: 'Measurement Mode',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final m in ProfileMode.values)
                  DropdownMenuItem(value: m, child: Text(m.label)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _mode = v);
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: ScaleColors.statusHigh,
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                final name = _nameCtrl.text.trim();
                if (name.isEmpty) {
                  setState(() => _error = 'Please enter a username.');
                  return;
                }
                final profile = UserProfile(
                  id: existing?.id ??
                      'p_${DateTime.now().millisecondsSinceEpoch}',
                  name: name,
                  sex: _sex,
                  age: (int.tryParse(_ageCtrl.text.trim()) ?? 25).clamp(5, 110),
                  heightCm: (double.tryParse(
                            _heightCtrl.text.trim().replaceAll(',', '.'),
                          ) ??
                          168)
                      .clamp(60, 230),
                  targetWeightKg: double.tryParse(
                        _targetCtrl.text.trim().replaceAll(',', '.'),
                      ) ??
                      60,
                  mode: _mode,
                  isPrimary: existing?.isPrimary ?? false,
                  avatarBase64: _avatarBase64,
                );
                if (existing == null) {
                  ref.read(appStateProvider.notifier).addProfile(profile);
                } else {
                  ref.read(appStateProvider.notifier).updateProfile(profile);
                }
                Navigator.pop(context);
              },
              child: const Text('Save Profile'),
            ),
          ],
        ),
      ),
    );
  }
}

class GeneralSettingsScreen extends ConsumerWidget {
  const GeneralSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final notifier = ref.read(appStateProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('General settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Weight Unit',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<WeightUnit>(
                    segments: [
                      for (final u in WeightUnit.values)
                        ButtonSegment(value: u, label: Text(u.label)),
                    ],
                    selected: {state.unit},
                    onSelectionChanged: (set) => notifier.setUnit(set.first),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Use BLE Scale Simulator'),
                  subtitle: const Text(
                    'Turn off to scan and connect to a real Bluetooth smart scale',
                  ),
                  value: state.useSimulatorBle,
                  onChanged: notifier.setUseSimulatorBle,
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text('Dark Theme'),
                  value: state.themeMode == ThemeMode.dark,
                  onChanged: (_) => notifier.toggleThemeMode(),
                ),
                const Divider(),
                SwitchListTile(
                  title: Text('${HealthSyncService.platformServiceName} Sync'),
                  subtitle: const Text(
                    'Sync weight, body fat %, lean mass, and heart rate',
                  ),
                  value: state.healthSyncEnabled,
                  onChanged: (v) async {
                    final res = await notifier.toggleHealthSync(v);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(res.message)),
                    );
                  },
                ),
                if (state.healthSyncEnabled) ...[
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.sync),
                    title: const Text('Sync Latest Measurement Now'),
                    onTap: () async {
                      final res = await notifier.syncLatestToHealth();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(res.message)),
                      );
                    },
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.download_outlined),
                    title: Text(
                      'Import Weights from ${HealthSyncService.platformServiceName}',
                    ),
                    onTap: () async {
                      final res = await notifier.importFromHealth();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(res.message)),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PermissionManagementScreen extends StatelessWidget {
  const PermissionManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Permission management')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.bluetooth, color: ScaleColors.primary),
                  title: Text('Bluetooth Scan & Connect'),
                  subtitle: Text(
                    'Required on Android 12+ and iOS to discover and receive weight and impedance packets.',
                  ),
                ),
                const Divider(),
                const ListTile(
                  leading: Icon(Icons.location_on_outlined),
                  title: Text('Location (Android 11 and below)'),
                  subtitle: Text(
                    'Only requested on legacy Android APIs where BLE scanning requires location.',
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.favorite_border),
                  title: Text(HealthSyncService.platformServiceName),
                  subtitle: const Text(
                    'Optional permission to sync weight, BMI, and body fat % with your phone.',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
