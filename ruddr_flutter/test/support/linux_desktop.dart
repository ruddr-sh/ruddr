import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/shell/clock_icon.dart';
import 'package:ruddr_flutter/src/shell/goes_on_closed.dart';
import 'package:ruddr_flutter/src/shell/linux_notifications.dart';
import 'package:ruddr_flutter/src/shell/linux_presence.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart' show ChatNames;
import 'package:ruddr_flutter/src/shell/pc_presence.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';

/// Who on a desktop tells how long since its last input, as each names
/// itself on D-Bus.
enum IdleTeller {
  /// GNOME's Mutter, in 64 bits.
  gnome(
    'org.gnome.Mutter.IdleMonitor',
    '/org/gnome/Mutter/IdleMonitor/Core',
    'GetIdletime',
  ),

  /// KDE's screen locker on X11, in 32 bits.
  kde(
    'org.freedesktop.ScreenSaver',
    '/org/freedesktop/ScreenSaver',
    'GetSessionIdleTime',
  ),

  /// KDE's screen locker on Wayland, which is there and refuses.
  kdeOnWayland(
    'org.freedesktop.ScreenSaver',
    '/org/freedesktop/ScreenSaver',
    'GetSessionIdleTime',
  );

  const IdleTeller(this.name_, this.path, this.method);

  final String name_;
  final String path;
  final String method;
}

/// How long the app may take to hear a click on it, on a machine that's busy,
/// before the test fails.
const hangs = Duration(minutes: 1);

/// What a notification says: its [title] over its [body].
typedef LinuxNotification = ({String title, String body});

/// A Linux desktop as an app meets it over D-Bus, on a session bus and a
/// system bus of the test's own: its notifications' service, who tells its
/// idle time, and logind's session, each there or not.
///
/// A widget test's clock stands still, and a bus answers in real time: what
/// the app asks of it runs in real time ([_InRealTime]), and [answer] waits
/// for all of it.
class LinuxDesktop {
  LinuxDesktop._(this._tester, this._time);

  final WidgetTester _tester;
  final _InRealTime _time;

  late final DBusServer _session;
  late final DBusServer _system;
  late final DBusAddress _sessionAddress;
  late final DBusAddress _systemAddress;
  final _clients = <DBusClient>[];

  /// The notifications' service, on a desktop with one.
  _Notifications? _notifications;

  /// How long since its last input.
  var idle = Duration.zero;

  /// Whether its screen is locked.
  var locked = false;

  /// The tokens the app's window was given, in order, by the runner's
  /// channel.
  final tokens = <Object?>[];

  /// What it shows, or keeps in its history.
  Iterable<LinuxNotification> get shown =>
      _notifications?.shown.values ?? const [];

  /// Starts a desktop that shows notifications when [notifies], tells its
  /// idle time by [idle], if anyone does, and whether it's locked when
  /// [tellsLock].
  static Future<LinuxDesktop> start(
    WidgetTester tester, {
    required bool notifies,
    required IdleTeller? idle,
    required bool tellsLock,
  }) async {
    final desktop = LinuxDesktop._(tester, _InRealTime());
    await tester.runAsync(() async {
      desktop._time.zone = Zone.current;
      desktop._session = DBusServer();
      desktop._system = DBusServer();
      desktop._sessionAddress = await desktop._session.listenAddress(
        DBusAddress.unix(dir: Directory.systemTemp),
      );
      desktop._systemAddress = await desktop._system.listenAddress(
        DBusAddress.unix(dir: Directory.systemTemp),
      );
      if (notifies) await desktop._notifies();
      if (idle != null) {
        await desktop._serve(idle.name_, _Idle(idle, desktop), desktop.session);
      }
      if (tellsLock) {
        await desktop._serve(
          'org.freedesktop.login1',
          _Login(desktop),
          desktop.system,
        );
      }
    });
    const runner = MethodChannel('ruddr/notifications');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(runner, (call) async {
      if (call.method == 'token') desktop.tokens.add(call.arguments);
      return null;
    });
    addTearDown(() async {
      messenger.setMockMethodCallHandler(runner, null);
      await tester.runAsync(desktop._close);
    });
    return desktop;
  }

