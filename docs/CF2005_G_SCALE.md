# Unique Health CF2005_G scale integration

The app now talks to the real CF2005_G scale (8-electrode, BLE + Wi-Fi) through `universal_ble`.

## Code
- `lib/features/ble/torre_protocol.dart`: UUIDs, packet decoder and a per-weigh-in accumulator for the scale's 0xFFF0 protocol.
- `lib/features/ble/scale_driver.dart`: `UniversalBleScaleDriver` detects the scale (name `CF2005…`, service FFF0 or manufacturer id 0xCF64), connects, subscribes to FFF1/FFF2/FFF3 and runs `_runTorreSession`.
- `test/torre_protocol_test.dart`: tests built from real bytes captured from the scale.

## Protocol in short
- Service `FFF0`: `FFF1` commands, `FFF2` data, `FFF3` live notifications. No handshake is needed; the scale streams as soon as notifications are on.
- Live frame `01 0D …` (15 bytes): byte 2 flags (bits 2–3 weight: 0x04 locked, 0x08 overload, 0x0C left scale; bits 4–5 impedance: 0x10 measuring, 0x20 ok, 0x30 failed; bits 6–7 heart rate, same codes), byte 3 flags (0x80 measurement complete, 0x40 powering off), bytes 4–5 weight uint16 LE ÷100 = kg, byte 6 display unit, byte 7 heart rate bpm.
- `03 0C 1F <idx> 5×uint16 LE`: plain segment impedance ÷10 = Ω (right arm, left arm, trunk, right leg, left leg); two frequency slots.
- `02 …`: encrypted impedance, only usable with Lefu's calculation library.
- `16 …`: impedance failed (a hand or foot lost contact).

## Lefu SDK (official route)
- `pp_bluetooth_kit_flutter` is added (pinned commit). `lib/features/ble/lefu/lefu_sdk_scale_driver.dart` uses it to scan, connect, sync time and unit, and read measurements.
- On completion the encrypted 8-electrode impedances go to Lefu's cloud library (`lefu_cloud_calculator.dart`, AC 8-electrode, product 5 for CF2005_G). Its values replace the app's estimates; if the call fails the estimate is kept.
- The SDK driver is used on Android/iOS when both are present: `config/lefu.config` (git-ignored, see `config/README.md`) and `--dart-define=LEFU_APP_SECRET=...`. Otherwise the app uses `UniversalBleScaleDriver` with the decoder below.
- Status 2026-12-07: the AC_H8 cloud library is applied for and waiting for Lefu's approval (API answers 4016 until then).
- Android: Lefu Maven repo added in `android/build.gradle.kts`, keep rules in `android/app/proguard-rules.pro`, and `kotlin.jvm.target.validation.mode=warning` in `gradle.properties` because the plugin mixes Java 11 and Kotlin 21 targets.

## What is real and what is estimated
- Real from the scale: weight, heart rate, segment impedance, lock/complete/error states.
- Estimated: body fat and the other composition metrics come from the app's own `BiaCalculator` using the measured impedance. They will not match the official Unique Health app.
- For matching numbers, switch to Lefu's SDK (`pp_bluetooth_kit_flutter`) with `lefu.config` and the 8-electrode calculation-library key. The scale is registered on the Lefu Open Platform (devName `CF2005_G`, sign `FF`, advLength `999`). The key is bound to the final `applicationId`, so change `com.example.scale` first. Config file and credentials: ask Abdullah (kept out of this public repo).

## Not tested yet
On a phone with the real scale. Verified only by unit tests on captured bytes and `flutter analyze`.
