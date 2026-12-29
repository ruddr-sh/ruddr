import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show MissingPluginException, PlatformException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../phone/phone_model.dart' show phoneModelChannel;
import 'message_text.dart' show launchLinkProvider;

/// A part of Ruddr's own page in the system's settings, where you allow it
/// once you refused it.
enum SettingsPart { notifications, camera }

/// Opens Ruddr's own page in the system's settings, at a part of it (A599):
/// the one door there, whatever sends you.
///
/// - **Notifications:** Ruddr's own page of them on Android, on an iPhone
///   from iOS 15.4 and on a Mac; Windows' list of the apps that notify,
///   which has no page to open for one.
/// - **Camera:** Ruddr's page on a phone, which holds its permissions. No
///   computer's Ruddr takes the camera.
///
/// Where the system has no such page, as on Linux, it opens none.
final openSettingsProvider = Provider<Future<void> Function(SettingsPart part)>(
  (ref) => (part) async {
    final open = ref.read(launchLinkProvider);
    try {
      switch ((part, defaultTargetPlatform)) {
        case (
          SettingsPart.notifications,
          TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.macOS,
        ):
          await FlutterLocalNotificationsPlugin().openAppNotificationSettings();
        case (SettingsPart.notifications, TargetPlatform.windows):
          await open(Uri.parse('ms-settings:notifications'));
        case (SettingsPart.camera, TargetPlatform.iOS):
          // What UIApplication.openSettingsURLString holds.
          await open(Uri.parse('app-settings:'));
        case (SettingsPart.camera, TargetPlatform.android):
          await phoneModelChannel.invokeMethod<void>('openSettings');
        case _:
          break;
      }
    } on PlatformException {
      // A system that opens none leaves you where you are.
    } on MissingPluginException {
      // A build without the channel, as a test's.
    }
  },
);
