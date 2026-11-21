import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:serverpod/serverpod.dart' show Session;

import '../generated/protocol.dart';
import '../serial.dart';
import '../timing/call_timing.dart';

/// Only the app speaks for the owner (SPEC §20, Only the app speaks for
/// you; D18): the calls that speak or answer for them, a message, keys, a
/// decision's answer, a note or a write on a page, a question on the state,
/// an Allow, how and when a page's notes go and a waiting one's delete
/// (S81), and your seeing a chat (S82), carry no token, so the server
/// refuses them when an agent's process makes them.
///
/// The process is the connection's peer on this machine, found as `ss -p`
/// finds it: the client end's socket in `net/tcp` and `net/tcp6` under
/// [proc], then the process that holds that socket. An agent's process
/// carries `RUDDR_AGENT` in its environment, which every agent's launch sets
/// (§8) and its commands inherit, or `COMMAND_AGENT` from before the rename
/// (§7.4). A peer that isn't on this machine, that can't be found, or that
/// carries neither is the app's: Windows' forwarding and the phone's
/// `tailscale serve` come that way, through processes not the server's
/// user's.
final class OwnerVoice {
  OwnerVoice({this.proc = '/proc', void Function(String message)? log})
    : _log = log ?? ((_) {});

  /// Where the kernel's process and socket tables are read.
  final String proc;

  final void Function(String message) _log;

  /// The refusal's words: what an agent uses instead.
  static const refusal =
      'that\'s the owner\'s voice: use `ruddr agent send chat:<n>`';

  /// The one path of every call that writes in your voice (S155): refuses
  /// it when an agent's process made it ([check]), then runs [write], whose
  /// refusals all come before its reply, and replies once what it writes
  /// is stored. What it hands on with [afterReply], what can't refuse it,
  /// as summing a row again and telling its watchers, or following a main,
  /// runs after that reply, after what earlier calls handed on, in order;
  /// one that fails is logged.
  Future<T> speak<T>(Session session, Future<T> Function() write) async {
    await check(session);
    final after = _After(_log);
    try {
      return await runZoned(write, zoneValues: {_After.key: after});
    } finally {
      // What it stored before a later failure is told too.
      after.handOn();
    }
  }

  /// Refuses [session]'s call when an agent's process made it, its peer
  /// read once, for this call alone. A call with no connection, as a
  /// test's, is the app's.
  ///
  /// Throws [AgentException] `unauthorized` with [refusal].
  Future<void> check(Session session) async {
    final info = session.request?.connectionInfo;
    if (info == null) return;
    if (await CallTiming.timed(
      CallPart.voice,
      () => fromAgent(
        remote: info.remote.address.bytes,
        remotePort: info.remote.port,
        localPort: info.localPort,
      ),
    )) {
      _log('refused a call that speaks for the owner from an agent\'s process');
      throw AgentException(kind: AgentErrorKind.unauthorized, message: refusal);
    }
  }

  /// Whether the peer of a connection from [remote], its address's bytes in
  /// network order, at [remotePort], to this server's [localPort], is an
  /// agent's process on this machine. Read off the server's event loop.
  Future<bool> fromAgent({
    required Uint8List remote,
    required int remotePort,
    required int localPort,
  }) async {
    if (!_isLoopback(remote) || remotePort <= 0 || localPort <= 0) {
      return false;
    }
    final proc = this.proc;
    try {
      // The socket tables are short: only a socket of the server's user
      // takes the scan of its processes, on an isolate of its own.
      final sockets = socketsOf(proc, port: remotePort, serverPort: localPort);
      if (sockets.isEmpty) return false;
      return await Isolate.run(() => markedHolder(proc, sockets));
    } on Object catch (error) {
      _log('could not read a call\'s peer: $error');
      return false;
    }
  }

