import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart' show appName;
import '../model/call.dart';
import 'mentions.dart' show ChatNames;
import 'message_text.dart' show firstLineOf;

/// The desktop's notifications, for the calls made while its window is
/// behind (shell page, Calls; calls.md, *A42's answers*).
abstract interface class SystemNotifications {
  /// Shows [call]: its chat and kind over its item's title, with Open and
  /// the system's own Dismiss; each chat [chats] lists written by its
  /// number in the title `@name`.
  Future<void> show(Call call, {ChatNames chats = ChatNames.none});

  /// Takes [call]'s notification down, once its item no longer waits or
  /// you open it.
  Future<void> remove(Call call);

  /// The call and item of each notification you opened, by its Open or a
  /// click on it.
  Stream<OpenedCall> get opened;
}

/// A notification you opened: its [call]'s id and its [item].
typedef OpenedCall = ({int call, CallItem item});

/// The desktop's notifications, which `main` sets on Windows; with none, a
/// call behind the window shows nowhere on this device.
final systemNotificationsProvider = Provider<SystemNotifications?>(
  (ref) => null,
);

/// [call] as a Windows notification (the shell page's Calls state): its
/// chat and kind over its title, Open, which a click on it does too, both
/// giving back its call's id and its item, and Windows' own Dismiss, which
/// the app never hears. Its title reads each chat [chats] lists written by
/// its number as `@name` (L181).
String toastXml(Call call, {ChatNames chats = ChatNames.none}) {
  final opened = _escaped(
    jsonEncode({'call': '${call.id}', ...call.item.data}),
  );
  final title = notifiedTitle(call, chats: chats);
  return '<toast launch="$opened">'
      '<visual><binding template="ToastGeneric">'
      '<text>${_escaped(call.heading)}</text>'
      '${title == null ? '' : '<text>${_escaped(title)}</text>'}'
      '</binding></visual>'
      '<actions>'
      '<action content="Open" arguments="$opened" activationType="foreground"/>'
      '<action content="Dismiss" arguments="dismiss" activationType="system"/>'
      '</actions>'
      '</toast>';
}

/// [call]'s title as a system notification says it, which draws no marks:
/// words its agent wrote as their first line's words, as their bubble reads
/// them (A69), each chat [chats] lists written by its number `@name`
/// (L181); any other as written. The phone's push, with no list of chats,
/// names them by the call's own ([Call.titleChats], S376).
String? notifiedTitle(Call call, {ChatNames chats = ChatNames.none}) =>
    switch (call.title) {
      final title? when call.titleWritten => firstLineOf(title, chats: chats),
      final title => title,
    };

/// [text] as XML's text and attributes take it.
String _escaped(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

/// The call a notification's activation gave back, or null for anything
/// else, as Dismiss's.
OpenedCall? openedOf(String? payload) {
  if (payload == null) return null;
  try {
    if (jsonDecode(payload) case final Map<String, Object?> data) {
      final call = int.tryParse('${data['call']}');
      final item = CallItem.fromData(data);
      if (call != null && item != null) return (call: call, item: item);
    }
  } on FormatException {
    // Not a call's.
  }
  return null;
}

/// Windows' notifications, as A42's probe found them
/// (`docs/probes/a42-probe.txt`). flutter_local_notifications writes the
/// app's one AUMID and its activator in HKCU at each start, with no MSIX,
/// and hears each click. The runner shows and takes them down
/// (`windows/runner/call_notifications.cpp`): an app with no package takes
/// one down only by its tag and group, which the plugin doesn't set.
final class WindowsNotifications implements SystemNotifications {
  WindowsNotifications._();

  /// The app's own ID with Windows, the same in every build, since Reopen
  /// swaps builds in place (calls.md, A42's precision 1).
  static const appUserModelId = 'io.github.marcelomendoncasoares.ruddr';

  /// The COM class that hears the notifications' clicks, the same in every
  /// build.
  static const activator = 'fd395e00-15e8-4594-9056-e2142725eae1';

  static const _channel = MethodChannel('ruddr/notifications');

  final _opened = StreamController<OpenedCall>.broadcast();

  /// Registers the app with Windows, with [icon] beside its name, and hears
  /// its notifications' clicks; null when Windows refuses.
  static Future<WindowsNotifications?> start({required String icon}) async {
    final notifications = WindowsNotifications._();
    try {
      final ready = await FlutterLocalNotificationsPlugin().initialize(
        settings: InitializationSettings(
          windows: WindowsInitializationSettings(
            appName: appName,
            appUserModelId: appUserModelId,
            guid: activator,
            iconPath: icon,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          if (openedOf(response.payload) case final opened?) {
            notifications._opened.add(opened);
          }
        },
      );
      return ready == true ? notifications : null;
    } catch (error, stack) {
      _report(error, stack, 'while registering for notifications');
      return null;
    }
  }

  @override
  Stream<OpenedCall> get opened => _opened.stream;

  @override
  Future<void> show(Call call, {ChatNames chats = ChatNames.none}) =>
      _call('show', {'tag': '${call.id}', 'xml': toastXml(call, chats: chats)});

  @override
  Future<void> remove(Call call) => _call('remove', {'tag': '${call.id}'});

  Future<void> _call(String method, Map<String, String> arguments) async {
    try {
      await _channel.invokeMethod<void>(method, {
        'app': appUserModelId,
        ...arguments,
      });
    } on PlatformException catch (error, stack) {
      _report(error, stack, 'as Windows was to $method a notification');
    }
  }

  static void _report(Object error, StackTrace stack, String doing) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription(doing),
      ),
    );
  }
}
