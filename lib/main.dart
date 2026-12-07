import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pp_bluetooth_kit_flutter/ble/pp_bluetooth_kit_manager.dart';
import 'package:pp_bluetooth_kit_flutter/utils/pp_bluetooth_kit_logger.dart';

import 'app.dart';
import 'core/state/app_state.dart';
import 'features/ble/lefu/lefu_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  // Lefu SDK (real CF2005_G scale). Needs config/lefu.config and
  // --dart-define=LEFU_APP_SECRET=...; otherwise the app uses its own BLE driver.
  await LefuConfig.load();
  if (LefuConfig.sdkReady) {
    if (kDebugMode) {
      PPBluetoothKitLogger.addListener(callBack: (log) => debugPrint('Lefu: $log'));
    }
    PPBluetoothKitManager.initSDK(
      LefuConfig.appKey,
      LefuConfig.appSecret,
      LefuConfig.configContent!,
    );
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const ScaleApp(),
    ),
  );
}
