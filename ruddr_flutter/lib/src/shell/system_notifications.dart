import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/call_words.dart' show notifiedTitleOf;

import '../app.dart' show appName;
import '../model/call.dart';
import '../model/notifying_device.dart';
import 'clock_icon.dart';
import 'goes_on_closed.dart' show ClosedNote;
import 'mentions.dart' show ChatNames;
import 'reopen.dart' show NotStarted;
import 'windows_package.dart';

/// The desktop's notifications, for the calls made while its window is
/// behind (shell page, Calls; calls.md, *A42's answers*).
abstract interface class SystemNotifications {
  /// Shows [call]: its chat and kind over its item's title, with Open and
  /// the system's own Dismiss; each chat [chats] lists written by its
  /// number in the title `@name`.
  Future<void> show(Call call, {ChatNames chats = ChatNames.none});

  /// The calls' notifications already delivered to this desktop.
  Future<List<NotifiedCall>> showing();

  /// Takes the notification of [id] down, once its item no longer waits or
  /// you open it.
  Future<void> remove(int id);

  /// The call and item of each notification you opened, by its Open or a
  /// click on it.
  Stream<OpenedCall> get opened;
}

/// Notifications whose click the system gives back by a number of its own, as
/// a Linux desktop does, and not by what they keep, as Windows and a Mac do:
/// only this start knows which is which, so it hands them to the version that
/// takes its place.
abstract interface class HandsOverNotifications {
  /// What each is handed over by, among what Ruddr starts with.
  static const flag = '--notified=';

  /// What that version starts with, before its view, to know each of those
  /// that stand.
  List<String> get handedOver;
}

/// A notification you opened: its [call]'s id and its [item].
typedef OpenedCall = ({int call, CallItem item});

/// A call standing in the notification center. Older notifications do not
/// carry the time the call was made.
typedef NotifiedCall = ({int id, CallItem item, DateTime? at});

NotifiedCall notifiedCallOf(Call call) =>
    (id: call.id, item: call.item, at: call.at);

/// The desktop's notifications, which `main` sets on one; with none, a call
/// behind the window shows nowhere on this device.
final systemNotificationsProvider = Provider<SystemNotifications?>(
  (ref) => null,
);

/// [call] as a Windows notification (the shell page's Calls state): its
/// chat and kind over its title, Open, which a click on it does too, both
/// giving back its call's id and its item, and Windows' own Dismiss, which
/// the app never hears. Its title reads each chat [chats] lists written by
/// its number as `@name` (L181).
String toastXml(Call call, {ChatNames chats = ChatNames.none}) {
  final opened = escapedMarkup(openedPayload(call));
  final title = notifiedTitle(call, chats: chats);
  return '<toast launch="$opened">'
      '<visual><binding template="ToastGeneric">'
      '<text>${escapedMarkup(call.heading)}</text>'
      '${title == null ? '' : '<text>${escapedMarkup(title)}</text>'}'
      '</binding></visual>'
      '<actions>'
      '<action content="Open" arguments="$opened" activationType="foreground"/>'
      '<action content="Dismiss" arguments="dismiss" activationType="system"/>'
      '</actions>'
      '</toast>';
}

/// What Windows' notification says as you first close the window (design page
/// 129): Ruddr goes on, and where it is and how to quit it. Quit Ruddr quits
/// it, and a click on it opens it.
String closedToastXml() => _ownToastXml(
  title: ClosedNote.title,
  line: "It's under ^ by the clock. Quit is there too.",
  action: ClockIcon.quit,
  pick: ClockPick.quit,
);

/// What Windows' notification says of [version], a new one that didn't start
/// while the window was closed ([NotStarted]; A665). Open opens this one, as a
/// click on it does.
String notStartedToastXml(String? version) => _ownToastXml(
  title: NotStarted.title(version == null ? null : escapedMarkup(version)),
  line: NotStarted.line,
  action: 'Open',
  pick: ClockPick.open,
);

