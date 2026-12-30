import 'dart:async';

import 'package:flutter/services.dart'
    show MissingPluginException, PlatformException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../model/call.dart';
import '../model/notifying_device.dart';
import '../widgets/reported.dart';
import 'mac_send_key.dart' show MacSendKey;
import 'mentions.dart' show ChatNames;
import 'system_notifications.dart';

/// A Mac's notifications (platform.md, *A Mac's window*), through
/// flutter_local_notifications: Windows' own words, with no sound and no
/// badge. macOS asks whether Ruddr may notify as the first call behind
/// another app comes, never as the app starts.
final class MacNotifications implements SystemNotifications, NotifyingDevice {
  MacNotifications._(this._front);

  /// Whether Ruddr is in front now with you at the Mac, where a banner never
  /// shows: left for 5 minutes or locked, it calls as from behind.
  final bool Function() _front;

  final _plugin = FlutterLocalNotificationsPlugin();

  final _opened = StreamController<OpenedCall>.broadcast();

  /// The call whose notification's click started the app, until it's heard.
  OpenedCall? _launch;

  /// Hears the notifications' clicks, the one that started the app
  /// included; null when macOS refuses. [front] says whether Ruddr is in
  /// front, with you there.
  static Future<MacNotifications?> start({
    required bool Function() front,
  }) async {
    final notifications = MacNotifications._(front);
    try {
      await notifications._start();
      return notifications;
    } catch (error, stack) {
      reportError(error, stack, 'while starting the notifications');
      return null;
    }
  }

  Future<void> _start() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        // Its permission is asked as the first call shows ([_allowed]).
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        if (openedOf(response.payload) case final opened?) _opened.add(opened);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _launch = openedOf(launch?.notificationResponse?.payload);
    }
  }

  @override
  Stream<OpenedCall> get opened async* {
    if (_launch case final launch?) {
      _launch = null;
      yield launch;
    }
    yield* _opened.stream;
  }

  /// The calls whose notifications wait for macOS's answer, by their ids:
  /// one taken down meanwhile never shows.
  final _waiting = <int>{};

  @override
  Future<void> show(Call call, {ChatNames chats = ChatNames.none}) async {
    try {
      _waiting.add(call.id);
      final allowed = await (_asking ??= _allowed().whenComplete(
        () => _asking = null,
      ));
      if (!_waiting.remove(call.id) || !allowed) return;
      await _plugin.show(
        id: call.id,
        title: call.heading,
        body: notifiedTitle(call, chats: chats),
        notificationDetails: NotificationDetails(
          macOS: DarwinNotificationDetails(
            // Allowed once you came to Ruddr, it waits among the system's
            // notifications, its call in the window.
            presentBanner: !_front(),
            presentSound: false,
            presentBadge: false,
          ),
        ),
        payload: openedPayload(call),
      );
    } catch (error, stack) {
      reportError(error, stack, 'as macOS was to show a notification');
    }
  }

  /// macOS's answer under way, which each call that comes meanwhile waits
  /// for.
  Future<bool>? _asking;

  /// Whether Ruddr may notify: macOS asks you the first time, and from then
  /// on gives your answer, as System Settings has it since, without asking.
  Future<bool> _allowed() async =>
      await _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true) ??
      false;

  /// Whether macOS shows what calls you, as System Settings has it now; null
  /// until it asked you, as the first call does.
  @override
  Future<bool?> notifies() async {
    try {
      return await MacSendKey.channel.invokeMethod<bool>('notifies');
    } on MissingPluginException {
      // A build without it, as a test's.
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// macOS asks once.
  @override
  Future<bool> askAgain() async => false;

  @override
  Future<List<NotifiedCall>> showing() async {
    try {
      return [
        for (final shown in await _plugin.getActiveNotifications())
          ?notifiedOf(shown.payload),
      ];
    } catch (error, stack) {
      reportError(error, stack, 'while reading macOS notifications');
      return const [];
    }
  }

  @override
  Future<void> remove(int id) async {
    _waiting.remove(id);
    try {
      await _plugin.cancel(id: id);
    } catch (error, stack) {
      reportError(error, stack, 'as macOS was to remove a notification');
    }
  }
}
