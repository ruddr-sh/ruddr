import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:test/test.dart';

import '../../projects/support/folders.dart' show scratchFolder;

/// A Linux computer's own services on a bus of the test's (S892; mechanics
/// only): logind, UPower, and with [LinuxServices.desktop], GNOME's session and
/// its watch on who uses the computer. Each notes what's held of it. The bus is
/// dbus-daemon, as on any Linux: one in this process would keep a copy of each
/// lock's file open, so none would ever be let go of.
final class LinuxServices {
  LinuxServices._(this.address);

  /// Starts them on a new bus, on its battery when [battery] says so.
  static Future<LinuxServices> start({bool battery = false}) async {
    final folder = await scratchFolder('bus');
    final config = File('$folder/bus.conf');
    await config.writeAsString(_config.replaceFirst('PATH', '$folder/bus'));
    final bus = await Process.start('dbus-daemon', [
      '--config-file=${config.path}',
      '--nofork',
      '--print-address',
    ]);
    addTearDown(() async {
      bus.kill();
      await bus.exitCode;
    });
    unawaited(bus.stderr.drain<void>());
    final address = await bus.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first;
    final services = LinuxServices._(DBusAddress(address));
    final system = services._client();
    await system.requestName('org.freedesktop.login1');
    await system.registerObject(services.login);
    await system.requestName('org.freedesktop.UPower');
    services.power = StandInPower(battery);
    await system.registerObject(services.power);
    return services;
  }

  /// A bus that starts no service of this machine's.
  static const _config = '''
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <listen>unix:path=PATH</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*"/>
    <allow receive_sender="*"/>
    <allow own="*"/>
  </policy>
</busconfig>
''';

  final DBusAddress address;

  final login = StandInLogin();
  late final StandInPower power;
  final session = StandInSession();
  final uses = StandInUses();

  DBusClient _client() {
    final client = DBusClient(address);
    addTearDown(client.close);
    return client;
  }

  /// A connection to the bus, as the server makes its own.
  DBusClient connect() => DBusClient(address);

  /// GNOME's own connection, once it started.
  late DBusClient _desktop;

  /// GNOME's shell starts again, its session going on: what watched who uses
  /// the computer is new.
  Future<void> shellAgain() async {
    await _desktop.releaseName('org.gnome.Mutter.IdleMonitor');
    uses.startsAgain();
    await _desktop.requestName('org.gnome.Mutter.IdleMonitor');
  }

  /// GNOME starts, as you sign in.
  Future<void> desktop() async {
    final client = _desktop = _client();
    await client.registerObject(session);
    await client.registerObject(uses);
    await client.requestName('org.gnome.Mutter.IdleMonitor');
    await client.requestName('org.gnome.SessionManager');
  }
}

/// logind: each lock taken of it, by what it's on and its mode, while it's held.
final class StandInLogin extends DBusObject {
  StandInLogin() : super(DBusObjectPath('/org/freedesktop/login1'));

  static const _manager = 'org.freedesktop.login1.Manager';

  /// Whether it refuses each lock it's asked for.
  var refuses = false;

  /// The locks held now, as `idle block`.
  final held = <String>[];

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != _manager || call.name != 'Inhibit') {
      return DBusMethodErrorResponse.unknownMethod();
    }
    if (refuses) return DBusMethodErrorResponse.failed('no lock now');
    final lock = '${call.values[0].asString()} ${call.values[3].asString()}';
    held.add(lock);
    final pipe = await Pipe.create();
    // Its end is read as whoever has the other closes it, or ends.
    unawaited(pipe.read.drain<void>().whenComplete(() => held.remove(lock)));
    // Its own copy goes once the answer that carries the other is out.
    Timer.run(() => unawaited(pipe.write.close()));
    return DBusMethodSuccessResponse([
      DBusUnixFd(ResourceHandle.fromWritePipe(pipe.write)),
    ]);
  }

  /// It says that the computer goes to sleep, or that it woke.
  Future<void> prepares({required bool sleep}) =>
      emitSignal(_manager, 'PrepareForSleep', [DBusBoolean(sleep)]);
}

/// UPower: whether the computer runs on its battery.
final class StandInPower extends DBusObject {
  StandInPower(this._battery)
    : super(DBusObjectPath('/org/freedesktop/UPower'));

  static const _name = 'org.freedesktop.UPower';
  bool _battery;

  Future<void> goesOnBattery({required bool battery}) {
    _battery = battery;
    return emitPropertiesChanged(
      _name,
      changedProperties: {'OnBattery': DBusBoolean(battery)},
    );
  }

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async =>
      interface == _name && name == 'OnBattery'
      ? DBusGetPropertyResponse(DBusBoolean(_battery))
      : DBusMethodErrorResponse.unknownProperty();
}

/// GNOME's session: the flags of each hold on it, by its cookie.
final class StandInSession extends DBusObject {
  StandInSession() : super(DBusObjectPath('/org/gnome/SessionManager'));

  final held = <int, int>{};
  var _cookie = 0;

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    switch (call.name) {
      case 'Inhibit':
        held[++_cookie] = call.values[3].asUint32();
        return DBusMethodSuccessResponse([DBusUint32(_cookie)]);
      case 'Uninhibit':
        held.remove(call.values[0].asUint32());
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

/// Mutter's idle monitor: who asked to hear once nobody used the computer for
/// a while, and as somebody does again.
final class StandInUses extends DBusObject {
  StandInUses() : super(DBusObjectPath('/org/gnome/Mutter/IdleMonitor/Core'));

  static const _name = 'org.gnome.Mutter.IdleMonitor';
  final _unused = <int, Duration>{};
  final _used = <int>{};
  var _watch = 0;
  var _idle = Duration.zero;

  /// How many watches for nobody using it stand.
  int get watches => _unused.length;

  /// Whether a watch for the next key or pointer stands.
  bool get watchesUse => _used.isNotEmpty;

  /// It forgets each watch, as a shell that starts again.
  void startsAgain() {
    _unused.clear();
    _used.clear();
  }

  /// Nobody has used the computer for [time].
  Future<void> unusedFor(Duration time) async {
    final before = _idle;
    _idle = time;
    for (final MapEntry(key: watch, value: after) in {..._unused}.entries) {
      if (before < after && time >= after) await _fires(watch);
    }
  }

  /// Somebody presses a key.
  Future<void> used() async {
    _idle = Duration.zero;
    for (final watch in {..._used}) {
      _used.remove(watch);
      await _fires(watch);
    }
  }

  Future<void> _fires(int watch) =>
      emitSignal(_name, 'WatchFired', [DBusUint32(watch)]);

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    switch (call.name) {
      case 'AddIdleWatch':
        _unused[++_watch] = Duration(milliseconds: call.values[0].asUint64());
        return DBusMethodSuccessResponse([DBusUint32(_watch)]);
      case 'AddUserActiveWatch':
        _used.add(++_watch);
        return DBusMethodSuccessResponse([DBusUint32(_watch)]);
      case 'RemoveWatch':
        _unused.remove(call.values[0].asUint32());
        return DBusMethodSuccessResponse();
      case 'GetIdletime':
        return DBusMethodSuccessResponse([DBusUint64(_idle.inMilliseconds)]);
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}
