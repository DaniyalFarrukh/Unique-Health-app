import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/state/app_state.dart';
import 'core/theme/app_theme.dart';
import 'features/ble/weigh_in_sheet.dart';
import 'features/diet/diet_screen.dart';
import 'features/home/home_screen.dart';
import 'features/more/more_screen.dart';
import 'features/onboarding/onboarding_flow.dart';
import 'features/trends/trends_screen.dart';

class ScaleApp extends ConsumerWidget {
  const ScaleApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(appStateProvider.select((s) => s.themeMode));
    final ready = ref.watch(
      appStateProvider.select((s) => s.termsAccepted && s.onboardingCompleted),
    );
    final hasLoggedInDashboard = ref.watch(
      appStateProvider.select((s) => s.hasLoggedInDashboard),
    );
    return MaterialApp(
      title: 'Unique Health',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: !ready
          ? const OnboardingFlow()
          : (hasLoggedInDashboard
              ? const MainShell()
              : const GuestDashboardShell()),
    );
  }
}

/// Visitor-only workspace shown when entering via Guest Mode without registering
/// or logging in. Full IF LOGS IN UI dashboard stays gated behind login.
class GuestDashboardShell extends ConsumerWidget {
  const GuestDashboardShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final unit = state.unit;
    final latest = state.latestMeasurement;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Visitor Mode'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.tune_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const GeneralSettingsScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Quick Weigh-In',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      latest == null ? '--' : unit.format(latest.weightKg),
                      style: kTabularStyle.copyWith(
                        fontSize: 34,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (latest != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'BMI ${latest.bmi.toStringAsFixed(1)} • Body Fat ${latest.bodyFatPercent.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          color: ScaleColors.textMuted,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => showWeighInSheet(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Start Visitor Weigh-In'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.lock_outline, color: ScaleColors.primary),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Full Health Dashboard Locked in Guest Mode',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Sign in with Google or register with Email to access Body Composition Analytics, Trends, Diet & Water Intake, Member Archives, and PDF Sharing.',
                      style: TextStyle(
                        color: ScaleColors.textMuted,
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => showEmailAuthSheet(
                        context,
                        onSuccess: () => ref
                            .read(appStateProvider.notifier)
                            .completeOnboarding(),
                      ),
                      child: const Text('Email login/registration'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                      ),
                      onPressed: () => showGoogleSignInSheet(
                        context,
                        onSuccess: () => ref
                            .read(appStateProvider.notifier)
                            .completeOnboarding(),
                      ),
                      child: const Text('Google Sign-In'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final screens = [
      const HomeScreen(),
      const TrendsScreen(),
      const DietScreen(),
      MoreScreen(onJumpToDiet: () => setState(() => _tabIndex = 2)),
    ];
    final hairline = Theme.of(context).brightness == Brightness.dark
        ? ScaleColors.hairlineDark
        : ScaleColors.hairlineLight;

    return Scaffold(
      body: IndexedStack(index: _tabIndex, children: screens),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            border: Border(top: BorderSide(color: hairline)),
          ),
          child: Row(
            children: [
              _NavItem(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: 'Home',
                selected: _tabIndex == 0,
                onTap: () => setState(() => _tabIndex = 0),
              ),
              _NavItem(
                icon: Icons.show_chart_outlined,
                selectedIcon: Icons.show_chart_rounded,
                label: 'Trend',
                selected: _tabIndex == 1,
                onTap: () => setState(() => _tabIndex = 1),
              ),
              Expanded(
                child: Center(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => showWeighInSheet(context),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: ScaleColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add, color: Colors.white, size: 24),
                    ),
                  ),
                ),
              ),
              _NavItem(
                icon: Icons.restaurant_menu_outlined,
                selectedIcon: Icons.restaurant_menu_rounded,
                label: 'Diet',
                selected: _tabIndex == 2,
                onTap: () => setState(() => _tabIndex = 2),
              ),
              _NavItem(
                icon: Icons.grid_view_outlined,
                selectedIcon: Icons.grid_view_rounded,
                label: 'More',
                selected: _tabIndex == 3,
                onTap: () => setState(() => _tabIndex = 3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? ScaleColors.primary : ScaleColors.textMuted;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? selectedIcon : icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
