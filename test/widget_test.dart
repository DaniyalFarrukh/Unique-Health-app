import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:scale/app.dart';
import 'package:scale/core/models/scale_models.dart';
import 'package:scale/core/services/bia_calculator.dart';
import 'package:scale/core/services/health_sync_service.dart';
import 'package:scale/core/services/report_pdf_builder.dart';
import 'package:scale/core/state/app_state.dart';
import 'package:scale/core/widgets/health_widgets.dart';
import 'package:scale/features/ble/ble_protocol.dart';
import 'package:scale/features/ble/scale_driver.dart';

void main() {
  group('BiaCalculator', () {
    const profile = UserProfile(
      id: 'u1',
      name: 'Alex',
      sex: BiologicalSex.female,
      age: 27,
      heightCm: 162,
      targetWeightKg: 52,
    );

    test('computes full 8-electrode metrics and segmental data', () {
      final result = BiaCalculator.compute(
        id: 'm1',
        profile: profile,
        weightKg: 52.0,
        timestamp: DateTime(2026, 11, 27),
        impedanceOhm: 510,
        heartRateBpm: 70,
        includeSegmental: true,
      );

      expect(result.weightKg, 52.0);
      expect(result.bmi, closeTo(19.8, 0.2));
      expect(result.bodyFatPercent, greaterThan(10));
      expect(result.bodyScore, inInclusiveRange(45, 99));
      expect(result.segmental, isNotNull);
      expect(result.segmental!.trunkMuscleKg, greaterThan(5));

      final insights =
          BiaCalculator.buildInsights(result, profile, WeightUnit.kg);
      expect(insights.length, greaterThanOrEqualTo(10));
    });

    test('pregnancy mode omits BIA fat judgment and segmental current', () {
      final pregProfile = profile.copyWith(mode: ProfileMode.pregnancy);
      final result = BiaCalculator.compute(
        id: 'm2',
        profile: pregProfile,
        weightKg: 60.0,
        timestamp: DateTime(2026, 11, 27),
      );

      expect(result.isPregnancySafe, isTrue);
      expect(result.bodyFatPercent, 0.0);
      expect(result.segmental, isNull);

      final insights =
          BiaCalculator.buildInsights(result, pregProfile, WeightUnit.kg);
      expect(insights.map((i) => i.keyId), ['weight', 'bmi']);
    });

    test('handles light and baby manual weights without clamp errors', () {
      const babyProfile = UserProfile(
        id: 'baby',
        name: 'Baby',
        sex: BiologicalSex.other,
        age: 1,
        heightCm: 65,
        targetWeightKg: 8,
        mode: ProfileMode.babyOrPet,
      );
      final m = BiaCalculator.compute(
        id: 'm_baby',
        profile: babyProfile,
        weightKg: 1.5,
        timestamp: DateTime(2026, 11, 28),
        includeSegmental: false,
      );
      expect(m.weightKg, 1.5);
      expect(m.bmi, greaterThan(0));
      expect(m.proteinMassKg, greaterThanOrEqualTo(0));
      expect(m.skeletalMuscleMassKg, greaterThanOrEqualTo(0));
    });

    test('supports BiologicalSex.other and avatarBase64 serialization', () {
      final otherProfile = profile.copyWith(
        sex: BiologicalSex.other,
        avatarBase64: 'AQID',
      );
      final restored = UserProfile.fromJson(otherProfile.toJson());
      expect(restored.sex, BiologicalSex.other);
      expect(restored.avatarBytes, [1, 2, 3]);

      final m = BiaCalculator.compute(
        id: 'm_other',
        profile: restored,
        weightKg: 60.0,
        timestamp: DateTime(2026, 11, 28),
      );
      expect(m.bodyFatPercent, greaterThan(10));
      expect(m.bmrKcal, greaterThan(1000));
    });
  });

  group('Ffb0FrameCodec', () {
    test('builds and parses valid 0xFFB0 frame and rejects corrupted checksum',
        () {
      final frame = Ffb0FrameCodec.buildFrame(
        seq: 3,
        part: 1,
        type: 0x02,
        payload: [0x14, 0x7A, 0x01, 0xFE],
      );

      final parsed = Ffb0FrameCodec.tryParseFrame(frame);
      expect(parsed, isNotNull);
      expect(parsed!.seq, 3);
      expect(parsed.part, 1);
      expect(parsed.type, 0x02);
      expect(parsed.payload, [0x14, 0x7A, 0x01, 0xFE]);

      final corrupted = Uint8List.fromList(frame)..last ^= 0xFF;
      expect(Ffb0FrameCodec.tryParseFrame(corrupted), isNull);
    });

    test('parses Bluetooth SIG 0x2A9D weight in kg', () {
      // 52.00 kg at 0.005 kg resolution -> raw = 10400 (0x28A0)
      final bytes = Uint8List.fromList([0x00, 0xA0, 0x28]);
      final kg = Ffb0FrameCodec.tryParseSigWeightKg(bytes);
      expect(kg, closeTo(52.0, 0.01));
    });

    test('parses Bluetooth SIG 0x2A9C body composition and passive ad weight',
        () {
      // Flags 0x0400 (Weight present, SI units), body fat 23.5% (235 = 0x00EB),
      // weight 52.00 kg (10400 = 0x28A0)
      final bcBytes = Uint8List.fromList([0x00, 0x04, 0xEB, 0x00, 0xA0, 0x28]);
      final sample = Ffb0FrameCodec.tryParseSigBodyComposition(bcBytes);
      expect(sample, isNotNull);
      expect(sample!.bodyFatPercent, closeTo(23.5, 0.05));
      expect(sample.weightKg, closeTo(52.0, 0.01));

      // Passive big-endian weight: 64.25 kg -> 6425 (0x1919)
      final adWeight =
          Ffb0FrameCodec.tryParsePassiveAdWeightKg(Uint8List.fromList([0x19, 0x19]));
      expect(adWeight, closeTo(64.25, 0.01));
    });
  });

  group('MockScaleDriver', () {
    test('emits full weigh-in lifecycle ending in completed measurement',
        () async {
      final driver = MockScaleDriver(
        stepDuration: const Duration(milliseconds: 5),
      );
      addTearDown(driver.dispose);

      const device = ScaleDevice(
        id: 'CF625_PRO_G',
        name: 'Scale Pro',
        modelName: 'CF625_PRO_G',
        macAddress: 'CF:E9:08:22:0D:01',
        electrodeType: ScaleElectrodeType.eightElectrode,
        protocolType: ScaleProtocolType.mock,
      );
      const profile = UserProfile(
        id: 'u1',
        name: 'Alex',
        sex: BiologicalSex.female,
        age: 27,
        heightCm: 162,
        targetWeightKg: 52,
      );

      final phases = <ScaleSessionPhase>[];
      final sub = driver.sessionStream.listen((s) => phases.add(s.phase));

      await driver.startWeighIn(
        device: device,
        profile: profile,
        unit: WeightUnit.kg,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();

      expect(phases, contains(ScaleSessionPhase.connecting));
      expect(phases, contains(ScaleSessionPhase.measuringWeight));
      expect(phases, contains(ScaleSessionPhase.measuringImpedance));
      expect(phases.last, ScaleSessionPhase.completed);
    });
  });

  group('HealthSyncService', () {
    test('enforces primary non-guest guard and deduplicates external weights',
        () {
      const primary = UserProfile(
        id: 'p1',
        name: 'Alex',
        sex: BiologicalSex.female,
        age: 27,
        heightCm: 162,
        targetWeightKg: 52,
        isPrimary: true,
      );
      const secondary = UserProfile(
        id: 'p2',
        name: 'Sam',
        sex: BiologicalSex.male,
        age: 30,
        heightCm: 176,
        targetWeightKg: 73,
      );

      expect(
        HealthSyncService.canSyncProfile(profile: primary, isGuestMode: false),
        isTrue,
      );
      expect(
        HealthSyncService.canSyncProfile(profile: primary, isGuestMode: true),
        isFalse,
      );
      expect(
        HealthSyncService.canSyncProfile(
          profile: secondary,
          isGuestMode: false,
        ),
        isFalse,
      );

      final existingTime = DateTime(2026, 11, 28, 8, 0);
      final existing = [
        BiaCalculator.compute(
          id: 'm_local',
          profile: primary,
          weightKg: 52.0,
          timestamp: existingTime,
        ),
      ];

      final external = [
        // Duplicate by sourceId
        ExternalWeightSample(
          timestamp: existingTime.add(const Duration(hours: 2)),
          weightKg: 52.1,
          sourceId: HealthSyncService.appBundleId,
        ),
        // Duplicate by timestamp within 60s
        ExternalWeightSample(
          timestamp: existingTime.add(const Duration(seconds: 30)),
          weightKg: 52.0,
          sourceId: 'com.other.app',
        ),
        // Fresh external weight (should import)
        ExternalWeightSample(
          timestamp: existingTime.add(const Duration(days: 1)),
          weightKg: 51.8,
          sourceId: 'com.apple.health',
        ),
      ];

      final fresh =
          HealthSyncService.deduplicateWeightSamples(external, existing);
      expect(fresh.length, 1);
      expect(fresh.single.weightKg, 51.8);
    });
  });

  group('ReportPdfBuilder', () {
    test('generates valid PDF bytes with segmental report data', () async {
      const profile = UserProfile(
        id: 'p1',
        name: 'Alex Morgan',
        sex: BiologicalSex.female,
        age: 27,
        heightCm: 162,
        targetWeightKg: 52,
        isPrimary: true,
      );
      final m = BiaCalculator.compute(
        id: 'm_pdf',
        profile: profile,
        weightKg: 51.7,
        timestamp: DateTime(2026, 11, 28, 10, 30),
        impedanceOhm: 515,
        heartRateBpm: 71,
        deviceName: 'Scale Pro 8-Electrode',
        includeSegmental: true,
      );

      final bytes = await ReportPdfBuilder.buildPdf(
        measurement: m,
        profile: profile,
        unit: WeightUnit.kg,
      );
      expect(bytes.length, greaterThan(500));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(
        ReportPdfBuilder.suggestedFileName(profile, m),
        'unique_health_alex_morgan_20261128_1030.pdf',
      );
    });
  });

  group('ScaleApp UI', () {
    Future<void> pumpApp(
      WidgetTester tester, {
      bool completeSetup = true,
      bool loggedIn = true,
    }) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: const ScaleApp(),
        ),
      );
      if (completeSetup) {
        final container =
            ProviderScope.containerOf(tester.element(find.byType(ScaleApp)));
        final notifier = container.read(appStateProvider.notifier);
        if (loggedIn) {
          notifier.signInWithGoogle(name: 'Dani', email: 'dani@example.com');
        } else {
          notifier.enterGuestMode();
        }
        notifier.completeOnboarding();
      }
      await tester.pumpAndSettle();
    }

    testWidgets(
        'fresh install starts with zero hardcoded data and gates logged-in UI behind login',
        (tester) async {
      await pumpApp(tester, completeSetup: false);

      final container =
          ProviderScope.containerOf(tester.element(find.byType(ScaleApp)));
      final initialState = container.read(appStateProvider);
      expect(initialState.measurements, isEmpty);
      expect(initialState.mealLogs, isEmpty);
      expect(initialState.devices, isEmpty);
      expect(initialState.hasLoggedInDashboard, isFalse);
      expect(
        initialState.registeredAccounts.any(
          (a) => a.email == 'test@uniquehealth.app',
        ),
        isTrue,
      );

      // 0. Terms & Conditions gate (button disabled until checkbox ticked)
      expect(find.text('Terms & Conditions'), findsOneWidget);
      final agreeBtn =
          tester.widget<FilledButton>(find.byType(FilledButton).first);
      expect(agreeBtn.onPressed, isNull);

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agree & Continue'));
      await tester.pumpAndSettle();

      // 0.5 Hero Welcome Photo screen
      expect(find.text('Unique Health'), findsOneWidget);
      await tester.tap(find.text('Guest mode'));
      await tester.pumpAndSettle();

      // 2. Guest mode precautions
      expect(find.text('Guest mode'), findsOneWidget);
      await tester.tap(find.text('I have read and understood the above information'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enter Visitor mode'));
      await tester.pumpAndSettle();

      // 3. Personal information — Gender Other, Add photo, Birthday & Height wheels
      expect(find.text('Personal information'), findsOneWidget);
      expect(find.text('Add photo'), findsOneWidget);
      await tester.tap(find.text('Gender'));
      await tester.pumpAndSettle();
      expect(find.text('Other'), findsOneWidget);
      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Birthday'));
      await tester.pumpAndSettle();
      expect(find.text('Birthday'), findsAtLeastNWidgets(2));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Personal information'), findsOneWidget);

      await tester.tap(find.text('Height'));
      await tester.pumpAndSettle();
      expect(find.text('Height(cm)'), findsOneWidget);
      await tester.drag(find.byType(ListWheelScrollView), const Offset(0, -140));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Height(cm)'), findsNothing);
      expect(find.text('Personal information'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      // 4. Get permission
      expect(find.text('Get permission'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // 5. Add device -> wait for mock scan, skip -> lands in Visitor Mode (NOT logged-in dashboard)
      expect(find.text('Add device'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(find.text('Visitor Mode'), findsOneWidget);
      expect(find.text('Full Health Dashboard Locked in Guest Mode'), findsOneWidget);
      expect(find.text('Body Composition'), findsNothing);
    });

    testWidgets(
        'Email registration unlocks IF LOGS IN UI dashboard with empty -- states across all tabs',
        (tester) async {
      await pumpApp(tester, completeSetup: false);

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agree & Continue'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Email login/registration'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Dani');
      await tester.enterText(find.byType(TextField).at(1), 'dani@example.com');
      await tester.enterText(find.byType(TextField).at(2), 'secret123');
      await tester.tap(find.text('Register & Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Personal information'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      // Home tab (IF LOGS IN UI)
      expect(find.text('Dani'), findsOneWidget);
      expect(find.text('Weight'), findsOneWidget);
      expect(find.text('--'), findsWidgets);
      expect(find.text('Body Composition'), findsOneWidget);

      // Navigate to Trend tab
      await tester.tap(find.text('Trend'));
      await tester.pumpAndSettle();
      expect(find.text('No data available.'), findsOneWidget);
      expect(find.text('Data analysis'), findsOneWidget);

      // Navigate to Diet tab
      await tester.tap(find.text('Diet'));
      await tester.pumpAndSettle();
      expect(find.text('Water'), findsOneWidget);
      expect(find.text('+Breakfast'), findsOneWidget);

      // Navigate to More tab
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('dani@example.com'), findsOneWidget);
      expect(find.text('Account management'), findsOneWidget);
      expect(find.text('Member management'), findsOneWidget);

      // Edit profile username from Account management
      await tester.tap(find.text('Account management'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit Profile (Username & Photo)'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Dani Updated');
      await tester.tap(find.text('Save Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Dani Updated'), findsOneWidget);
    });

    testWidgets('logs manual light weight 1.5 kg and adds custom food',
        (tester) async {
      await pumpApp(tester);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manual / Baby'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '1.5');
      await tester.tap(find.text('Save Measurement'));
      await tester.pumpAndSettle();
      expect(find.text('1.5 kg'), findsWidgets);

      // Diet -> AI button -> Add Custom Food -> Save -> Log Food
      await tester.tap(find.text('Diet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('AI'));
      await tester.pumpAndSettle();
      final dialogFields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(dialogFields.at(0), 'Oat Smoothie');
      await tester.enterText(dialogFields.at(1), '120');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Oat Smoothie'), findsOneWidget);
      await tester.tap(find.text('Log Food'));
      await tester.pumpAndSettle();
      expect(find.textContaining('120/1500'), findsOneWidget);
    });

    testWidgets('logs manual weight via + Weigh-In sheet and opens Measurement report',
        (tester) async {
      await pumpApp(tester);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Manual / Baby'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '55.5');
      await tester.tap(find.text('Save Measurement'));
      await tester.pumpAndSettle();

      expect(find.text('55.5 kg'), findsWidgets);
      await tester.tap(find.text('Measurement report'));
      await tester.pumpAndSettle();
      expect(find.text('Deep analysis'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Share Data (PDF)'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Share Data (PDF)'), findsOneWidget);
    });

    testWidgets('MetricThresholdBar aligns Standard value inside green zone',
        (tester) async {
      const insight = MetricInsight(
        keyId: 'weight',
        category: 'Body Weight',
        title: 'Weight',
        formattedValue: '49.4 kg',
        numericValue: 49.4,
        unit: 'kg',
        description: 'Test',
        status: MetricStatusLevel.standard,
        statusSummary: 'Standard',
        tips: 'Tips',
        thresholds: [48.6, 65.3],
        zoneLabels: ['Slightly low', 'Standard', 'Slightly high'],
        minBound: 40.0,
        maxBound: 74.0,
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: MetricThresholdBar(insight: insight),
              ),
            ),
          ),
        ),
      );

      final dotFinder = find.byKey(const ValueKey('threshold_dot'));
      final dot = tester.widget<Positioned>(dotFinder);
      // Center of Standard segment starts at 300 / 3 = 100px; dot center = left + 8.
      expect((dot.left ?? 0) + 8, greaterThanOrEqualTo(100.0));
      expect((dot.left ?? 0) + 8, lessThanOrEqualTo(200.0));
    });
  });
}
