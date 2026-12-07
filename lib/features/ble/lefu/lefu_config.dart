import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Lefu Open Platform credentials and SDK config.
///
/// Credentials are passed at build time so they never live in this public repo:
///
///   flutter run --dart-define=LEFU_APP_SECRET=xxxx
///
/// The device config file goes in `config/lefu.config` (git-ignored). Download
/// it from https://uniquehealth.lefuenergy.com/unique-open-web/#/usermsg.
class LefuConfig {
  LefuConfig._();

  static const String appKey = String.fromEnvironment(
    'LEFU_APP_KEY',
    defaultValue: 'lefuad2a87791327473e',
  );
  static const String appSecret = String.fromEnvironment('LEFU_APP_SECRET');
  static const String configAsset = 'config/lefu.config';

  /// Base URL of the Lefu cloud body-composition API.
  static const String apiBase = 'https://uniquehealth.lefuenergy.com';

  static String? _configContent;

  /// Loaded `lefu.config` content, or null when the file is missing.
  static String? get configContent => _configContent;

  /// The Lefu SDK only has Android and iOS implementations.
  static bool get platformSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// True when the SDK can be used on this build and device.
  static bool get sdkReady =>
      platformSupported && appSecret.isNotEmpty && _configContent != null;

  /// Loads `config/lefu.config` if it was bundled. Safe to call on any platform.
  static Future<void> load() async {
    try {
      final text = (await rootBundle.loadString(configAsset)).trim();
      _configContent = text.isEmpty ? null : text;
    } catch (_) {
      _configContent = null;
    }
  }
}