/// A notification of Ruddr's own, [title] over [line], as markup, with
/// [action], which does [pick], and Windows' Dismiss.
String _ownToastXml({
  required String title,
  required String line,
  required String action,
  required ClockPick pick,
}) {
  String picks(ClockPick pick) => escapedMarkup(closedPayload(pick));
  return '<toast launch="${picks(ClockPick.open)}">'
      '<visual><binding template="ToastGeneric">'
      '<text>$title</text>'
      '<text>$line</text>'
      '</binding></visual>'
      '<actions>'
      '<action content="$action" '
      'arguments="${picks(pick)}" activationType="foreground"/>'
      '<action content="Dismiss" arguments="dismiss" activationType="system"/>'
      '</actions>'
      '</toast>';
}

/// What a notification of Ruddr's own keeps of [pick], which its activation
/// gives back ([closedPickOf]).
String closedPayload(ClockPick pick) => jsonEncode({'ruddr': pick.name});

/// What you picked on a notification of Ruddr's own, as its activation gave
/// it back; null for anything else.
ClockPick? closedPickOf(String? payload) {
  if (payload == null) return null;
  try {
    if (jsonDecode(payload) case {'ruddr': final String pick}) {
      return ClockPick.values.asNameMap()[pick];
    }
  } on FormatException {
    // Not its.
  }
  return null;
}

/// [call]'s title as a system notification says it, which draws no marks
/// ([notifiedTitleOf]): words its agent wrote as their first line's words,
/// as their bubble reads them (A69), each chat [chats] lists written by its
/// number `@name` (L181); any other as written.
String? notifiedTitle(Call call, {ChatNames chats = ChatNames.none}) =>
    notifiedTitleOf(call.item.type, call.title, chats: chats);

/// [text] as XML's text and attributes take it, and as a Linux desktop's
/// markup does.
String escapedMarkup(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

/// What [call]'s notification keeps, which its click gives back
/// ([openedOf]): its call's id and its item.
String openedPayload(Call call) => notifiedPayload(notifiedCallOf(call));

/// What a delivered notification keeps, including when the call was made.
String notifiedPayload(NotifiedCall call) => jsonEncode({
  'call': '${call.id}',
  ...call.item.data,
  if (call.at case final at?) 'at': at.toUtc().toIso8601String(),
});

/// The call a notification's activation gave back, or null for anything
/// else, as Dismiss's.
OpenedCall? openedOf(String? payload) => switch (notifiedOf(payload)) {
  (:final id, :final item, at: _) => (call: id, item: item),
  null => null,
};

/// The call named by a delivered notification's payload.
NotifiedCall? notifiedOf(String? payload) {
  if (payload == null) return null;
  try {
    if (jsonDecode(payload) case final Map<String, Object?> data) {
      final call = int.tryParse('${data['call']}');
      final item = CallItem.fromData(data);
      if (call != null && item != null) {
        return (id: call, item: item, at: DateTime.tryParse('${data['at']}'));
      }
    }
  } on FormatException {
    // Not a call's.
  }
  return null;
}

/// Reports [error], met while [doing] with the system's notifications, as
/// the app goes on.
void reportNotifying(Object error, StackTrace stack, String doing) =>
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription(doing),
      ),
    );

