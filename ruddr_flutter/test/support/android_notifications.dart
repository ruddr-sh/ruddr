import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// flutter_local_notifications' channel to its Android side.
const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

/// The channel MainActivity answers what only Android's runner knows on.
const _runner = MethodChannel('ruddr/phone');

/// Android's permission to notify, as 13 and later keep it: you give it or
/// refuse it as Android asks, which it does until you refused it twice, and
/// turn it on and off in its settings, as you do its [callsShow], the Calls
/// channel's own switch, and its [importance].
class AndroidPermission {
  AndroidPermission({this.allowed = false, this.refusals = 0});

  /// Whether the app may notify now.
  bool allowed;

  /// How many times you refused it as Android asked.
  int refusals;

  /// Your answer to each question, in turn.
  final answers = <bool>[];

  /// How many times Android asked you.
  var asked = 0;

  /// The Calls channel's importance: 4 as the app makes it, 2 once you made
  /// it silent, and 0 once you turned it off.
  var importance = 4;

  bool _ask() {
    if (allowed || refusals >= 2) return allowed;
    asked++;
    allowed = answers.removeAt(0);
    if (!allowed) refusals++;
    return allowed;
  }

  Future<Object?> _answer(MethodCall call) async => switch (call.method) {
    // Android's shouldShowRequestPermissionRationale.
    'asksToNotifyAgain' => !allowed && refusals == 1,
    _ => throw MissingPluginException(),
  };
}

/// Android's notifications behind flutter_local_notifications 22.3.3's
/// channel, as its Android side keeps them: each shown known by its tag and
/// its id, listed with those and its words but no payload, which only iOS
/// and macOS give back, and cancelled by its tag and its id.
class FakeAndroidNotifications {
  FakeAndroidNotifications(
    TestDefaultBinaryMessenger messenger, {
    this.permission,
    this.startedBy,
  }) {
    messenger.setMockMethodCallHandler(_channel, _handle);
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
    if (permission case final permission?) {
      messenger.setMockMethodCallHandler(_runner, permission._answer);
      addTearDown(() => messenger.setMockMethodCallHandler(_runner, null));
    }
  }

  /// Its permission to notify; none where no test reads it.
  final AndroidPermission? permission;

  /// What the notification you tapped to start the app keeps; none for any
  /// other start.
  final String? startedBy;

  /// How many times Ruddr's own page of them opened in Android's settings.
  var settingsOpened = 0;

  /// What shows, each by its tag and its id.
  final shown = <(String?, int), Map<Object?, Object?>>{};

  /// Whether they fail to start, as a phone's that refuses their setup.
  var failToStart = false;

  Future<Object?> _handle(MethodCall call) async {
    switch (call.method) {
      case 'initialize':
        if (failToStart) {
          throw PlatformException(code: 'error', message: 'Not set up');
        }
        return true;
      case 'getNotificationAppLaunchDetails':
        return {
          'notificationLaunchedApp': startedBy != null,
          if (startedBy case final payload?)
            'notificationResponse': {
              'notificationId': 1,
              'notificationResponseType': 0,
              'payload': payload,
            },
        };
      case 'requestNotificationsPermission':
        return permission?._ask();
      case 'areNotificationsEnabled':
        return permission?.allowed;
      case 'openAppNotificationSettings':
        settingsOpened++;
        return true;
      case 'getNotificationChannels':
        return [
          {
            'id': 'calls',
            'name': 'Calls',
            'showBadge': true,
            'importance': permission?.importance,
            'bypassDnd': false,
            'playSound': true,
            'enableLights': false,
            'enableVibration': true,
            'ledColor': 0,
            'audioAttributesUsage': 5,
          },
        ];
      case 'show':
        final shown = call.arguments as Map<Object?, Object?>;
        final details = shown['platformSpecifics'] as Map<Object?, Object?>?;
        this.shown[(details?['tag'] as String?, shown['id'] as int)] = shown;
      case 'getActiveNotifications':
        return [
          for (final MapEntry(key: (tag, id), value: shown) in shown.entries)
            {
              'id': id,
              'channelId': 'calls',
              'tag': tag,
              'groupKey': null,
              'title': shown['title'],
              'body': shown['body'],
              'bigText': null,
            },
        ];
      case 'cancel':
        final cancelled = call.arguments as Map<Object?, Object?>;
        shown.remove((cancelled['tag'] as String?, cancelled['id'] as int));
    }
    return null;
  }
}
