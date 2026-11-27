import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:universal_ble/universal_ble.dart';

import '../../core/models/scale_models.dart';
import '../../core/services/health_sync_service.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/health_widgets.dart';
import '../ble/scale_driver.dart';

/// Multi-step first-run onboarding flow:
/// Terms & Conditions -> Basic Information -> (Guest Mode) ->
/// Personal Information -> Get Permission -> Add Device.
class OnboardingFlow extends ConsumerStatefulWidget {
  const OnboardingFlow({super.key});

  @override
  ConsumerState<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends ConsumerState<OnboardingFlow> {
  final _navKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    final termsAccepted =
        ref.watch(appStateProvider.select((s) => s.termsAccepted));

    return Navigator(
      key: _navKey,
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (_) => termsAccepted
            ? _buildWelcomeScreen()
            : _TermsScreen(
                onAgreed: () {
                  ref.read(appStateProvider.notifier).acceptTerms();
                  _navKey.currentState?.pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => _buildWelcomeScreen(),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _buildWelcomeScreen() {
    return _WelcomeHeroScreen(
      onBasicSettings: _pushBasicInfo,
      onGuestMode: () => _pushGuestOrPersonal(guest: true),
      onSignedIn: () => _pushGuestOrPersonal(guest: false),
    );
  }

  void _pushBasicInfo() {
    _navKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => _BasicInfoScreen(onNext: _pushGuestOrPersonal),
      ),
    );
  }

  void _pushGuestOrPersonal({required bool guest}) {
    if (guest) {
      _navKey.currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) => _GuestModeScreen(
            onUnitSettings: () => _navKey.currentState?.pop(),
            onContinue: ({required bool asGuest}) {
              ref.read(appStateProvider.notifier).setGuestMode(asGuest);
              _pushPersonalInfo();
            },
          ),
        ),
      );
    } else {
      ref.read(appStateProvider.notifier).setGuestMode(false);
      _pushPersonalInfo();
    }
  }

  void _pushPersonalInfo() {
    _navKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => _PersonalInfoScreen(
          onSaved: () {
            _navKey.currentState?.push(
              MaterialPageRoute<void>(
                builder: (_) => _GetPermissionScreen(
                  onNext: () {
                    _navKey.currentState?.push(
                      MaterialPageRoute<void>(
                        builder: (_) => const _AddDeviceOnboardingScreen(),
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Screen 0: Terms & Conditions (must tick before entering setup screens)
// ---------------------------------------------------------------------------
class _TermsScreen extends StatefulWidget {
  const _TermsScreen({required this.onAgreed});
  final VoidCallback onAgreed;

  @override
  State<_TermsScreen> createState() => _TermsScreenState();
}

class _TermsScreenState extends State<_TermsScreen> {
  bool _accepted = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Terms & Conditions',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              const Text(
                'Please review and accept our terms before setting up Scale.',
                style: TextStyle(color: ScaleColors.textMuted, fontSize: 14),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: Card(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '1. Wellness & Non-Diagnostic Use',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Scale provides body weight, BMI, bioelectrical impedance estimates, and nutrition tracking for personal fitness and wellness reference only. Measurements are not medical diagnoses.',
                          style: TextStyle(
                            height: 1.5,
                            color: ScaleColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          '2. Body Data & Local Privacy',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Your profile metrics (gender, birthday, height) are used locally to calculate body composition from smart scale readings. System health sync (${HealthSyncService.platformServiceName}) stays off unless you enable it.',
                          style: const TextStyle(
                            height: 1.5,
                            color: ScaleColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          '3. Bluetooth & Safety Notice',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Bluetooth permission is used solely to discover and read data from nearby compatible scales. Individuals with implanted electronic medical devices or who are pregnant should use Pregnancy / Weight-Only mode.',
                          style: TextStyle(
                            height: 1.5,
                            color: ScaleColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _accepted = !_accepted),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Checkbox(
                        value: _accepted,
                        onChanged: (v) => setState(() => _accepted = v ?? false),
                      ),
                      const Expanded(
                        child: Text(
                          'I have read and agree to the Terms & Conditions and Privacy Policy',
                          style: TextStyle(fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _accepted ? widget.onAgreed : null,
                child: const Text('Agree & Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Screen 0.5: Hero Welcome Screen (matches uploaded welcome reference photo)
// ---------------------------------------------------------------------------
class _WelcomeHeroScreen extends ConsumerWidget {
  const _WelcomeHeroScreen({
    required this.onBasicSettings,
    required this.onGuestMode,
    required this.onSignedIn,
  });

  final VoidCallback onBasicSettings;
  final VoidCallback onGuestMode;
  final VoidCallback onSignedIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: const Color(0xFF14181F),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/welcome_hero.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.25, 0.55, 1.0],
                colors: [
                  Color(0x990D1117),
                  Color(0x1A0D1117),
                  Color(0x400D1117),
                  Color(0xD90D1117),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Unique Health',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const Spacer(),
                      Material(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: IconButton(
                          tooltip: 'Basic settings',
                          icon: const Icon(
                            Icons.layers_outlined,
                            color: Colors.white,
                            size: 22,
                          ),
                          onPressed: onBasicSettings,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xE62E4374),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    onPressed: onGuestMode,
                    icon: const Icon(Icons.person, size: 19),
                    label: const Text('Guest mode'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xF00B0D12),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    onPressed: () => showGoogleSignInSheet(
                      context,
                      onSuccess: onSignedIn,
                    ),
                    icon: Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Text(
                        'G',
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    label: const Text('Google Sign-In'),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Divider(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text(
                          'or',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF3662F5),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    onPressed: () => showEmailAuthSheet(
                      context,
                      onSuccess: onSignedIn,
                    ),
                    child: const Text('Email login/registration'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Screen 1: Basic information (matches 1st screen.jpeg)
// ---------------------------------------------------------------------------
class _BasicInfoScreen extends ConsumerWidget {
  const _BasicInfoScreen({required this.onNext});
  final void Function({required bool guest}) onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final notifier = ref.read(appStateProvider.notifier);

    final darkLabel = switch (state.themeMode) {
      ThemeMode.system => 'Following system',
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
    };

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Basic information',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text(
                'Set basic information before using',
                style: TextStyle(color: ScaleColors.textMuted, fontSize: 14.5),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: ListView(
                  children: [
                    _SettingRow(
                      label: 'Unit of weight',
                      value: state.unit.label,
                      trailingLeading: IconButton(
                        icon: const Icon(
                          Icons.help_outline,
                          size: 18,
                          color: ScaleColors.textMuted,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () {
                          showDialog<void>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Weight Unit'),
                              content: const Text(
                                'Choose kg, lb, or st (stone) for scale display and measurement reports.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: const Text('OK'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      onTap: () => _pickOption<WeightUnit>(
                        context,
                        title: 'Unit of weight',
                        options: WeightUnit.values,
                        labelOf: (u) => u.label,
                        current: state.unit,
                        onSelected: notifier.setUnit,
                      ),
                    ),
                    _SettingRow(
                      label: 'Unit of length',
                      value: state.lengthUnit.label,
                      onTap: () => _pickOption<LengthUnit>(
                        context,
                        title: 'Unit of length',
                        options: LengthUnit.values,
                        labelOf: (u) => u.label,
                        current: state.lengthUnit,
                        onSelected: notifier.setLengthUnit,
                      ),
                    ),
                    _SettingRow(
                      label: 'Language',
                      value: state.language,
                      onTap: () => _pickOption<String>(
                        context,
                        title: 'Language',
                        options: const [
                          'English',
                          'Spanish',
                          'French',
                          'German',
                          'Arabic',
                        ],
                        labelOf: (v) => v,
                        current: state.language,
                        onSelected: notifier.setLanguage,
                      ),
                    ),
                    _SettingRow(
                      label: 'Region',
                      value: state.region,
                      onTap: () => _pickOption<String>(
                        context,
                        title: 'Region',
                        options: const [
                          'United Kingdom',
                          'United States',
                          'Pakistan',
                          'United Arab Emirates',
                          'Saudi Arabia',
                          'India',
                          'Canada',
                          'Australia',
                          'Germany',
                          'France',
                          'Spain',
                          'Italy',
                          'Netherlands',
                          'Turkey',
                          'Malaysia',
                          'Singapore',
                          'Japan',
                          'South Korea',
                          'Brazil',
                          'Mexico',
                          'South Africa',
                          'Other',
                        ],
                        labelOf: (v) => v,
                        current: state.region,
                        onSelected: notifier.setRegion,
                      ),
                    ),
                    _SettingRow(
                      label: 'Dark Mode',
                      value: darkLabel,
                      onTap: () => _pickOption<ThemeMode>(
                        context,
                        title: 'Dark Mode',
                        options: const [
                          ThemeMode.system,
                          ThemeMode.light,
                          ThemeMode.dark,
                        ],
                        labelOf: (m) => switch (m) {
                          ThemeMode.system => 'Following system',
                          ThemeMode.light => 'Light',
                          ThemeMode.dark => 'Dark',
                        },
                        current: state.themeMode,
                        onSelected: notifier.setThemeMode,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: () => showEmailAuthSheet(
                  context,
                  onSuccess: () => onNext(guest: false),
                ),
                child: const Text('Sign In'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: () => onNext(guest: true),
                child: const Text('Guest mode'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Visitor mode does not save history long-term. We recommend signing in to keep your measurements.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ScaleColors.textMuted,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Screen 2: Guest mode (matches 2nd screen.jpeg)
// ---------------------------------------------------------------------------
class _GuestModeScreen extends ConsumerStatefulWidget {
  const _GuestModeScreen({
    required this.onUnitSettings,
    required this.onContinue,
  });

  final VoidCallback onUnitSettings;
  final void Function({required bool asGuest}) onContinue;

  @override
  ConsumerState<_GuestModeScreen> createState() => _GuestModeScreenState();
}

class _GuestModeScreenState extends ConsumerState<_GuestModeScreen> {
  bool _understood = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: widget.onUnitSettings,
            child: const Text(
              'Unit settings',
              style: TextStyle(color: ScaleColors.textMuted),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Guest mode',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              const Text(
                'Visitor mode only supports measurement features of compatible smart scales.\n\nVisitor mode does not require email or phone login. Measurements remain local on your device and are not synced to the cloud.',
                style: TextStyle(
                  color: ScaleColors.textMuted,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Precautions',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              const Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _BulletLine(
                        'Visitor mode only supports smart human scale devices.',
                      ),
                      _BulletLine(
                        'User information applies only to the current session and is not synced across accounts.',
                      ),
                      _BulletLine(
                        'Visitor data and account data are kept separate and will not auto-merge after signing in.',
                      ),
                    ],
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _understood = !_understood),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(
                        _understood
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: _understood
                            ? ScaleColors.primary
                            : ScaleColors.textMuted,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'I have read and understood the above information',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: ScaleColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed:
                    _understood ? () => widget.onContinue(asGuest: true) : null,
                child: const Text('Enter Visitor mode'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: () => showEmailAuthSheet(
                  context,
                  onSuccess: () => widget.onContinue(asGuest: false),
                ),
                child: const Text('Register/log on'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Screen 3: Personal information (matches 3rd Screeen.jpeg)
// ---------------------------------------------------------------------------
class _PersonalInfoScreen extends ConsumerStatefulWidget {
  const _PersonalInfoScreen({required this.onSaved});
  final VoidCallback onSaved;

  @override
  ConsumerState<_PersonalInfoScreen> createState() =>
      _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends ConsumerState<_PersonalInfoScreen> {
  late BiologicalSex _sex;
  late DateTime _birthday;
  late double _heightCm;
  String? _avatarBase64;
  bool _initialized = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final profile = state.activeProfile;
    if (!_initialized) {
      _sex = profile.sex;
      _birthday = DateTime(DateTime.now().year - profile.age, 6, 16);
      _heightCm = profile.heightCm;
      _avatarBase64 = profile.avatarBase64;
      _initialized = true;
    }

    final previewProfile = profile.copyWith(
      avatarBase64: _avatarBase64,
      clearAvatar: _avatarBase64 == null,
    );

    final heightDisplay = state.lengthUnit == LengthUnit.cm
        ? _heightCm.toStringAsFixed(1)
        : state.lengthUnit.formatCm(_heightCm);

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Personal information',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 20),
              Center(
                child: Column(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(48),
                      onTap: () async {
                        final encoded = await pickProfilePhotoBase64();
                        if (encoded != null && mounted) {
                          setState(() => _avatarBase64 = encoded);
                        }
                      },
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ProfileAvatar(profile: previewProfile, radius: 42),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: ScaleColors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Theme.of(context).scaffoldBackgroundColor,
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.camera_alt_outlined,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () async {
                        if (_avatarBase64 != null) {
                          setState(() => _avatarBase64 = null);
                        } else {
                          final encoded = await pickProfilePhotoBase64();
                          if (encoded != null && mounted) {
                            setState(() => _avatarBase64 = encoded);
                          }
                        }
                      },
                      child: Text(
                        _avatarBase64 != null ? 'Remove photo' : 'Add photo',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _SettingRow(
                label: 'Gender',
                value: _sex.label,
                onTap: () => _pickOption<BiologicalSex>(
                  context,
                  title: 'Gender',
                  options: BiologicalSex.values,
                  labelOf: (s) => s.label,
                  current: _sex,
                  onSelected: (s) => setState(() => _sex = s),
                ),
              ),
              _SettingRow(
                label: 'Birthday',
                value: DateFormat('dd/MM/yyyy').format(_birthday),
                onTap: () => _pickBirthdaySheet(context),
              ),
              _SettingRow(
                label: 'Height',
                value: heightDisplay,
                onTap: () => _pickHeightSheet(context, state.lengthUnit),
              ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: () {
                  final age = _calcAge(_birthday);
                  ref.read(appStateProvider.notifier).updateProfile(
                        profile.copyWith(
                          sex: _sex,
                          age: age,
                          heightCm: _heightCm,
                          avatarBase64: _avatarBase64,
                          clearAvatar: _avatarBase64 == null,
                        ),
                      );
                  widget.onSaved();
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _calcAge(DateTime dob) {
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age.clamp(5, 100);
  }

  Future<void> _pickBirthdaySheet(BuildContext context) async {
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardTheme.color,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _BirthdayWheelSheet(initialDate: _birthday),
    );
    if (picked != null && mounted) {
      setState(() => _birthday = picked);
    }
  }

  Future<void> _pickHeightSheet(BuildContext context, LengthUnit unit) async {
    final result = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardTheme.color,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _HeightWheelSheet(
        initialCm: _heightCm,
        lengthUnit: unit,
      ),
    );
    if (result != null && mounted) {
      setState(() => _heightCm = result);
    }
  }
}

class _WheelColumn extends StatelessWidget {
  const _WheelColumn({
    required this.controller,
    required this.itemCount,
    required this.selectedIndex,
    required this.labelBuilder,
    required this.onSelectedItemChanged,
  });

  final FixedExtentScrollController controller;
  final int itemCount;
  final int selectedIndex;
  final String Function(int index) labelBuilder;
  final ValueChanged<int> onSelectedItemChanged;

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).textTheme.bodyLarge?.color ??
        ScaleColors.textPrimaryLight;
    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: 46,
      perspective: 0.002,
      diameterRatio: 1.55,
      physics: const FixedExtentScrollPhysics(),
      onSelectedItemChanged: onSelectedItemChanged,
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: itemCount,
        builder: (context, index) {
          final dist = (index - selectedIndex).abs();
          final isSelected = dist == 0;
          final fontSize = isSelected ? 24.0 : (dist == 1 ? 18.0 : 14.0);
          final alpha = isSelected ? 1.0 : (dist == 1 ? 0.58 : 0.30);
          return Center(
            child: Text(
              labelBuilder(index),
              style: kTabularStyle.copyWith(
                fontSize: fontSize,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: fg.withValues(alpha: alpha),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WheelSheetShell extends StatelessWidget {
  const _WheelSheetShell({
    required this.title,
    required this.wheelChild,
    required this.onCancel,
    required this.onConfirm,
  });

  final String title;
  final Widget wheelChild;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cancelBg = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : const Color(0xFFF1F5F9);
    final cancelFg =
        isDark ? ScaleColors.textPrimaryDark : ScaleColors.textPrimaryLight;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(height: 230, child: wheelChild),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: cancelBg,
                      foregroundColor: cancelFg,
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    onPressed: onCancel,
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF3662F5),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    onPressed: onConfirm,
                    child: const Text('OK'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BirthdayWheelSheet extends StatefulWidget {
  const _BirthdayWheelSheet({required this.initialDate});
  final DateTime initialDate;

  @override
  State<_BirthdayWheelSheet> createState() => _BirthdayWheelSheetState();
}

class _BirthdayWheelSheetState extends State<_BirthdayWheelSheet> {
  static const int _minYear = 1925;
  late final int _maxYear;
  late int _year;
  late int _month;
  late int _day;

  late final FixedExtentScrollController _yearCtrl;
  late final FixedExtentScrollController _monthCtrl;
  late final FixedExtentScrollController _dayCtrl;

  @override
  void initState() {
    super.initState();
    _maxYear = DateTime.now().year - 5;
    _year = widget.initialDate.year.clamp(_minYear, _maxYear);
    _month = widget.initialDate.month.clamp(1, 12);
    final maxDay = DateUtils.getDaysInMonth(_year, _month);
    _day = widget.initialDate.day.clamp(1, maxDay);

    _yearCtrl = FixedExtentScrollController(initialItem: _year - _minYear);
    _monthCtrl = FixedExtentScrollController(initialItem: _month - 1);
    _dayCtrl = FixedExtentScrollController(initialItem: _day - 1);
  }

  @override
  void dispose() {
    _yearCtrl.dispose();
    _monthCtrl.dispose();
    _dayCtrl.dispose();
    super.dispose();
  }

  void _clampDayToMonth() {
    final maxDay = DateUtils.getDaysInMonth(_year, _month);
    if (_day > maxDay) {
      _day = maxDay;
      if (_dayCtrl.hasClients) {
        _dayCtrl.jumpToItem(_day - 1);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final yearCount = _maxYear - _minYear + 1;
    final dayCount = DateUtils.getDaysInMonth(_year, _month);

    return _WheelSheetShell(
      title: 'Birthday',
      wheelChild: Row(
        children: [
          Expanded(
            flex: 4,
            child: _WheelColumn(
              controller: _yearCtrl,
              itemCount: yearCount,
              selectedIndex: _year - _minYear,
              labelBuilder: (i) => '${_minYear + i}',
              onSelectedItemChanged: (i) {
                setState(() {
                  _year = _minYear + i;
                  _clampDayToMonth();
                });
              },
            ),
          ),
          Expanded(
            flex: 3,
            child: _WheelColumn(
              controller: _monthCtrl,
              itemCount: 12,
              selectedIndex: _month - 1,
              labelBuilder: (i) => '${i + 1}',
              onSelectedItemChanged: (i) {
                setState(() {
                  _month = i + 1;
                  _clampDayToMonth();
                });
              },
            ),
          ),
          Expanded(
            flex: 3,
            child: _WheelColumn(
              controller: _dayCtrl,
              itemCount: dayCount,
              selectedIndex: (_day - 1).clamp(0, dayCount - 1),
              labelBuilder: (i) => '${i + 1}',
              onSelectedItemChanged: (i) {
                setState(() => _day = i + 1);
              },
            ),
          ),
        ],
      ),
      onCancel: () => Navigator.pop(context),
      onConfirm: () => Navigator.pop(context, DateTime(_year, _month, _day)),
    );
  }
}

class _HeightWheelSheet extends StatefulWidget {
  const _HeightWheelSheet({
    required this.initialCm,
    required this.lengthUnit,
  });

  final double initialCm;
  final LengthUnit lengthUnit;

  @override
  State<_HeightWheelSheet> createState() => _HeightWheelSheetState();
}

class _HeightWheelSheetState extends State<_HeightWheelSheet> {
  static const int _minCm = 60;
  static const int _maxCm = 230;
  static const int _minFt = 2;
  static const int _maxFt = 7;

  late int _cm;
  late int _feet;
  late int _inches;

  FixedExtentScrollController? _cmCtrl;
  FixedExtentScrollController? _feetCtrl;
  FixedExtentScrollController? _inchCtrl;

  @override
  void initState() {
    super.initState();
    _cm = widget.initialCm.round().clamp(_minCm, _maxCm);
    final totalInches = (widget.initialCm / 2.54).round().clamp(24, 95);
    _feet = (totalInches ~/ 12).clamp(_minFt, _maxFt);
    _inches = totalInches % 12;

    if (widget.lengthUnit == LengthUnit.cm) {
      _cmCtrl = FixedExtentScrollController(initialItem: _cm - _minCm);
    } else {
      _feetCtrl = FixedExtentScrollController(initialItem: _feet - _minFt);
      _inchCtrl = FixedExtentScrollController(initialItem: _inches);
    }
  }

  @override
  void dispose() {
    _cmCtrl?.dispose();
    _feetCtrl?.dispose();
    _inchCtrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isCm = widget.lengthUnit == LengthUnit.cm;

    return _WheelSheetShell(
      title: isCm ? 'Height(cm)' : 'Height(ft/in)',
      wheelChild: isCm
          ? _WheelColumn(
              controller: _cmCtrl!,
              itemCount: _maxCm - _minCm + 1,
              selectedIndex: _cm - _minCm,
              labelBuilder: (i) => '${_minCm + i}',
              onSelectedItemChanged: (i) {
                setState(() => _cm = _minCm + i);
              },
            )
          : Row(
              children: [
                Expanded(
                  child: _WheelColumn(
                    controller: _feetCtrl!,
                    itemCount: _maxFt - _minFt + 1,
                    selectedIndex: _feet - _minFt,
                    labelBuilder: (i) => '${_minFt + i} ft',
                    onSelectedItemChanged: (i) {
                      setState(() => _feet = _minFt + i);
                    },
                  ),
                ),
                Expanded(
                  child: _WheelColumn(
                    controller: _inchCtrl!,
                    itemCount: 12,
                    selectedIndex: _inches,
                    labelBuilder: (i) => '$i in',
                    onSelectedItemChanged: (i) {
                      setState(() => _inches = i);
                    },
                  ),
                ),
              ],
            ),
      onCancel: () => Navigator.pop(context),
      onConfirm: () {
        final resultCm =
            isCm ? _cm.toDouble() : ((_feet * 12 + _inches) * 2.54);
        Navigator.pop(context, resultCm);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Screen 4: Get permission (matches 4th Screen.jpeg)
// ---------------------------------------------------------------------------
class _GetPermissionScreen extends ConsumerStatefulWidget {
  const _GetPermissionScreen({required this.onNext});
  final VoidCallback onNext;

  @override
  ConsumerState<_GetPermissionScreen> createState() =>
      _GetPermissionScreenState();
}

class _GetPermissionScreenState extends ConsumerState<_GetPermissionScreen> {
  bool _granted = false;

  Future<void> _requestBle({bool forceNativePrompt = false}) async {
    final useSim = ref.read(appStateProvider.select((s) => s.useSimulatorBle));
    if (!kIsWeb && (!useSim || forceNativePrompt)) {
      try {
        var has = await UniversalBle.hasPermissions();
        if (!has) {
          await UniversalBle.requestPermissions();
          has = await UniversalBle.hasPermissions();
        }
        if (mounted) setState(() => _granted = has);
        return;
      } catch (_) {}
    }
    if (mounted) setState(() => _granted = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: widget.onNext,
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Get permission',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 24),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _requestBle(forceNativePrompt: true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: ScaleColors.primary.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.bluetooth,
                          color: ScaleColors.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bluetooth information',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Enable Bluetooth and grant permission to search and connect to smart devices nearby',
                              style: TextStyle(
                                color: ScaleColors.textMuted,
                                fontSize: 13.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        _granted ? Icons.check_circle : Icons.chevron_right,
                        color: _granted
                            ? ScaleColors.statusStandard
                            : ScaleColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(),
              Builder(
                builder: (context) {
                  final healthOn = ref.watch(
                    appStateProvider.select((s) => s.healthSyncEnabled),
                  );
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      final res = await ref
                          .read(appStateProvider.notifier)
                          .toggleHealthSync(!healthOn);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(res.message)),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color:
                                  ScaleColors.statusHigh.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.favorite_outline,
                              color: ScaleColors.statusHigh,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  HealthSyncService.platformServiceName,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Optional • Sync weight, body fat, height, and nutrition stats',
                                  style: TextStyle(
                                    color: ScaleColors.textMuted,
                                    fontSize: 13.5,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            healthOn ? Icons.check_circle : Icons.chevron_right,
                            color: healthOn
                                ? ScaleColors.statusStandard
                                : ScaleColors.textMuted,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: () async {
                  await _requestBle();
                  widget.onNext();
                },
                child: const Text('Next'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Screen 5: Add device (matches 5th Screen.jpeg)
// ---------------------------------------------------------------------------
class _AddDeviceOnboardingScreen extends ConsumerStatefulWidget {
  const _AddDeviceOnboardingScreen();

  @override
  ConsumerState<_AddDeviceOnboardingScreen> createState() =>
      _AddDeviceOnboardingScreenState();
}

class _AddDeviceOnboardingScreenState
    extends ConsumerState<_AddDeviceOnboardingScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(scaleSessionProvider.notifier).scanForScales(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(scaleSessionProvider);
    final useSim = ref.watch(appStateProvider.select((s) => s.useSimulatorBle));

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton(
            onPressed: () =>
                ref.read(appStateProvider.notifier).completeOnboarding(),
            child: const Text('Skip'),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Add device',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Sim')),
                      ButtonSegment(value: false, label: Text('BLE')),
                    ],
                    selected: {useSim},
                    onSelectionChanged: (set) {
                      final nextSim = set.first;
                      ref
                          .read(appStateProvider.notifier)
                          .setUseSimulatorBle(nextSim);
                      if (nextSim || !kIsWeb) {
                        Future.microtask(
                          () => ref
                              .read(scaleSessionProvider.notifier)
                              .scanForScales(),
                        );
                      }
                    },
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (session.phase == ScaleSessionPhase.scanning ||
                      (session.discoveredDevices.isEmpty && useSim)) ...[
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                  ] else ...[
                    Icon(
                      session.phase == ScaleSessionPhase.error
                          ? Icons.bluetooth_disabled
                          : Icons.bluetooth_connected,
                      size: 18,
                      color: session.phase == ScaleSessionPhase.error
                          ? ScaleColors.statusHigh
                          : ScaleColors.primary,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      session.phase == ScaleSessionPhase.error
                          ? (session.errorMessage ?? session.statusMessage)
                          : (session.discoveredDevices.isEmpty
                              ? (useSim
                                  ? 'Automatically scan nearby devices...'
                                  : (kIsWeb
                                      ? 'Tap Scan to open Bluetooth picker'
                                      : 'Turn on Bluetooth and tap Scan'))
                              : session.statusMessage),
                      style: TextStyle(
                        color: session.phase == ScaleSessionPhase.error
                            ? ScaleColors.statusHigh
                            : ScaleColors.textMuted,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(scaleSessionProvider.notifier).scanForScales(),
                    child: const Text('Scan'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Center(
                child: SizedBox(
                  width: 220,
                  height: 200,
                  child: CustomPaint(painter: _FeetOnScalePainter()),
                ),
              ),
              const SizedBox(height: 12),
              const Center(
                child: Text(
                  'Press the device\nMake the screen light',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ScaleColors.textMuted,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (session.discoveredDevices.isNotEmpty)
                Expanded(
                  child: ListView.separated(
                    itemCount: session.discoveredDevices.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final d = session.discoveredDevices[idx];
                      return Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.monitor_weight_outlined,
                            color: ScaleColors.primary,
                          ),
                          title: Text(
                            d.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(d.electrodeType.label),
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
                              ref
                                  .read(appStateProvider.notifier)
                                  .completeOnboarding();
                            },
                            child: const Text('Pair'),
                          ),
                        ),
                      );
                    },
                  ),
                )
              else
                const Spacer(),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: () =>
                    ref.read(appStateProvider.notifier).completeOnboarding(),
                child: const Text('Continue without scale'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared Onboarding Helpers
// ---------------------------------------------------------------------------
class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.label,
    required this.value,
    required this.onTap,
    this.trailingLeading,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final Widget? trailingLeading;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            if (trailingLeading != null) ...[
              const SizedBox(width: 6),
              trailingLeading!,
            ],
            const Spacer(),
            Text(
              value,
              style: kTabularStyle.copyWith(
                color: ScaleColors.textMuted,
                fontSize: 14.5,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: ScaleColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _BulletLine extends StatelessWidget {
  const _BulletLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Icon(Icons.circle, size: 5, color: ScaleColors.textMuted),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: ScaleColors.textMuted,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _pickOption<T>(
  BuildContext context, {
  required String title,
  required List<T> options,
  required String Function(T) labelOf,
  required T current,
  required ValueChanged<T> onSelected,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.65,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final item = options[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(labelOf(item)),
                    trailing: item == current
                        ? const Icon(Icons.check, color: ScaleColors.primary)
                        : null,
                    onTap: () {
                      onSelected(item);
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showGoogleSignInSheet(
  BuildContext context, {
  required VoidCallback onSuccess,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _GoogleSignInSheet(onSuccess: onSuccess),
  );
}

Future<void> showEmailAuthSheet(
  BuildContext context, {
  required VoidCallback onSuccess,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _EmailAuthSheet(onSuccess: onSuccess),
  );
}

class _GoogleSignInSheet extends ConsumerStatefulWidget {
  const _GoogleSignInSheet({required this.onSuccess});
  final VoidCallback onSuccess;

  @override
  ConsumerState<_GoogleSignInSheet> createState() => _GoogleSignInSheetState();
}

class _GoogleSignInSheetState extends ConsumerState<_GoogleSignInSheet> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final err = ref.read(appStateProvider.notifier).signInWithGoogle(
          name: _nameCtrl.text,
          email: _emailCtrl.text,
        );
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    Navigator.pop(context);
    widget.onSuccess();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Google Sign-In',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          const Text(
            'Enter your Google account details to unlock the full Health Dashboard.',
            style: TextStyle(color: ScaleColors.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _nameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Full Name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Google Email',
              hintText: 'name@gmail.com',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(color: ScaleColors.statusHigh, fontSize: 13),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _submit,
            child: const Text('Continue with Google'),
          ),
        ],
      ),
    );
  }
}

class _EmailAuthSheet extends ConsumerStatefulWidget {
  const _EmailAuthSheet({required this.onSuccess});
  final VoidCallback onSuccess;

  @override
  ConsumerState<_EmailAuthSheet> createState() => _EmailAuthSheetState();
}

class _EmailAuthSheetState extends ConsumerState<_EmailAuthSheet> {
  bool _isRegister = true;
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final notifier = ref.read(appStateProvider.notifier);
    final err = _isRegister
        ? notifier.registerWithEmail(
            name: _nameCtrl.text,
            email: _emailCtrl.text,
            password: _passwordCtrl.text,
          )
        : notifier.loginWithEmail(
            email: _emailCtrl.text,
            password: _passwordCtrl.text,
          );
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    Navigator.pop(context);
    widget.onSuccess();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Register')),
              ButtonSegment(value: false, label: Text('Login')),
            ],
            selected: {_isRegister},
            onSelectionChanged: (set) => setState(() {
              _isRegister = set.first;
              _error = null;
            }),
          ),
          const SizedBox(height: 14),
          if (_isRegister) ...[
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Full Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email Address',
              hintText: 'you@example.com',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _passwordCtrl,
            obscureText: true,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              labelText: 'Password (min 6 characters)',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: const TextStyle(color: ScaleColors.statusHigh, fontSize: 13),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _submit,
            child: Text(_isRegister ? 'Register & Continue' : 'Log In'),
          ),
        ],
      ),
    );
  }
}

class _FeetOnScalePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;

    // Scale deck
    final deckRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, 138), width: 170, height: 84),
      const Radius.circular(18),
    );
    canvas.drawRRect(deckRect, Paint()..color = const Color(0xFFF1F5F9));
    canvas.drawRRect(
      deckRect,
      Paint()
        ..color = const Color(0xFF94A3B8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Display window
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, 162), width: 38, height: 14),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFFDBEAFE),
    );

    // Legs & feet silhouette
    final skinPaint = Paint()..color = const Color(0xFFFFF5EB);
    final outline = Paint()
      ..color = const Color(0xFF475569)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final side in [-1.0, 1.0]) {
      final footCenterX = cx + side * 34;
      final leg = Path()
        ..moveTo(footCenterX - 11, 18)
        ..lineTo(footCenterX + 11, 18)
        ..lineTo(footCenterX + 12, 118)
        ..quadraticBezierTo(footCenterX + 18, 152, footCenterX + 6, 154)
        ..quadraticBezierTo(footCenterX - 14, 154, footCenterX - 14, 128)
        ..close();
      canvas.drawPath(leg, skinPaint);
      canvas.drawPath(leg, outline);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
