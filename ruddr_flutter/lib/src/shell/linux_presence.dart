import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';

import 'pc_presence.dart';

/// A Linux desktop's presence, over D-Bus: how long since its last input,
/// from the desktop itself, and whether its screen is locked, from logind,
/// which GNOME and KDE both tell. What a desktop doesn't tell counts you
/// there, and the app's log says so once.
final class LinuxPresence implements PcPresence {
  LinuxPresence({
    this._session = DBusClient.session,
    this._system = DBusClient.system,
  });

  final DBusClient Function() _session;
  final DBusClient Function() _system;

  // Opened as they're first read, where an address that can't be is one
  // more desktop that doesn't tell.
  late final DBusClient _sessionBus = _session();
  late final DBusClient _systemBus = _system();

  @override
  Duration get idle => _idle;
  var _idle = Duration.zero;

  @override
  bool get locked => _locked;
  var _locked = false;

  /// The reading under way, which a second one waits for.
  Future<void>? _reading;

  @override
  Future<void> refresh() =>
      _reading ??= _read().whenComplete(() => _reading = null);

  Future<void> _read() async {
    final (idle, locked) = await (_readIdle(), _readLocked()).wait;
    _idle = idle ?? Duration.zero;
    _locked = locked ?? false;
  }

  /// Who tells the milliseconds since the last input, the first that
  /// answers: GNOME's Mutter, Cinnamon's Muffin, and KDE's screen locker,
  /// which refuses on Wayland (kscreenlocker's `interface.cpp`). Each is
  /// asked only while it runs: asking starts no one's screen saver.
  static const _tellIdle = [
    (
      'org.gnome.Mutter.IdleMonitor',
      '/org/gnome/Mutter/IdleMonitor/Core',
      'GetIdletime',
    ),
    (
      'org.cinnamon.Muffin.IdleMonitor',
      '/org/cinnamon/Muffin/IdleMonitor/Core',
      'GetIdletime',
    ),
    (
      'org.freedesktop.ScreenSaver',
      '/org/freedesktop/ScreenSaver',
      'GetSessionIdleTime',
    ),
  ];

  Future<Duration?> _readIdle() async {
    for (final (name, path, method) in _tellIdle) {
      try {
        final reply = await _sessionBus.callMethod(
          destination: name,
          path: DBusObjectPath(path),
          interface: name,
          name: method,
          noAutoStart: true,
        );
        switch (reply.returnValues) {
          case [DBusUint64(:final value)] || [DBusUint32(:final value)]:
            return Duration(milliseconds: value);
        }
      } catch (_) {
        // This one isn't here, or doesn't tell.
      }
    }
    _lacks(
      'how long since your last input, so you count as at this PC while '
      'the window has the focus',
    );
    return null;
  }

  Future<bool?> _readLocked() async {
    try {
      // The caller's session, or, for an app its desktop starts outside
      // one, its user's on the screen.
      final session = DBusRemoteObject(
        _systemBus,
        name: 'org.freedesktop.login1',
        path: DBusObjectPath('/org/freedesktop/login1/session/auto'),
      );
      final hint = await session.getProperty(
        'org.freedesktop.login1.Session',
        'LockedHint',
      );
      return hint.asBoolean();
    } catch (_) {
      _lacks('whether the screen is locked');
      return null;
    }
  }

  final _said = <String>{};

  /// Says once in the app's log that the desktop doesn't tell [what].
  void _lacks(String what) {
    if (_said.add(what)) debugPrint("This desktop doesn't tell $what.");
  }
}
