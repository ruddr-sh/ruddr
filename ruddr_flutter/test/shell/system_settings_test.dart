import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/phone_model.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart'
    show launchLinkProvider;
import 'package:ruddr_flutter/src/shell/system_settings.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/android_notifications.dart';

// Ruddr's own page in the system's settings (A599), as each system opens it.

void main() {
  late TestDefaultBinaryMessenger messenger;
  late List<String> links;
  late ProviderContainer app;

  setUp(() {
    messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    links = [];
    app = ProviderContainer(
      overrides: [
        launchLinkProvider.overrideWithValue((
          link, {
          mode = LaunchMode.platformDefault,
        }) async {
          links.add('$link');
          return true;
        }),
      ],
    );
    addTearDown(app.dispose);
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('Given Ruddr on Android, '
      'when it opens the settings of its notifications, '
      "then Android's page of them opens.", () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final android = FakeAndroidNotifications(messenger);

    await app.read(openSettingsProvider)(SettingsPart.notifications);

    expect(android.settingsOpened, 1);
  });

  test('Given Ruddr on Android, '
      'when it opens the settings of its camera, '
      "then its runner opens Ruddr's page.", () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final asked = <String>[];
    messenger.setMockMethodCallHandler(phoneModelChannel, (call) async {
      asked.add(call.method);
      return true;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(phoneModelChannel, null),
    );

    await app.read(openSettingsProvider)(SettingsPart.camera);

    expect(asked, ['openSettings']);
  });

  test('Given Ruddr on an iPhone, '
      'when it opens the settings of its camera, '
      "then Ruddr's page in Settings opens.", () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    await app.read(openSettingsProvider)(SettingsPart.camera);

    expect(links, ['app-settings:']);
  });

  test('Given Ruddr on Windows, '
      'when it opens the settings of its notifications, '
      "then Windows' own page of them opens.", () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;

    await app.read(openSettingsProvider)(SettingsPart.notifications);

    expect(links, ['ms-settings:notifications']);
  });

  test('Given a system that opens no settings, '
      'when Ruddr has it open those of its camera, '
      'then it goes on, with nothing opened.', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(
      phoneModelChannel,
      (call) async => throw PlatformException(code: 'error'),
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(phoneModelChannel, null),
    );

    final opening = app.read(openSettingsProvider)(SettingsPart.camera);

    await expectLater(opening, completes);
  });
}
