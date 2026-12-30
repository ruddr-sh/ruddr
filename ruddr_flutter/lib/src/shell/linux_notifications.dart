import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../app.dart' show appName;
import '../model/call.dart';
import '../widgets/reported.dart';
import 'clock_icon.dart';
import 'goes_on_closed.dart' show ClosedNote;
import 'mentions.dart' show ChatNames;
import 'reopen.dart' show NotStarted;
import 'system_notifications.dart';

/// The runner's one method for them: GTK's token for the window it next brings
/// forward (`linux/runner/my_application.cc`).
const _runner = MethodChannel('ruddr/notifications');

/// Gives the window [token], which the desktop gave with your click on what it
/// shows of Ruddr outside the window, a notification or the icon by the clock:
/// on Wayland the window stays behind without it.
Future<void> giveWindowToken(String token) async {
  try {
    await _runner.invokeMethod<void>('token', token);
  } catch (error, stack) {
    reportError(error, stack, 'while giving the window its token');
  }
}

/// A Linux desktop's notifications (platform.md, *Linux's own*), asked of
/// the desktop's own service over D-Bus
/// (https://specifications.freedesktop.org/notification-spec/latest/):
/// Windows' own words, and a click anywhere on one opens it.
///
/// It stands beside flutter_local_notifications, whose Linux part can do
/// neither of these (8.0.2, A405): give the window the token a click
/// brings, without which it stays behind on Wayland; and take down one
/// whose time was up, which KDE keeps in its history.
final class LinuxNotifications
    implements SystemNotifications, ClosedNote, HandsOverNotifications {
  /// Hears the clicks on its own, and on those the version before handed over
  /// among the arguments it was [startedWith] ([handedOver]).
  LinuxNotifications({
    this._session = DBusClient.session,
    List<String> startedWith = const [],
  }) {
    for (final arg in startedWith) {
      final handed = _handed.firstMatch(arg);
      if (handed == null) continue;
      final id = int.parse(handed[1]!);
      if (notifiedOf(handed[2]) case final call?) {
        _shown[id] = call;
      } else if (closedPickOf(handed[2]) != null) {
        _closed = id;
      }
    }
    _service = _start();
  }

  /// One handed over: the desktop's id for it, then what it keeps.
  static final _handed = RegExp(
    '^${HandsOverNotifications.flag}'
    r'(\d+):(.*)$',
  );

  @override
  List<String> get handedOver => [
    for (final MapEntry(key: id, value: call) in _shown.entries)
      '${HandsOverNotifications.flag}$id:${notifiedPayload(call)}',
    if (_closed case final id?)
      '${HandsOverNotifications.flag}$id:${closedPayload(ClockPick.open)}',
  ];

  final DBusClient Function() _session;

  static const _name = 'org.freedesktop.Notifications';

  /// The desktop's service once it answered; null on a desktop with none,
  /// where the next call asks again, as the desktop may bring its own up
  /// after Ruddr as you log in. The app's start never waits for it.
  Future<DBusRemoteObject?>? _service;

  /// Whether the log said that the desktop has none.
  var _saidNone = false;

  /// Whether the service reads a body as markup.
  var _readsMarkup = false;

  /// The call and item of each notification the desktop has, by the desktop's
  /// id.
  final _shown = <int, NotifiedCall>{};

  /// The D-Bus notification service has no list of delivered notifications.
  /// The app can still take down those its previous process handed over.
  @override
  Future<List<NotifiedCall>> showing() async => _shown.values.toList();

  /// The token of the click under way.
  String? _token;

  final _opened = StreamController<OpenedCall>.broadcast();

  @override
  Stream<OpenedCall> get opened => _opened.stream;

  Future<DBusRemoteObject?> _start() async {
    final client = _session();
    try {
      final service = DBusRemoteObject(
        client,
        name: _name,
        path: DBusObjectPath('/org/freedesktop/Notifications'),
      );
      final can = await service.callMethod(
        _name,
        'GetCapabilities',
        const [],
        replySignature: DBusSignature('as'),
      );
      _readsMarkup = can.returnValues.single.asStringArray().contains(
        'body-markup',
      );
      // One stream for all three signals, so they come in their order.
      DBusSignalStream(client, sender: _name, interface: _name).listen(_hear);
      return service;
    } catch (error) {
      if (!_saidNone) {
        _saidNone = true;
        debugPrint(
          'This desktop shows no notifications, so no call shows while another '
          'app is in front: $error',
        );
      }
      unawaited(client.close().catchError((Object _) {}));
      return null;
    }
  }

  void _hear(DBusSignal signal) {
    switch ((signal.name, signal.values)) {
      case ('ActivationToken', [DBusUint32(value: final id), final token])
          when _own(id) || _shown.containsKey(id):
        _token = token.asString();
      case ('ActionInvoked', [DBusUint32(value: final id), final action])
          when _own(id):
        unawaited(_pick(action.asString()));
      case ('ActionInvoked', [DBusUint32(value: final id), _]):
        if (_shown[id] case final call?) {
          unawaited(_open((call: call.id, item: call.item)));
        }
      // One whose time was up may stay in the desktop's history, until it's
      // taken down.
      case (
            'NotificationClosed',
            [DBusUint32(value: final id), DBusUint32(value: final why)],
          )
          when why != _timeWasUp:
        if (id == _closed) _closed = null;
        if (id == _notStarted) _notStarted = null;
        _shown.remove(id);
    }
  }

  static const _timeWasUp = 1;

  Future<void> _giveToken() async {
    final token = _token;
    _token = null;
    if (token != null) await giveWindowToken(token);
  }

  /// The first closing's notification, by the desktop's id, while it has it.
  int? _closed;

  /// The same, of the one that says a new version didn't start.
  int? _notStarted;

  /// Whether notification [id] is one of Ruddr's own, which no call has.
  bool _own(int id) => id == _closed || id == _notStarted;

  final _closedPicked = StreamController<ClockPick>.broadcast();

  @override
  Stream<ClockPick> get closedPicked => _closedPicked.stream;

  Future<void> _pick(String action) async {
    await _giveToken();
    _closedPicked.add(
      action == ClockPick.quit.name ? ClockPick.quit : ClockPick.open,
    );
  }

  @override
  Future<void> showClosed() =>
      _inTurn('as the desktop was to say Ruddr goes on', (service) async {
        _closed = await _notify(
          service,
          title: ClosedNote.title,
          // The desktops that show its icon have it at the bar's other end
          // from the clock, or beside it.
          body: "Its icon is in your desktop's bar. Quit is there too.",
          actions: {ClockPick.quit.name: ClockIcon.quit},
        );
      });

  @override
  Future<void> takeClosedDown() => _inTurn(
    'as the desktop was to take down that Ruddr goes on',
    (service) async {
      final id = _closed;
      _closed = null;
      if (id != null) await _takeDown(service, id);
    },
  );

  @override
  Future<void> showNotStarted(String? version) => _inTurn(
    "as the desktop was to say a new version didn't start",
    (service) async {
      _notStarted = await _notify(
        service,
        title: NotStarted.title(version),
        body: NotStarted.line,
      );
    },
  );

  @override
  Future<void> takeNotStartedDown() => _inTurn(
    "as the desktop was to take down that a new version didn't start",
    (service) async {
      final id = _notStarted;
      _notStarted = null;
      if (id != null) await _takeDown(service, id);
    },
  );

  /// Has the desktop show [title] over [body], which a click on it opens and
  /// each of [actions], by its name, says a button for: the desktop's id for
  /// it.
  Future<int> _notify(
    DBusRemoteObject service, {
    required String title,
    required String body,
    Map<String, String> actions = const {},
  }) async {
    final reply = await service.callMethod(_name, 'Notify', [
      const DBusString(appName),
      // It replaces none, and has no icon of its own.
      const DBusUint32(0),
      const DBusString(''),
      DBusString(title),
      DBusString(_readsMarkup ? escapedMarkup(body) : body),
      DBusArray.string([
        'default',
        'Open',
        for (final MapEntry(:key, :value) in actions.entries) ...[key, value],
      ]),
      DBusDict.stringVariant({}),
      // For as long as the desktop shows any.
      const DBusInt32(-1),
    ], replySignature: DBusSignature('u'));
    return reply.returnValues.single.asUint32();
  }

  Future<void> _takeDown(DBusRemoteObject service, int id) async {
    try {
      await service.callMethod(_name, 'CloseNotification', [
        DBusUint32(id),
      ], replySignature: DBusSignature(''));
    } on DBusMethodResponseException {
      // It's gone already.
    }
  }

  Future<void> _open(OpenedCall opened) async {
    await _giveToken();
    _opened.add(opened);
  }

  @override
  Future<void> show(Call call, {ChatNames chats = ChatNames.none}) =>
      _inTurn('as the desktop was to show a notification', (service) async {
        final id = await _notify(
          service,
          title: call.heading,
          body: notifiedTitle(call, chats: chats) ?? '',
        );
        _shown[id] = notifiedCallOf(call);
      });

  @override
  Future<void> remove(int call) =>
      _inTurn('as the desktop was to remove a notification', (service) async {
        final ids = [
          for (final MapEntry(:key, :value) in _shown.entries)
            if (value.id == call) key,
        ];
        for (final id in ids) {
          _shown.remove(id);
          await _takeDown(service, id);
        }
      });

  /// The last thing asked of the service, which the next one waits for: a
  /// call answered as it comes is taken down once it shows.
  Future<void> _last = Future.value();

  Future<void> _inTurn(
    String doing,
    Future<void> Function(DBusRemoteObject service) ask,
  ) => _last = _last.then((_) async {
    try {
      final service = await (_service ??= _start());
      service == null ? _service = null : await ask(service);
    } catch (error, stack) {
      reportError(error, stack, doing);
    }
  });
}
