import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/ble/lefu/lefu_config.dart';
import '../../features/ble/lefu/lefu_sdk_scale_driver.dart';
import '../../features/ble/scale_driver.dart';
import '../models/scale_models.dart';
import '../services/bia_calculator.dart';
import '../services/health_sync_service.dart';

class AppDataState {
  const AppDataState({
    required this.profiles,
    required this.activeProfileId,
    required this.devices,
    required this.activeDeviceId,
    required this.measurements,
    required this.foods,
    required this.mealLogs,
    required this.unit,
    required this.lengthUnit,
    required this.language,
    required this.region,
    required this.themeMode,
    required this.useSimulatorBle,
    required this.dailyCalorieGoal,
    required this.waterIntakeMl,
    required this.dailyWaterGoalMl,
    required this.targetBodyFatPercent,
    required this.healthSyncEnabled,
    required this.termsAccepted,
    required this.onboardingCompleted,
    required this.isGuestMode,
    required this.isLoggedIn,
    required this.accountEmail,
    required this.authMethod,
    required this.registeredAccounts,
  });

  final List<UserProfile> profiles;
  final String activeProfileId;
  final List<ScaleDevice> devices;
  final String activeDeviceId;
  final List<BodyMeasurement> measurements;
  final List<FoodItem> foods;
  final List<MealLogEntry> mealLogs;
  final WeightUnit unit;
  final LengthUnit lengthUnit;
  final String language;
  final String region;
  final ThemeMode themeMode;
  final bool useSimulatorBle;
  final int dailyCalorieGoal;
  final int waterIntakeMl;
  final int dailyWaterGoalMl;
  final double targetBodyFatPercent;
  final bool healthSyncEnabled;
  final bool termsAccepted;
  final bool onboardingCompleted;
  final bool isGuestMode;
  final bool isLoggedIn;
  final String accountEmail;
  final AuthMethod authMethod;
  final List<RegisteredAccount> registeredAccounts;

  /// Full IF LOGS IN UI dashboard unlocks ONLY after registering or signing in.
  bool get hasLoggedInDashboard => isLoggedIn && !isGuestMode;

  UserProfile get activeProfile => profiles.firstWhere(
        (p) => p.id == activeProfileId,
        orElse: () => profiles.first,
      );

  ScaleDevice? get activeDevice {
    if (devices.isEmpty) return null;
    return devices.firstWhere(
      (d) => d.id == activeDeviceId,
      orElse: () => devices.first,
    );
  }

  List<BodyMeasurement> get activeMeasurements {
    final list =
        measurements.where((m) => m.profileId == activeProfile.id).toList();
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  BodyMeasurement? get latestMeasurement =>
      activeMeasurements.isEmpty ? null : activeMeasurements.first;

  List<MealLogEntry> get todayMeals {
    final now = DateTime.now();
    return mealLogs.where((e) {
      return e.profileId == activeProfile.id &&
          e.timestamp.year == now.year &&
          e.timestamp.month == now.month &&
          e.timestamp.day == now.day;
    }).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  AppDataState copyWith({
    List<UserProfile>? profiles,
    String? activeProfileId,
    List<ScaleDevice>? devices,
    String? activeDeviceId,
    List<BodyMeasurement>? measurements,
    List<FoodItem>? foods,
    List<MealLogEntry>? mealLogs,
    WeightUnit? unit,
    LengthUnit? lengthUnit,
    String? language,
    String? region,
    ThemeMode? themeMode,
    bool? useSimulatorBle,
    int? dailyCalorieGoal,
    int? waterIntakeMl,
    int? dailyWaterGoalMl,
    double? targetBodyFatPercent,
    bool? healthSyncEnabled,
    bool? termsAccepted,
    bool? onboardingCompleted,
    bool? isGuestMode,
    bool? isLoggedIn,
    String? accountEmail,
    AuthMethod? authMethod,
    List<RegisteredAccount>? registeredAccounts,
  }) {
    return AppDataState(
      profiles: profiles ?? this.profiles,
      activeProfileId: activeProfileId ?? this.activeProfileId,
      devices: devices ?? this.devices,
      activeDeviceId: activeDeviceId ?? this.activeDeviceId,
      measurements: measurements ?? this.measurements,
      foods: foods ?? this.foods,
      mealLogs: mealLogs ?? this.mealLogs,
      unit: unit ?? this.unit,
      lengthUnit: lengthUnit ?? this.lengthUnit,
      language: language ?? this.language,
      region: region ?? this.region,
      themeMode: themeMode ?? this.themeMode,
      useSimulatorBle: useSimulatorBle ?? this.useSimulatorBle,
      dailyCalorieGoal: dailyCalorieGoal ?? this.dailyCalorieGoal,
      waterIntakeMl: waterIntakeMl ?? this.waterIntakeMl,
      dailyWaterGoalMl: dailyWaterGoalMl ?? this.dailyWaterGoalMl,
      targetBodyFatPercent: targetBodyFatPercent ?? this.targetBodyFatPercent,
      healthSyncEnabled: healthSyncEnabled ?? this.healthSyncEnabled,
      termsAccepted: termsAccepted ?? this.termsAccepted,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      isGuestMode: isGuestMode ?? this.isGuestMode,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      accountEmail: accountEmail ?? this.accountEmail,
      authMethod: authMethod ?? this.authMethod,
      registeredAccounts: registeredAccounts ?? this.registeredAccounts,
    );
  }
}

final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

final appStateProvider =
    NotifierProvider<AppStateNotifier, AppDataState>(AppStateNotifier.new);

class AppStateNotifier extends Notifier<AppDataState> {
  static const _storageKey = 'scale_app_state_v2';

  @override
  AppDataState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    if (prefs != null) {
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        try {
          return _decodeState(raw);
        } catch (_) {}
      }
    }
    return _createCleanInitialState();
  }