  /// Runs [job] after the reply of the call in your voice running now
  /// (S155; [speak]), in the turn of [serial] when given, as a service's
  /// lock; outside one, as for an agent's call, it runs now, and is done
  /// when the returned future is, in the turn the caller holds already.
  /// So does a job of work the call started that goes on after its reply,
  /// as a review following its branch: its reply went already.
  static Future<void> afterReply(
    FutureOr<void> Function() job, {
    Serial? serial,
  }) {
    final after = Zone.current[_After.key] as _After?;
    if (after == null || after.handed) return Future.sync(job);
    after.jobs.add(serial == null ? job : () => serial.run(() async => job()));
    return Future.value();
  }

  /// The reply of the call in your voice running now, while it hasn't
  /// gone ([speak]); null outside one, and once it has.
  static Future<void>? get _replying {
    final after = Zone.current[_After.key] as _After?;
    return after == null || after.handed ? null : after.replied;
  }

  static bool _isLoopback(Uint8List bytes) {
    final List<int> v4;
    if (bytes.length == 4) {
      v4 = bytes;
    } else if (bytes.length == 16 &&
        bytes.take(10).every((byte) => byte == 0) &&
        bytes[10] == 0xff &&
        bytes[11] == 0xff) {
      v4 = bytes.sublist(12);
    } else {
      return InternetAddress.fromRawAddress(bytes).isLoopback;
    }
    return v4[0] == 127;
  }
}

/// What a call in your voice hands on to run after its reply (S155).
final class _After {
  _After(this._log);

  static const key = #ruddr.afterReply;

  /// What the calls handed on, one after another, in the order they came.
  static final _queue = Serial();

  final void Function(String message) _log;
  final jobs = <FutureOr<void> Function()>[];

  /// Whether its call has replied: what its zone hands on from then, as
  /// work it started that goes on, runs at once.
  var handed = false;

  final _replied = Completer<void>();

  /// Done once its call's reply has gone.
  Future<void> get replied => _replied.future;

  /// Starts what was handed on once the reply has gone: on the event
  /// loop's next turn, outside the call's zone.
  void handOn() {
    handed = true;
    final due = [...jobs];
    jobs.clear();
    Zone.root.run(() {
      Timer.run(() {
        _replied.complete();
        for (final job in due) {
          unawaited(
            _queue.run(() async {
              try {
                await job();
              } on Object catch (error, stack) {
                _log('could not finish after a reply: $error\n$stack');
              }
            }),
          );
        }
      });
    });
  }
}

/// What a service tells its watchers of its writes (S155), in the order
/// they were stored: a write in your voice tells once its call has replied
/// ([OwnerVoice.speak]); any other at once, unless what a write before it
/// tells still waits, and then after that. A watcher joining, its snapshot
/// read in the writes' turn, joins in the same order: it's told each write
/// its snapshot doesn't hold, and none it does.
final class ToldInOrder {
  ToldInOrder({void Function(String message)? log}) : _log = log ?? ((_) {});

  final void Function(String message) _log;
  Future<void> _last = Future.value();
  var _waiting = 0;

  /// Runs [tell] in its place in the order: now, or once what's before it
  /// was told and, in your voice, once its call has replied. One that
  /// fails later is logged.
  void tell(void Function() tell) {
    final replied = OwnerVoice._replying;
    if (replied == null && _waiting == 0) {
      tell();
      return;
    }
    _waiting++;
    final before = _last;
    _last = Zone.root.run(() async {
      try {
        await before;
        await replied;
        tell();
      } on Object catch (error, stack) {
        _log('could not tell the watchers: $error\n$stack');
      } finally {
        _waiting--;
      }
    });
  }
}