/// Windows' notifications, as A42's probe found them
/// (`docs/probes/a42-probe.txt`). flutter_local_notifications writes the
/// app's one AUMID and its activator in HKCU at each start, with no MSIX,
/// and hears each click. The runner shows and takes them down
/// (`windows/runner/call_notifications.cpp`): an app with no package takes
/// one down only by its tag and group, which the plugin doesn't set.
///
/// An app that runs from a package has the ID its package gives it, and its
/// manifest names [activator] (`windows/package/AppxManifest.xml`), so a
/// click once the app has gone, as in the notification centre, starts it.
final class WindowsNotifications
    implements SystemNotifications, ClosedNote, NotifyingDevice {
  WindowsNotifications._(this._app);

  /// The app's own ID with Windows with no package, the same in every
  /// build, since Reopen swaps builds in place (calls.md, A42's precision
  /// 1).
  static const appUserModelId = 'io.github.marcelomendoncasoares.ruddr';

  /// The COM class that hears the notifications' clicks, the same in every
  /// build.
  static const activator = 'fd395e00-15e8-4594-9056-e2142725eae1';

  static const _channel = MethodChannel('ruddr/notifications');

  /// The ID its notifications are shown and taken down under: its
  /// package's, else [appUserModelId].
  final String _app;

  late final StreamController<OpenedCall> _opened = StreamController.broadcast(
    onListen: () {
      final early = [..._early];
      _early.clear();
      early.forEach(_opened.add);
    },
  );

  /// The ones you opened before the app's window listened, as the one whose
  /// click started the app: told once it does.
  final _early = <OpenedCall>[];

  /// Registers the app with Windows, under its [package]'s ID when it runs
  /// from one, with [icon] beside its name, and hears its notifications'
  /// clicks; null when Windows refuses.
  static Future<WindowsNotifications?> start({
    required String icon,
    WindowsPackage? package,
  }) async {
    final notifications = WindowsNotifications._(
      package?.appUserModelId ?? appUserModelId,
    );
    try {
      final ready = await FlutterLocalNotificationsPlugin().initialize(
        settings: InitializationSettings(
          windows: WindowsInitializationSettings(
            appName: appName,
            appUserModelId: notifications._app,
            guid: activator,
            iconPath: icon,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          if (openedOf(response.payload) case final opened?) {
            notifications._open(opened);
          } else if (closedPickOf(response.payload) case final pick?) {
            notifications._closedPicked.add(pick);
          }
        },
      );
      return ready == true ? notifications : null;
    } catch (error, stack) {
      reportNotifying(error, stack, 'while registering for notifications');
      return null;
    }
  }

  @override
  Stream<OpenedCall> get opened => _opened.stream;

  void _open(OpenedCall call) =>
      _opened.hasListener ? _opened.add(call) : _early.add(call);

  @override
  Future<void> show(Call call, {ChatNames chats = ChatNames.none}) =>
      _call('show', {'tag': '${call.id}', 'xml': toastXml(call, chats: chats)});

  @override
  Future<List<NotifiedCall>> showing() async {
    try {
      final payloads = await _channel.invokeListMethod<String>('showing', {
        'app': _app,
      });
      return [
        for (final payload in payloads ?? const <String>[])
          ?notifiedOf(payload),
      ];
    } on PlatformException catch (error, stack) {
      reportNotifying(error, stack, 'while reading Windows notifications');
      return const [];
    }
  }

  @override
  Future<void> remove(int id) => _call('remove', {'tag': '$id'});

  /// Whether Windows shows what calls you: with notifications on, and
  /// Ruddr's own switch among them. Do not disturb leaves both on.
  @override
  Future<bool?> notifies() async {
    try {
      return await _channel.invokeMethod<bool>('notifies', {'app': _app});
    } on MissingPluginException {
      // A build without it, as a test's.
      return null;
    } on PlatformException {
      // Windows doesn't know Ruddr's ID yet, as before its first one.
      return null;
    }
  }

  /// Windows asks nobody: they're on until you turn them off.
  @override
  Future<bool> askAgain() async => false;

  final _closedPicked = StreamController<ClockPick>.broadcast();

  @override
  Stream<ClockPick> get closedPicked => _closedPicked.stream;

  /// What the first closing's notification is taken down by, which no call's
  /// id is.
  static const _closedTag = 'closed';

  /// The same, for a new version that didn't start.
  static const _notStartedTag = 'not-started';

  @override
  Future<void> showClosed() =>
      _call('show', {'tag': _closedTag, 'xml': closedToastXml()});

  @override
  Future<void> takeClosedDown() => _call('remove', {'tag': _closedTag});

  @override
  Future<void> showNotStarted(String? version) => _call('show', {
    'tag': _notStartedTag,
    'xml': notStartedToastXml(version),
  });

  @override
  Future<void> takeNotStartedDown() => _call('remove', {'tag': _notStartedTag});

  Future<void> _call(String method, Map<String, String> arguments) async {
    try {
      await _channel.invokeMethod<void>(method, {'app': _app, ...arguments});
    } on PlatformException catch (error, stack) {
      reportNotifying(error, stack, 'as Windows was to $method a notification');
    }
  }
}