  /// Brings its notifications' service up, on a desktop started with none.
  Future<void> bringsUpNotifications() => _tester.runAsync(_notifies);

  Future<void> _notifies() async {
    final service = _notifications = _Notifications();
    await _serve(_Notifications.name, service, session);
  }

  /// A connection to its session's bus, as an app opens one.
  DBusClient session() => _connect(_sessionAddress);

  /// A connection to its system's bus.
  DBusClient system() => _connect(_systemAddress);

  DBusClient _connect(DBusAddress address) {
    final client = DBusClient(address);
    _clients.add(client);
    return client;
  }

  Future<void> _serve(
    String name,
    DBusObject object,
    DBusClient Function() bus,
  ) async {
    final client = bus();
    await client.registerObject(object);
    await client.requestName(name);
  }

  Future<void> _close() async {
    for (final client in _clients) {
      await client.close();
    }
    await _session.close();
    await _system.close();
  }

  /// The app's notifications on it.
  late SystemNotifications notifications = _time.run(
    () => _RealTimeNotifications(LinuxNotifications(session: session), _time),
  );

  /// Its presence, as the app reads it.
  late final PcPresence presence = _time.run(
    () => _RealTimePresence(
      LinuxPresence(session: session, system: system),
      _time,
    ),
  );

  /// Starts the next version's, [startedWith] what the one before gave it,
  /// until it hears the desktop.
  Future<void> startsNext({required List<String> startedWith}) =>
      _tester.runAsync(() async {
        final next = LinuxNotifications(
          session: session,
          startedWith: startedWith,
        );
        notifications = _RealTimeNotifications(next, _time);
        // What it's asked waits until it listens, and the bus answers its ping
        // once it knows so.
        await next.remove(0);
        await _clients.last.ping();
      });

  /// Lets it answer all that the app asked of it, and the app hear it.
  Future<void> answer() async {
    await _tester.idle();
    await _tester.runAsync(_time.settle);
    await _tester.idle();
  }

  /// The one that says Ruddr goes on, closed.
  ClosedNote get closedNote => notifications as ClosedNote;

  /// Picks [action], a button's name or `default` for a click on it, on the
  /// notification called [title].
  Future<void> pick(String title, String action, {required String token}) =>
      _tester.runAsync(() async {
        final heard = closedNote.closedPicked.first.timeout(hangs);
        await _notifications!.click(title, token: token, action: action);
        await heard;
      });

  /// Clicks the notification of [call], as GNOME tells the app: the token
  /// for its window, then the click, then that it's gone.
  Future<void> click(Call call, {required String token}) async {
    await _tester.runAsync(() async {
      final heard = notifications.opened.first.timeout(hangs);
      await _notifications!.click(call.heading, token: token);
      await heard;
    });
    await _tester.idle();
  }

  /// Has the time of [call]'s notification run out, after which it stays in
  /// the desktop's history.
  Future<void> expire(Call call) async {
    await _tester.runAsync(() async {
      await _notifications!.expire(call.heading);
      // Each connection hears what the bus sent it in its order: once the
      // service's own answers, the bus has the signal, and once the app's
      // does, so has the app.
      await _notifications!.client!.ping();
      for (final client in _clients) {
        await client.ping();
      }
    });
    await _tester.idle();
  }
}

/// What the app asks of a real bus, run in real time.
class _InRealTime {
  late final Zone zone;
  final _asked = <Future<void>>[];

  T run<T>(T Function() ask) => zone.run(ask);

  Future<void> ask(Future<void> Function() ask) {
    final asked = zone.run(ask);
    _asked.add(asked);
    return asked;
  }

  Future<void> settle() async {
    while (_asked.isNotEmpty) {
      await _asked.removeLast();
    }
  }
}