/// The sockets under [proc] that may be an agent's client end of a
/// loopback connection from [port] to [serverPort], as `socket:[<inode>]`:
/// those in `net/tcp` and `net/tcp6` whose local port is [port] and remote
/// port [serverPort], both on loopback, owned by the server's user, the
/// user `self` under [proc] runs as. A socket another user owns, as
/// Windows' forwarding's, root's, is no agent's: the agents run as the
/// server's user.
Set<String> socketsOf(
  String proc, {
  required int port,
  required int serverPort,
}) {
  final user = _userOf('$proc/self/status');
  final inodes = <String>{};
  for (final table in ['net/tcp', 'net/tcp6']) {
    final List<String> lines;
    try {
      lines = File('$proc/$table').readAsLinesSync();
    } on FileSystemException {
      continue;
    }
    for (final line in lines.skip(1)) {
      final fields = line.trim().split(RegExp(r'\s+'));
      if (fields.length < 10) continue;
      if (_portOf(fields[1]) == port &&
          _portOf(fields[2]) == serverPort &&
          _onLoopback(fields[1]) &&
          _onLoopback(fields[2]) &&
          (user == null || fields[7] == user) &&
          fields[9] != '0') {
        inodes.add('socket:[${fields[9]}]');
      }
    }
  }
  return inodes;
}

/// Whether a process under [proc] holding one of [sockets] carries an
/// agent's marker in its environment, as `ss -p` finds a socket's process:
/// each process's open files, read where they can be; another user's are
/// passed over.
bool markedHolder(String proc, Set<String> sockets) {
  for (final process in Directory(proc).listSync(followLinks: false)) {
    final pid = process.path.split('/').last;
    if (int.tryParse(pid) == null) continue;
    List<FileSystemEntity> fds;
    try {
      fds = Directory('$proc/$pid/fd').listSync(followLinks: false);
    } on FileSystemException {
      continue;
    }
    final holds = fds.any((fd) {
      try {
        return sockets.contains(Link(fd.path).targetSync());
      } on FileSystemException {
        return false;
      }
    });
    if (holds && _carriesMarker('$proc/$pid/environ')) return true;
  }
  return false;
}

/// The real user id a process `status` file at [path] names, as `net/tcp`
/// writes a socket's owner; null when it can't be read.
String? _userOf(String path) {
  try {
    for (final line in File(path).readAsLinesSync()) {
      if (line.startsWith('Uid:')) {
        return line.substring(4).trim().split(RegExp(r'\s+')).first;
      }
    }
  } on FileSystemException {
    return null;
  }
  return null;
}

/// The port of a `net/tcp` address, `0100007F:2224`.
int? _portOf(String address) {
  final colon = address.lastIndexOf(':');
  return colon < 0
      ? null
      : int.tryParse(address.substring(colon + 1), radix: 16);
}

/// Whether a `net/tcp` or `net/tcp6` address, its hex in the kernel's
/// order (each 32-bit word little-endian), is on loopback: 127.x.x.x, ::1,
/// or ::ffff:127.x.x.x.
bool _onLoopback(String address) {
  final colon = address.lastIndexOf(':');
  final hex = colon < 0 ? address : address.substring(0, colon);
  final bytes = <int>[];
  for (var word = 0; word + 8 <= hex.length; word += 8) {
    for (var at = word + 6; at >= word; at -= 2) {
      final byte = int.tryParse(hex.substring(at, at + 2), radix: 16);
      if (byte == null) return false;
      bytes.add(byte);
    }
  }
  return switch (bytes.length) {
    4 => bytes[0] == 127,
    16 =>
      bytes.take(15).every((byte) => byte == 0) && bytes[15] == 1 ||
          bytes.take(10).every((byte) => byte == 0) &&
              bytes[10] == 0xff &&
              bytes[11] == 0xff &&
              bytes[12] == 127,
    _ => false,
  };
}

/// Whether the environment at [path], its variables NUL-separated, carries
/// an agent's marker with a value.
bool _carriesMarker(String path) {
  final List<int> bytes;
  try {
    bytes = File(path).readAsBytesSync();
  } on FileSystemException {
    return false;
  }
  for (final variable in String.fromCharCodes(bytes).split('\u0000')) {
    for (final marker in const ['RUDDR_AGENT=', 'COMMAND_AGENT=']) {
      if (variable.startsWith(marker) && variable.length > marker.length) {
        return true;
      }
    }
  }
  return false;
}
