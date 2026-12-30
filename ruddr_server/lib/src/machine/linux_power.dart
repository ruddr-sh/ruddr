import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';

import '../tells_in_order.dart';
import 'awake_holder.dart';

/// A Linux machine, held by its own services, over D-Bus (S892; machine.md,
/// *Who holds it*): off the sleep that comes from nobody using it, and no
/// other, and never on its battery. No password is asked for any of it, and
/// all of it ends with the server, killed too, as its connections do.
///
/// - **logind's `idle` lock** keeps off a sleep of logind's own, where one is
///   set, as on a machine with no desktop. One with no logind sleeps by
///   nothing of the kind, so it counts as held.
/// - **GNOME**, Ubuntu's and Fedora's desktop, sleeps by itself and reads its
///   session's own list alone. Its session holds the `suspend` of a program
///   on it, and not `idle`, which would keep the screen on and unlocked.
///   Since systemd 257 a `suspend` held there refuses the Sleep you pick too,
///   so it's taken only while nobody uses the computer: from [unusedFor] with
///   no key or pointer, far before GNOME would sleep, until the next one.
/// - **UPower** says whether it runs on its battery.
/// - **It goes to sleep:** logind says so before it does, and waits for a lock
///   of its `delay` kind, at most five seconds as it's set. [goesToSleep]
///   runs in that time, and [woke] once it's back.
final class LinuxHolder implements AwakeHolder {
  LinuxHolder({
    required this.goesToSleep,
    required this.woke,
    DBusClient Function()? system,
    DBusClient Function()? session,
    Timer Function(Duration after, void Function() then)? timer,
    void Function(String message)? log,
  }) : _systemOf = system ?? DBusClient.system,
       _sessionOf = session ?? _sessionBus,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {}) {
    _step(_followLogind);
    _step(_followDesktop);
  }

  /// What's done as the computer goes to sleep, which it waits for.
  final Future<void> Function() goesToSleep;

  /// What's done once it woke.
  final void Function() woke;

  final DBusClient Function() _systemOf;
  final DBusClient Function() _sessionOf;
  final Timer Function(Duration after, void Function() then) _timer;
  final void Function(String message) _log;

  /// How long nobody has used the computer before its desktop is held.
  static const unusedFor = Duration(minutes: 1);

  /// How long after a service couldn't be asked it's asked again.
  static const asksAgain = Duration(minutes: 1);

  /// The most its services are given to answer.
  static const answersWithin = Duration(seconds: 10);

  static const _who = 'Ruddr';
  static const _why = 'Agents at work';
  static const _whyDelay = 'Tells your phone';

  final _changes = TellsInOrder<void>();
  final _subscriptions = <StreamSubscription<Object?>>[];
  DBusClient? _system;
  DBusClient? _session;

  var _wanted = false;
  var _onBattery = false;

  /// Whether logind is here, and GNOME's session; null before each was asked.
  bool? _logind;
  bool? _gnome;

  /// logind's locks, each held for as long as its file is open.
  RandomAccessFile? _idle;
  RandomAccessFile? _delay;

  /// GNOME's: the watch for nobody using the computer, the one for the next
  /// key, and the hold itself.
  int? _unusedWatch;
  int? _usedWatch;
  int? _suspend;

  /// What it does to its services, one step after another, and those that
  /// failed, each done again in [asksAgain].
  var _steps = Future<void>.value();
  final _undone = <Future<void> Function()>{};
  Timer? _again;
  var _closed = false;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  bool get onBattery => _onBattery;

  @override
  bool get held =>
      _wanted &&
      !_onBattery &&
      (_logind == false || _idle != null || !_fails(_followLogind)) &&
      (_gnome != true || _unusedWatch != null || !_fails(_followDesktop));

  /// Whether [follows], or what holds of it since, couldn't be done.
  bool _fails(Future<void> Function() follows) =>
      _undone.contains(follows) || _undone.contains(_square);

  @override
  void want(bool wanted) {
    if (wanted == _wanted) return;
    _wanted = wanted;
    _step(_square);
  }

  /// Where your session's bus is: as your session names it, else where
  /// systemd puts it, as for a server it starts before you sign in.
  static DBusClient _sessionBus() {
    final environment = Platform.environment;
    final address =
        environment['DBUS_SESSION_BUS_ADDRESS'] ??
        switch (environment['XDG_RUNTIME_DIR']) {
          final folder? when folder.isNotEmpty => 'unix:path=$folder/bus',
          _ => null,
        };
    return address == null
        ? DBusClient.session()
        : DBusClient(DBusAddress(address));
  }

  DBusRemoteObject get _login => DBusRemoteObject(
    _system!,
    name: 'org.freedesktop.login1',
    path: DBusObjectPath('/org/freedesktop/login1'),
  );

  DBusRemoteObject get _power => DBusRemoteObject(
    _system!,
    name: 'org.freedesktop.UPower',
    path: DBusObjectPath('/org/freedesktop/UPower'),
  );

  DBusRemoteObject get _desktop => DBusRemoteObject(
    _session!,
    name: _gnomeSession,
    path: DBusObjectPath('/org/gnome/SessionManager'),
  );

  DBusRemoteObject get _uses => DBusRemoteObject(
    _session!,
    name: _gnomeIdle,
    path: DBusObjectPath('/org/gnome/Mutter/IdleMonitor/Core'),
  );

  static const _gnomeSession = 'org.gnome.SessionManager';
  static const _gnomeIdle = 'org.gnome.Mutter.IdleMonitor';
  static const _loginManager = 'org.freedesktop.login1.Manager';

  /// Does [step] after those before it; one that fails is done again in
  /// [asksAgain], with whatever is wanted then.
  void _step(Future<void> Function() step) {
    _steps = _steps.then((_) async {
      if (_closed) return;
      try {
        await step().timeout(answersWithin);
        _undone.remove(step);
      } on Object catch (error) {
        if (_undone.isEmpty) _log('the computer\'s own services: $error');
        _undone.add(step);
        _again ??= _timer(asksAgain, () {
          _again = null;
          _undone.toList().forEach(_step);
        });
      }
      _tell();
    });
  }

  /// Follows logind from here on: its sleeps, each held for its word; and
  /// UPower once the system's bus answers.
  Future<void> _followLogind() async {
    // A connection that failed never comes back: the next try has its own.
    final system = _system ?? _systemOf();
    try {
      _logind = await system.nameHasOwner('org.freedesktop.login1');
    } on SocketException {
      // No services at all, as in a container, which sleeps by none.
      _logind = false;
      return;
    }
    _system ??= system;
    if (!_hearsPower) _step(_followPower);
    if (!_logind!) return;
    if (!_hearsSleeps) {
      _hearsSleeps = true;
      _subscriptions.add(
        DBusRemoteObjectSignalStream(
          object: _login,
          interface: _loginManager,
          name: 'PrepareForSleep',
          signature: DBusSignature('b'),
        ).listen(
          (signal) => _sleeps(signal.values.single.asBoolean()),
          onError: _unheard,
        ),
      );
    }
    _delay ??= await _lock('sleep', 'delay', _whyDelay);
    await _square();
  }

  var _hearsSleeps = false;

  /// Follows UPower from here on: whether the computer runs on its battery.
  Future<void> _followPower() async {
    if (!_hearsPower) {
      _hearsPower = true;
      _subscriptions.add(
        _power.propertiesChanged.listen((signal) {
          if (signal.changedProperties['OnBattery'] case final value?) {
            _battery(value.asBoolean());
          }
        }, onError: _unheard),
      );
    }
    try {
      final onBattery = await _power.getProperty(
        'org.freedesktop.UPower',
        'OnBattery',
      );
      _battery(onBattery.asBoolean());
    } on DBusMethodResponseException {
      // None here, as on a server: no battery either.
    }
  }

  var _hearsPower = false;

  /// Follows your desktop from here on: it comes as you sign in, and goes as
  /// you sign out.
  Future<void> _followDesktop() async {
    final session = _session ?? _sessionOf();
    final bool gnome;
    try {
      gnome =
          await session.nameHasOwner(_gnomeSession) &&
          await session.nameHasOwner(_gnomeIdle);
    } on SocketException {
      // No session of yours on this machine, so no desktop of yours.
      _gnome = false;
      return;
    }
    _session ??= session;
    if (!_hearsDesktop) {
      _hearsDesktop = true;
      _subscriptions.add(
        session.nameOwnerChanged.listen((event) {
          if (event.name == _gnomeSession) {
            // What was held of the one before went with it.
            _suspend = null;
            _step(_followDesktop);
          } else if (event.name == _gnomeIdle) {
            _unusedWatch = _usedWatch = null;
            _step(_followDesktop);
          }
        }, onError: _unheard),
      );
      // Asked again now that a change is heard, so none falls between.
      return _step(_followDesktop);
    }
    // Nothing would say that you're back, so nothing's held meanwhile.
    if (!gnome) {
      _gnome = false;
      return _letDesktopGo();
    }
    if (!_hearsUse) {
      _hearsUse = true;
      _subscriptions.add(
        DBusRemoteObjectSignalStream(
          object: _uses,
          interface: _gnomeIdle,
          name: 'WatchFired',
          signature: DBusSignature('u'),
        ).listen((signal) {
          final watch = signal.values.single.asUint32();
          // After the steps before it: Mutter's answer that names a watch may be
          // read behind the word that it fired.
          _step(() async => _fired(watch));
        }, onError: _unheard),
      );
    }
    // Only now, as a watch asked for before it's heard could fire unheard.
    _gnome = true;
    await _square();
  }

  var _hearsDesktop = false;
  var _hearsUse = false;

  /// A service that couldn't be listened to, or that said something else than
  /// it says it does: what's asked of it next says so.
  void _unheard(Object _) {}

  void _battery(bool onBattery) {
    if (onBattery == _onBattery) return;
    _onBattery = onBattery;
    _step(_square);
  }

  /// Holds, or lets go, as it's wanted now.
  Future<void> _square() async {
    final holds = _wanted && !_onBattery;
    if (_logind ?? false) {
      if (holds) {
        _idle ??= await _lock('idle', 'block', _why);
      } else {
        await _idle?.close();
        _idle = null;
      }
    }
    if (_gnome ?? false) {
      if (holds) {
        await _watchUse();
      } else {
        await _letDesktopGo();
        if (_unusedWatch case final watch?) {
          _unusedWatch = null;
          await _uses.callMethod(_gnomeIdle, 'RemoveWatch', [
            DBusUint32(watch),
          ], replySignature: DBusSignature(''));
        }
      }
    }
  }

  /// Watches for nobody using the computer, and holds the desktop now where
  /// nobody has for a while already, or lets go where somebody does.
  Future<void> _watchUse() async {
    if (_unusedWatch != null) return;
    _unusedWatch = await _watch('AddIdleWatch', [
      DBusUint64(unusedFor.inMilliseconds),
    ]);
    final unused = await _uses.callMethod(
      _gnomeIdle,
      'GetIdletime',
      [],
      replySignature: DBusSignature('t'),
    );
    if (unused.returnValues.single.asUint64() >= unusedFor.inMilliseconds) {
      await _holdDesktop();
    } else {
      await _letDesktopGo();
    }
  }

  /// Holds the desktop until the next key or pointer.
  Future<void> _holdDesktop() async {
    if (!_wanted || _onBattery) return;
    if (_suspend == null) {
      final held = await _desktop.callMethod(_gnomeSession, 'Inhibit', [
        const DBusString(_who),
        const DBusUint32(0),
        const DBusString(_why),
        const DBusUint32(_suspendFlag),
      ], replySignature: DBusSignature('u'));
      _suspend = held.returnValues.single.asUint32();
    }
    _usedWatch ??= await _watch('AddUserActiveWatch', const []);
  }

  /// A watch of Mutter's, [name]'s, by its id.
  Future<int> _watch(String name, List<DBusValue> values) async {
    final watch = await _uses.callMethod(
      _gnomeIdle,
      name,
      values,
      replySignature: DBusSignature('u'),
    );
    return watch.returnValues.single.asUint32();
  }

  /// gnome-session's flag for what suspends the computer, and nothing else:
  /// `GSM_INHIBITOR_FLAG_SUSPEND`.
  static const _suspendFlag = 4;

  Future<void> _letDesktopGo() async {
    final held = _suspend;
    if (held == null) return;
    _suspend = null;
    await _desktop.callMethod(_gnomeSession, 'Uninhibit', [
      DBusUint32(held),
    ], replySignature: DBusSignature(''));
  }

  /// Somebody uses the computer again, or nobody has for a while, as [watch]
  /// says; one of a shell that's gone says nothing.
  void _fired(int watch) {
    if (watch == _unusedWatch) {
      _step(_holdDesktop);
    } else if (watch == _usedWatch) {
      _usedWatch = null;
      _step(_letDesktopGo);
    }
  }

  /// A lock of logind's on [what], of [mode], open for as long as it's held.
  Future<RandomAccessFile> _lock(String what, String mode, String why) async {
    final lock = await _login.callMethod(_loginManager, 'Inhibit', [
      DBusString(what),
      const DBusString(_who),
      DBusString(why),
      DBusString(mode),
    ], replySignature: DBusSignature('h'));
    return lock.returnValues.single.asUnixFd().toFile();
  }

  /// logind says that the computer goes to sleep, or that it woke.
  void _sleeps(bool now) {
    if (_closed) return;
    if (!now) {
      woke();
      _step(_followLogind);
      return;
    }
    unawaited(
      goesToSleep().whenComplete(() async {
        final delay = _delay;
        _delay = null;
        await delay?.close();
      }),
    );
  }

  void _tell() {
    if (!_changes.isClosed) _changes.add(null);
  }

  @override
  Future<void> close() async {
    _closed = true;
    _again?.cancel();
    await _steps;
    await _idle?.close();
    await _delay?.close();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    // Its session's holds and watches go as its connection does.
    await _session?.close();
    await _system?.close();
    await _changes.close();
  }
}