class _RealTimeNotifications
    implements SystemNotifications, ClosedNote, HandsOverNotifications {
  _RealTimeNotifications(this._of, this._time);

  final LinuxNotifications _of;
  final _InRealTime _time;

  @override
  Future<void> show(Call call, {ChatNames chats = ChatNames.none}) =>
      _time.ask(() => _of.show(call, chats: chats));

  @override
  Future<List<NotifiedCall>> showing() => _of.showing();

  @override
  Future<void> remove(int id) => _time.ask(() => _of.remove(id));

  @override
  Stream<OpenedCall> get opened => _of.opened;

  @override
  Future<void> showClosed() => _time.ask(_of.showClosed);

  @override
  Future<void> takeClosedDown() => _time.ask(_of.takeClosedDown);

  @override
  Future<void> showNotStarted(String? version) =>
      _time.ask(() => _of.showNotStarted(version));

  @override
  Future<void> takeNotStartedDown() => _time.ask(_of.takeNotStartedDown);

  @override
  Stream<ClockPick> get closedPicked => _of.closedPicked;

  @override
  List<String> get handedOver => _of.handedOver;
}

class _RealTimePresence implements PcPresence {
  _RealTimePresence(this._of, this._time);

  final PcPresence _of;
  final _InRealTime _time;

  @override
  Duration? get idle => _of.idle;

  @override
  bool get locked => _of.locked;

  @override
  Future<void> refresh() => _time.ask(_of.refresh);
}

/// A desktop's notifications' service, which reads a body as markup, as
/// GNOME's and KDE's do.
class _Notifications extends DBusObject {
  _Notifications() : super(DBusObjectPath('/org/freedesktop/Notifications'));

  static const name = 'org.freedesktop.Notifications';

  final shown = <int, LinuxNotification>{};
  var _last = 0;

  int _idOf(String title) =>
      shown.entries.singleWhere((each) => each.value.title == title).key;

  Future<void> click(
    String title, {
    required String token,
    String action = 'default',
  }) async {
    final id = _idOf(title);
    await _tell('ActivationToken', [DBusUint32(id), DBusString(token)]);
    await _tell('ActionInvoked', [DBusUint32(id), DBusString(action)]);
    shown.remove(id);
    await _tell('NotificationClosed', [DBusUint32(id), const DBusUint32(2)]);
  }

  Future<void> expire(String title) =>
      _tell('NotificationClosed', [DBusUint32(_idOf(title)), DBusUint32(1)]);

  Future<void> _tell(String signal, List<DBusValue> values) =>
      emitSignal(name, signal, values);

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    switch ((call.name, call.values)) {
      case ('GetCapabilities', _):
        return DBusMethodSuccessResponse([
          DBusArray.string(['actions', 'body', 'body-markup']),
        ]);
      case (
            'Notify',
            [
              _,
              _,
              _,
              DBusString(value: final title),
              DBusString(value: final body),
              final actions,
              _,
              _,
            ],
          )
          when actions.asStringArray().contains('default'):
        shown[++_last] = (title: title, body: body);
        return DBusMethodSuccessResponse([DBusUint32(_last)]);
      case ('CloseNotification', [DBusUint32(value: final id)]):
        if (shown.remove(id) == null) {
          return DBusMethodErrorResponse.failed('No such notification');
        }
        await _tell('NotificationClosed', [
          DBusUint32(id),
          const DBusUint32(3),
        ]);
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

class _Idle extends DBusObject {
  _Idle(this._teller, this._desktop) : super(DBusObjectPath(_teller.path));

  final IdleTeller _teller;
  final LinuxDesktop _desktop;

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != _teller.name_ || call.name != _teller.method) {
      return DBusMethodErrorResponse.unknownMethod();
    }
    final idle = _desktop.idle.inMilliseconds;
    return switch (_teller) {
      IdleTeller.gnome => DBusMethodSuccessResponse([DBusUint64(idle)]),
      IdleTeller.kde => DBusMethodSuccessResponse([DBusUint32(idle)]),
      IdleTeller.kdeOnWayland => DBusMethodErrorResponse.notSupported(),
    };
  }
}

/// The session logind keeps for whoever asks.
class _Login extends DBusObject {
  _Login(this._desktop)
    : super(DBusObjectPath('/org/freedesktop/login1/session/auto'));

  final LinuxDesktop _desktop;

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async =>
      interface == 'org.freedesktop.login1.Session' && name == 'LockedHint'
      ? DBusGetPropertyResponse(DBusBoolean(_desktop.locked))
      : DBusMethodErrorResponse.unknownProperty();
}