  Future<void> _persist() async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs == null) return;
    await prefs.setString(_storageKey, _encodeState(state));
  }

  // -------------------------------------------------------------------------
  // Authentication (Google / Email / Guest)
  // -------------------------------------------------------------------------

  String? registerWithEmail({
    required String name,
    required String email,
    required String password,
  }) {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim();
    if (cleanName.isEmpty) return 'Please enter your name.';
    if (!cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      return 'Please enter a valid email address.';
    }
    if (password.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    final exists = state.registeredAccounts.any(
      (a) => a.email.toLowerCase() == cleanEmail,
    );
    if (exists) {
      return 'An account with this email already exists. Please log in.';
    }

    final account = RegisteredAccount(
      email: cleanEmail,
      name: cleanName,
      password: password,
      authMethod: AuthMethod.email,
    );
    final updatedPrimary = state.activeProfile.copyWith(name: cleanName);
    state = state.copyWith(
      registeredAccounts: [...state.registeredAccounts, account],
      profiles: [
        for (final p in state.profiles)
          if (p.id == updatedPrimary.id) updatedPrimary else p,
      ],
      isLoggedIn: true,
      isGuestMode: false,
      accountEmail: cleanEmail,
      authMethod: AuthMethod.email,
    );
    _persist();
    return null;
  }

  String? loginWithEmail({
    required String email,
    required String password,
  }) {
    final cleanEmail = email.trim().toLowerCase();
    final idx = state.registeredAccounts.indexWhere(
      (a) => a.email.toLowerCase() == cleanEmail && a.authMethod == AuthMethod.email,
    );
    if (idx == -1) {
      return 'No registered account found for this email.';
    }
    final account = state.registeredAccounts[idx];
    if (account.password != password) {
      return 'Incorrect password.';
    }

    final updatedPrimary = state.activeProfile.copyWith(name: account.name);
    state = state.copyWith(
      profiles: [
        for (final p in state.profiles)
          if (p.id == updatedPrimary.id) updatedPrimary else p,
      ],
      isLoggedIn: true,
      isGuestMode: false,
      accountEmail: account.email,
      authMethod: AuthMethod.email,
    );
    _persist();
    return null;
  }

  String? signInWithGoogle({
    required String name,
    required String email,
  }) {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim().isEmpty
        ? cleanEmail.split('@').first
        : name.trim();
    if (!cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      return 'Please enter a valid Google email address.';
    }
    final existingIdx = state.registeredAccounts.indexWhere(
      (a) => a.email.toLowerCase() == cleanEmail,
    );
    final updatedAccounts = [...state.registeredAccounts];
    if (existingIdx == -1) {
      updatedAccounts.add(
        RegisteredAccount(
          email: cleanEmail,
          name: cleanName,
          password: '',
          authMethod: AuthMethod.google,
        ),
      );
    }

    final updatedPrimary = state.activeProfile.copyWith(name: cleanName);
    state = state.copyWith(
      registeredAccounts: updatedAccounts,
      profiles: [
        for (final p in state.profiles)
          if (p.id == updatedPrimary.id) updatedPrimary else p,
      ],
      isLoggedIn: true,
      isGuestMode: false,
      accountEmail: cleanEmail,
      authMethod: AuthMethod.google,
    );
    _persist();
    return null;
  }

  void enterGuestMode() {
    state = state.copyWith(
      isGuestMode: true,
      isLoggedIn: false,
      accountEmail: '',
      authMethod: AuthMethod.none,
    );
    _persist();
  }

  void signOut() {
    state = state.copyWith(
      isLoggedIn: false,
      isGuestMode: false,
      onboardingCompleted: false,
      accountEmail: '',
      authMethod: AuthMethod.none,
    );
    _persist();
  }

  // -------------------------------------------------------------------------
  // Profiles & Measurements
  // -------------------------------------------------------------------------

  void switchProfile(String profileId) {
    state = state.copyWith(activeProfileId: profileId);
    _persist();
  }

  void addProfile(UserProfile profile) {
    state = state.copyWith(
      profiles: [...state.profiles, profile],
      activeProfileId: profile.id,
    );
    _persist();
  }

  void updateProfile(UserProfile updated) {
    final updatedAccounts = updated.isPrimary && state.accountEmail.isNotEmpty
        ? [
            for (final acc in state.registeredAccounts)
              if (acc.email.toLowerCase() == state.accountEmail.toLowerCase())
                RegisteredAccount(
                  email: acc.email,
                  name: updated.name,
                  password: acc.password,
                  authMethod: acc.authMethod,
                )
              else
                acc,
          ]
        : state.registeredAccounts;
    state = state.copyWith(
      profiles: [
        for (final p in state.profiles)
          if (p.id == updated.id) updated else p,
      ],
      registeredAccounts: updatedAccounts,
    );
    _persist();
    if (state.healthSyncEnabled &&
        HealthSyncService.canSyncProfile(
          profile: updated,
          isGuestMode: state.isGuestMode,
        )) {
      unawaited(HealthSyncService.pushHeightCm(updated.heightCm));
    }
  }

  void addMeasurement(BodyMeasurement measurement) {
    state = state.copyWith(measurements: [measurement, ...state.measurements]);
    _persist();
    if (state.healthSyncEnabled &&
        HealthSyncService.canSyncProfile(
          profile: state.activeProfile,
          isGuestMode: state.isGuestMode,
        )) {
      unawaited(HealthSyncService.pushMeasurement(measurement));
    }
  }

  void setTargetWeightKg(double kg) {
    final updated = state.activeProfile.copyWith(targetWeightKg: kg);
    updateProfile(updated);
  }

  void setTargetBodyFatPercent(double pct) {
    state = state.copyWith(targetBodyFatPercent: pct.clamp(5.0, 55.0));
    _persist();
  }

  // -------------------------------------------------------------------------
  // Settings & Onboarding
  // -------------------------------------------------------------------------

  void setUnit(WeightUnit unit) {
    state = state.copyWith(unit: unit);
    _persist();
  }

  void setLengthUnit(LengthUnit lengthUnit) {
    state = state.copyWith(lengthUnit: lengthUnit);
    _persist();
  }

  void setLanguage(String language) {
    state = state.copyWith(language: language);
    _persist();
  }

  void setRegion(String region) {
    state = state.copyWith(region: region);
    _persist();
  }

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
    _persist();
  }

  void acceptTerms() {
    state = state.copyWith(termsAccepted: true);
    _persist();
  }

  void setGuestMode(bool guest) {
    state = state.copyWith(
      isGuestMode: guest,
      isLoggedIn: guest ? false : state.isLoggedIn,
    );
    _persist();
  }

  void completeOnboarding() {
    state = state.copyWith(termsAccepted: true, onboardingCompleted: true);
    _persist();
  }

  void resetOnboarding() {
    state = state.copyWith(onboardingCompleted: false);
    _persist();
  }

  void toggleThemeMode() {
    state = state.copyWith(
      themeMode:
          state.themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
    _persist();
  }

  void setUseSimulatorBle(bool value) {
    state = state.copyWith(useSimulatorBle: value);
    _persist();
  }

  // -------------------------------------------------------------------------
  // Health Connect / Apple HealthKit
  // -------------------------------------------------------------------------

  Future<HealthSyncResult> toggleHealthSync(bool enable) async {
    if (!enable) {
      state = state.copyWith(healthSyncEnabled: false);
      await _persist();
      return const HealthSyncResult(ok: true, message: 'Health sync disabled.');
    }
    final res = await HealthSyncService.requestPermission();
    state = state.copyWith(healthSyncEnabled: res.ok);
    await _persist();
    return res;
  }

  Future<HealthSyncResult> syncLatestToHealth() async {
    if (!HealthSyncService.canSyncProfile(
      profile: state.activeProfile,
      isGuestMode: state.isGuestMode,
    )) {
      return const HealthSyncResult(
        ok: false,
        message: 'Only the primary signed-in profile syncs with system health.',
      );
    }
    final latest = state.latestMeasurement;
    if (latest == null) {
      return const HealthSyncResult(
        ok: false,
        message: 'No measurements to sync.',
      );
    }
    return HealthSyncService.pushMeasurement(latest);
  }

  Future<HealthSyncResult> importFromHealth() async {
    if (!HealthSyncService.canSyncProfile(
      profile: state.activeProfile,
      isGuestMode: state.isGuestMode,
    )) {
      return const HealthSyncResult(
        ok: false,
        message: 'Only the primary signed-in profile imports from system health.',
      );
    }
    final samples = await HealthSyncService.pullRecentWeights();
    final fresh = HealthSyncService.deduplicateWeightSamples(
      samples,
      state.activeMeasurements,
    );
    if (fresh.isEmpty) {
      return HealthSyncResult(
        ok: true,
        message: 'No new weights found in ${HealthSyncService.platformServiceName}.',
      );
    }
    final imported = [
      for (var i = 0; i < fresh.length; i++)
        BiaCalculator.compute(
          id: 'health_${fresh[i].timestamp.millisecondsSinceEpoch}_$i',
          profile: state.activeProfile,
          weightKg: fresh[i].weightKg,
          timestamp: fresh[i].timestamp,
          deviceName: fresh[i].sourceName ?? 'System Health',
          includeSegmental: false,
        ),
    ];
    state = state.copyWith(measurements: [...imported, ...state.measurements]);
    await _persist();
    return HealthSyncResult(
      ok: true,
      message: 'Imported ${imported.length} measurement(s).',
    );
  }

  // -------------------------------------------------------------------------
  // Devices & Diet / Water
  // -------------------------------------------------------------------------

  void selectDevice(String deviceId) {
    state = state.copyWith(activeDeviceId: deviceId);
    _persist();
  }

  void addDevice(ScaleDevice device) {
    final exists = state.devices.any((d) => d.id == device.id);
    state = state.copyWith(
      devices: exists ? state.devices : [...state.devices, device],
      activeDeviceId: device.id,
    );
    _persist();
  }

  void toggleVoiceBroadcast(String deviceId, bool enabled) {
    state = state.copyWith(
      devices: [
        for (final d in state.devices)
          if (d.id == deviceId) d.copyWith(voiceBroadcastEnabled: enabled) else d,
      ],
    );
    _persist();
  }

  void removeDevice(String deviceId) {
    final remaining = state.devices.where((d) => d.id != deviceId).toList();
    state = state.copyWith(
      devices: remaining,
      activeDeviceId: remaining.isEmpty ? '' : remaining.first.id,
    );
    _persist();
  }

  void addWaterMl(int deltaMl) {
    state = state.copyWith(
      waterIntakeMl: (state.waterIntakeMl + deltaMl).clamp(0, 10000),
    );
    _persist();
  }

  void setDailyWaterGoalMl(int goalMl) {
    state = state.copyWith(dailyWaterGoalMl: goalMl.clamp(500, 6000));
    _persist();
  }

  void setDailyCalorieGoal(int goal) {
    state = state.copyWith(dailyCalorieGoal: goal.clamp(800, 6000));
    _persist();
  }

  void toggleFavoriteFood(String foodId) {
    state = state.copyWith(
      foods: [
        for (final f in state.foods)
          if (f.id == foodId) f.copyWith(isFavorite: !f.isFavorite) else f,
      ],
    );
    _persist();
  }

  void addCustomFood(FoodItem food) {
    state = state.copyWith(foods: [food, ...state.foods]);
    _persist();
  }

  void logMeal({
    required FoodItem food,
    required double grams,
    required MealType mealType,
  }) {
    final ratio = grams / 100.0;
    final entry = MealLogEntry(
      id: 'meal_${DateTime.now().millisecondsSinceEpoch}',
      profileId: state.activeProfile.id,
      foodId: food.id,
      foodName: food.name,
      grams: grams,
      calories: food.caloriesPer100g * ratio,
      proteinG: food.proteinPer100g * ratio,
      fatG: food.fatPer100g * ratio,
      carbsG: food.carbsPer100g * ratio,
      mealType: mealType,
      timestamp: DateTime.now(),
    );
    state = state.copyWith(mealLogs: [entry, ...state.mealLogs]);
    _persist();
    if (state.healthSyncEnabled &&
        HealthSyncService.canSyncProfile(
          profile: state.activeProfile,
          isGuestMode: state.isGuestMode,
        )) {
      unawaited(HealthSyncService.pushMeal(entry));
    }
  }

  void deleteMealLog(String mealId) {
    state = state.copyWith(
      mealLogs: state.mealLogs.where((m) => m.id != mealId).toList(),
    );
    _persist();
  }

  // -------------------------------------------------------------------------
  // Serialization (zero hardcoded user history/devices)
  // -------------------------------------------------------------------------

  static String _encodeState(AppDataState s) => jsonEncode({
        'profiles': s.profiles.map((p) => p.toJson()).toList(),
        'activeProfileId': s.activeProfileId,
        'devices': s.devices.map((d) => d.toJson()).toList(),
        'activeDeviceId': s.activeDeviceId,
        'measurements': s.measurements.map((m) => m.toJson()).toList(),
        'foods': s.foods.map((f) => f.toJson()).toList(),
        'mealLogs': s.mealLogs.map((m) => m.toJson()).toList(),
        'unit': s.unit.name,
        'lengthUnit': s.lengthUnit.name,
        'language': s.language,
        'region': s.region,
        'themeMode': s.themeMode.name,
        'useSimulatorBle': s.useSimulatorBle,
        'dailyCalorieGoal': s.dailyCalorieGoal,
        'waterIntakeMl': s.waterIntakeMl,
        'dailyWaterGoalMl': s.dailyWaterGoalMl,
        'targetBodyFatPercent': s.targetBodyFatPercent,
        'healthSyncEnabled': s.healthSyncEnabled,
        'termsAccepted': s.termsAccepted,
        'onboardingCompleted': s.onboardingCompleted,
        'isGuestMode': s.isGuestMode,
        'isLoggedIn': s.isLoggedIn,
        'accountEmail': s.accountEmail,
        'authMethod': s.authMethod.name,
        'registeredAccounts':
            s.registeredAccounts.map((a) => a.toJson()).toList(),
      });

  static AppDataState _decodeState(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final profilesList = (json['profiles'] as List<dynamic>)
        .map((e) => UserProfile.fromJson(e as Map<String, dynamic>))
        .toList();
    return AppDataState(
      profiles: profilesList.isNotEmpty
          ? profilesList
          : [_defaultPrimaryProfile()],
      activeProfileId: json['activeProfileId'] as String,
      devices: (json['devices'] as List<dynamic>)
          .map((e) => ScaleDevice.fromJson(e as Map<String, dynamic>))
          .toList(),
      activeDeviceId: (json['activeDeviceId'] as String?) ?? '',
      measurements: (json['measurements'] as List<dynamic>)
          .map((e) => BodyMeasurement.fromJson(e as Map<String, dynamic>))
          .toList(),
      foods: (json['foods'] as List<dynamic>)
          .map((e) => FoodItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      mealLogs: (json['mealLogs'] as List<dynamic>)
          .map((e) => MealLogEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      unit: WeightUnit.values.byName(json['unit'] as String),
      lengthUnit: LengthUnit.values.byName(
        (json['lengthUnit'] as String?) ?? LengthUnit.cm.name,
      ),
      language: (json['language'] as String?) ?? 'English',
      region: (json['region'] as String?) ?? 'United Kingdom',
      themeMode: ThemeMode.values.byName(json['themeMode'] as String),
      useSimulatorBle: (json['useSimulatorBle'] as bool?) ?? true,
      dailyCalorieGoal: (json['dailyCalorieGoal'] as num?)?.toInt() ?? 1500,
      waterIntakeMl: (json['waterIntakeMl'] as num?)?.toInt() ?? 0,
      dailyWaterGoalMl: (json['dailyWaterGoalMl'] as num?)?.toInt() ?? 2000,
      targetBodyFatPercent:
          (json['targetBodyFatPercent'] as num?)?.toDouble() ?? 20.0,
      healthSyncEnabled: (json['healthSyncEnabled'] as bool?) ?? false,
      termsAccepted: (json['termsAccepted'] as bool?) ?? false,
      onboardingCompleted: (json['onboardingCompleted'] as bool?) ?? false,
      isGuestMode: (json['isGuestMode'] as bool?) ?? false,
      isLoggedIn: (json['isLoggedIn'] as bool?) ?? false,
      accountEmail: (json['accountEmail'] as String?) ?? '',
      authMethod: AuthMethod.values.byName(
        (json['authMethod'] as String?) ?? AuthMethod.none.name,
      ),
      registeredAccounts: _withDefaultTestAccount(
        ((json['registeredAccounts'] as List<dynamic>?) ?? [])
            .map((e) => RegisteredAccount.fromJson(e as Map<String, dynamic>))
            .toList(),
      ),
    );
  }

  static const RegisteredAccount defaultTestAccount = RegisteredAccount(
    email: 'test@uniquehealth.app',
    name: 'Test User',
    password: 'Test@12345',
    authMethod: AuthMethod.email,
  );

  static List<RegisteredAccount> _withDefaultTestAccount(
    List<RegisteredAccount> list,
  ) {
    final hasDefault = list.any(
      (a) => a.email.toLowerCase() == defaultTestAccount.email,
    );
    return hasDefault ? list : [defaultTestAccount, ...list];
  }

  static UserProfile _defaultPrimaryProfile() => const UserProfile(
        id: 'p_primary',
        name: 'User',
        sex: BiologicalSex.female,
        age: 25,
        heightCm: 168.0,
        targetWeightKg: 60.0,
        mode: ProfileMode.standard,
        isPrimary: true,
      );

  static AppDataState _createCleanInitialState() {
    final primaryProfile = _defaultPrimaryProfile();

    // Standard nutritional lookup database per 100g (user mealLogs & history start empty).
    const foods = [
      FoodItem(
        id: 'f_milk',
        name: 'Whole Milk',
        caloriesPer100g: 65,
        proteinPer100g: 3.3,
        fatPer100g: 3.6,
        carbsPer100g: 4.9,
        category: 'Dairy',
      ),
      FoodItem(
        id: 'f_chicken',
        name: 'Grilled Chicken Breast',
        caloriesPer100g: 165,
        proteinPer100g: 31.0,
        fatPer100g: 3.6,
        carbsPer100g: 0.0,
        category: 'Protein',
      ),
      FoodItem(
        id: 'f_oats',
        name: 'Rolled Oats',
        caloriesPer100g: 379,
        proteinPer100g: 13.2,
        fatPer100g: 6.5,
        carbsPer100g: 67.7,
        category: 'Grains',
      ),
      FoodItem(
        id: 'f_eggs',
        name: 'Boiled Eggs',
        caloriesPer100g: 155,
        proteinPer100g: 12.6,
        fatPer100g: 10.6,
        carbsPer100g: 1.1,
        category: 'Protein',
      ),
      FoodItem(
        id: 'f_salmon',
        name: 'Atlantic Salmon',
        caloriesPer100g: 208,
        proteinPer100g: 20.4,
        fatPer100g: 13.4,
        carbsPer100g: 0.0,
        category: 'Protein',
      ),
      FoodItem(
        id: 'f_rice',
        name: 'Steamed White Rice',
        caloriesPer100g: 130,
        proteinPer100g: 2.7,
        fatPer100g: 0.3,
        carbsPer100g: 28.2,
        category: 'Grains',
      ),
      FoodItem(
        id: 'f_banana',
        name: 'Banana',
        caloriesPer100g: 89,
        proteinPer100g: 1.1,
        fatPer100g: 0.3,
        carbsPer100g: 22.8,
        category: 'Fruit',
      ),
      FoodItem(
        id: 'f_yogurt',
        name: 'Greek Yogurt (Plain)',
        caloriesPer100g: 59,
        proteinPer100g: 10.2,
        fatPer100g: 0.4,
        carbsPer100g: 3.6,
        category: 'Dairy',
      ),
    ];

    return AppDataState(
      profiles: [primaryProfile],
      activeProfileId: primaryProfile.id,
      devices: const [],
      activeDeviceId: '',
      measurements: const [],
      foods: foods,
      mealLogs: const [],
      unit: WeightUnit.kg,
      lengthUnit: LengthUnit.cm,
      language: 'English',
      region: 'United Kingdom',
      themeMode: ThemeMode.system,
      useSimulatorBle: true,
      dailyCalorieGoal: 1500,
      waterIntakeMl: 0,
      dailyWaterGoalMl: 2000,
      targetBodyFatPercent: 20.0,
      healthSyncEnabled: false,
      termsAccepted: false,
      onboardingCompleted: false,
      isGuestMode: false,
      isLoggedIn: false,
      accountEmail: '',
      authMethod: AuthMethod.none,
      registeredAccounts: const [defaultTestAccount],
    );
  }
}

final scaleSessionProvider =
    NotifierProvider<ScaleSessionNotifier, ScaleSessionSnapshot>(
  ScaleSessionNotifier.new,
);

class ScaleSessionNotifier extends Notifier<ScaleSessionSnapshot> {
  ScaleDriver? _driver;
  StreamSubscription<ScaleSessionSnapshot>? _sub;
  bool? _lastUseSimulator;

  @override
  ScaleSessionSnapshot build() {
    final useSim = ref.watch(appStateProvider.select((s) => s.useSimulatorBle));
    if (_driver == null || _lastUseSimulator != useSim) {
      _sub?.cancel();
      _driver?.dispose();
      _lastUseSimulator = useSim;
      _driver = useSim
          ? MockScaleDriver()
          : LefuConfig.sdkReady
              ? LefuSdkScaleDriver()
              : UniversalBleScaleDriver();
      _sub = _driver!.sessionStream.listen((snapshot) {
        state = snapshot;
        if (snapshot.phase == ScaleSessionPhase.completed &&
            snapshot.completedMeasurement != null) {
          ref
              .read(appStateProvider.notifier)
              .addMeasurement(snapshot.completedMeasurement!);
        }
      });
    }

    ref.onDispose(() {
      _sub?.cancel();
      _driver?.dispose();
    });

    return const ScaleSessionSnapshot();
  }

  Future<void> scanForScales() => _driver!.scanForScales();

  Future<void> stopScan() => _driver!.stopScan();

  Future<void> startWeighIn({ScaleDevice? overrideDevice}) {
    final appState = ref.read(appStateProvider);
    final targetDevice = overrideDevice ??
        appState.activeDevice ??
        ScaleDevice(
          id: 'quick_scale',
          name: appState.useSimulatorBle
              ? 'Simulated Smart Scale'
              : 'Bluetooth Smart Scale',
          modelName: 'Scale',
          macAddress: '',
          electrodeType: ScaleElectrodeType.eightElectrode,
          protocolType: appState.useSimulatorBle
              ? ScaleProtocolType.mock
              : ScaleProtocolType.lefuFfb0,
        );
    return _driver!.startWeighIn(
      device: targetDevice,
      profile: appState.activeProfile,
      unit: appState.unit,
    );
  }

  Future<void> cancelWeighIn() => _driver!.cancelWeighIn();

  void resetSession() => state = const ScaleSessionSnapshot();
}
