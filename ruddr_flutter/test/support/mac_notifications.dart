import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/call.dart';

/// flutter_local_notifications' channel to its macOS side.
const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

/// The Mac runner's first channel (macos/Runner/MainFlutterWindow.swift).
const _runner = MethodChannel('ruddr/send_key');

/// What a notification says and how it comes: its [title] over its [body],
/// and whether it comes as a [banner], with a [sound], while the app is in
/// front.
typedef MacNotification = ({
  String? title,
  String? body,
  Object? banner,
  Object? sound,
});

/// A Mac's notifications as macOS keeps them, behind
/// flutter_local_notifications 22.3.3's channel: the first time an app asks
/// whether it may notify, macOS asks you, and answers the app as you do;
/// from then on it gives the app your answer without asking. It shows
/// nothing of an app you haven't allowed.
class FakeMacNotifications {
  FakeMacNotifications(this._messenger, {this._allowed}) {
    MacOSFlutterLocalNotificationsPlugin.registerWith();
    _messenger.setMockMethodCallHandler(_channel, _handle);
    addTearDown(() => _messenger.setMockMethodCallHandler(_channel, null));
    _messenger.setMockMethodCallHandler(
      _runner,
      (call) async => call.method == 'notifies' ? _allowed : null,
    );
    addTearDown(() => _messenger.setMockMethodCallHandler(_runner, null));
  }

  final TestDefaultBinaryMessenger _messenger;

  /// Your answer, as System Settings keeps it; null until macOS asked.
  bool? _allowed;

  /// How many times macOS asked you.
  var asked = 0;

  /// What shows, by its call's id.
  final shown = <int, MacNotification>{};

  final _payloads = <int, String>{};

  /// The payload of the notification whose click started the app, if any.
  String? _launch;

  final _answers = <Completer<bool>>[];

  /// How many times Ruddr's own page of them opened in System Settings.
  var settingsOpened = 0;

  /// Turns them on or off in System Settings.
  void turn({required bool on}) => _allowed = on;

  /// Answers macOS's question.
  void answer({required bool allow}) {
    _allowed = allow;
    for (final waiting in _answers) {
      waiting.complete(allow);
    }
    _answers.clear();
  }

  /// Clicks [call]'s notification, which macOS then takes away.
  Future<void> click(Call call) async {
    final payload = _payloads[call.id];
    shown.remove(call.id);
    await _messenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(
        MethodCall('didReceiveNotificationResponse', {
          'notificationId': call.id,
          'payload': payload,
          'notificationResponseType': 0,
        }),
      ),
      (_) {},
    );
  }

  /// Has the app start by a click on the notification that keeps [payload],
  /// as one left from before you quit.
  void startedBy(String payload) => _launch = payload;

  Future<bool> _ask() {
    if (_allowed case final allowed?) return Future.value(allowed);
    asked++;
    final answer = Completer<bool>();
    _answers.add(answer);
    return answer.future;
  }

  Future<Object?> _handle(MethodCall call) async {
    switch (call.method) {
      case 'initialize':
        final settings = call.arguments as Map<Object?, Object?>;
        final asks = [
          for (final MapEntry(:key, :value) in settings.entries)
            if ('$key'.startsWith('request') && value == true) key,
        ];
        return asks.isEmpty ? false : await _ask();
      case 'requestPermissions':
        return await _ask();
      case 'getNotificationAppLaunchDetails':
        return {
          'notificationLaunchedApp': _launch != null,
          'notificationResponse': {
            'notificationId': 1,
            'payload': ?_launch,
            'notificationResponseType': 0,
          },
        };
      case 'show':
        if (_allowed != true) return null;
        final posted = call.arguments as Map<Object?, Object?>;
        final details = posted['platformSpecifics'] as Map<Object?, Object?>?;
        final id = posted['id'] as int;
        shown[id] = (
          title: posted['title'] as String?,
          body: posted['body'] as String?,
          banner: details?['presentBanner'] ?? true,
          sound: details?['presentSound'] ?? true,
        );
        _payloads[id] = posted['payload'] as String;
      case 'openAppNotificationSettings':
        settingsOpened++;
        return true;
      case 'cancel':
        shown.remove(call.arguments as int);
      case 'getActiveNotifications':
        return [
          for (final MapEntry(key: id, value: note) in shown.entries)
            {
              'id': id,
              'title': note.title,
              'body': note.body,
              'payload': _payloads[id],
            },
        ];
    }
    return null;
  }
}
