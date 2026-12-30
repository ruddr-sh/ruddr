import 'dart:async';
import 'dart:io';
import 'dart:math' show min;

import 'package:flutter_test/flutter_test.dart' show addTearDown;
import 'package:ruddr_client/socket_pass.dart';

/// A phone's own network (mechanics only): all it reaches away from home goes
/// through it, each at a port of the network's own ([to]), so that the
/// network can go, change and come back while the relays, ruddr.sh and the
/// phone's PC stand. It ends as the test ends.
final class PhoneNetwork {
  final _ways = <int, ServerSocket>{};
  final _open = <Socket>{};

  /// Whether the phone has it.
  var _has = true;

  /// Done once its signal is back; none while it has one.
  Completer<void>? _signal;

  /// Which network it is, as the phone changes to another.
  var _which = 0;

  /// Where the phone finds 127.0.0.1's [port] over it.
  Future<int> to(int port) async {
    final way = _ways[port] ??= await _opens(port);
    return way.port;
  }

  /// [url], one of 127.0.0.1's, as the phone finds it over it.
  Future<String> urlOf(String url) async {
    final there = Uri.parse(url);
    return '${there.replace(port: await to(there.port))}';
  }

  /// The network goes, as in flight mode: each connection breaks at once, as
  /// does each the phone tries.
  void goes() {
    _has = false;
    _breaks();
  }

  /// Its signal goes, as in a lift: nothing passes, and nothing says so.
  void goesSilent() => _signal ??= Completer();

  /// It's back, as it was. What was sent without its signal passes as long
  /// again after, as TCP sends what's lost again at steps that double.
  void returns() {
    _has = true;
    _signal?.complete();
    _signal = null;
  }

  /// Nothing comes to the phone for [time], while what it sends still goes: done
  /// once all that waited comes.
  Future<void> bringsNothing(Duration time) async {
    final nothing = _nothingDown = Completer();
    await Future<void>.delayed(time);
    _nothingDown = null;
    nothing.complete();
  }

  Completer<void>? _nothingDown;

  /// It's slow from now on, as far from a mast, which holds all that comes
  /// each way in one line: it takes [bytesPerSecond] of it in all, whatever
  /// connection they're of, in the order they came, and brings each [later]. It
  /// takes no more of a connection than it carries in [_holds], as TCP has the
  /// one that sends wait: the rest stays with that one ([_holdsLittle]).
  void goesSlow({required int bytesPerSecond, required Duration later}) =>
      _slow = (bytesPerSecond: bytesPerSecond, later: later);

  ({int bytesPerSecond, Duration later})? _slow;

  /// When the last byte that came each way is through, by [_time].
  final _through = <_Way, Duration>{};
  final _time = Stopwatch()..start();

  /// [sends], each packet of it once it's through the line of its [way].
  Stream<List<int>> _inLine(Stream<List<int>> sends, _Way way) {
    late final StreamSubscription<List<int>> coming;
    var over = false;
    final line = StreamController<Future<List<int>>>(
      onCancel: () {
        over = true;
        return coming.cancel();
      },
    );
    // A socket gives all it holds at once, which may be far more than the line
    // does.
    Future<void> takes(List<int> bytes) async {
      final size = _slow == null ? bytes.length : _packet;
      for (var at = 0; at < bytes.length; at += size) {
        if (_waitsFor(way) case final wait? when wait > _holds) {
          await Future<void>.delayed(wait - _holds);
          if (over) return;
        }
        final packet = bytes.sublist(at, min(at + size, bytes.length));
        line.add(_carried(way, packet.length).then((_) => packet));
      }
    }

    coming = sends.listen(
      (bytes) => coming.pause(takes(bytes)),
      onError: line.addError,
      onDone: line.close,
    );
    return line.stream.asyncMap((packet) => packet);
  }

  /// How many bytes a packet carries on a slow network, and how long the line it
  /// holds takes to carry.
  static const _packet = 1400;
  static const _holds = Duration(seconds: 1);

  /// How long what came [way] last still takes on a slow network; null on one
  /// that isn't.
  Duration? _waitsFor(_Way way) => switch (_through[way]) {
    final through? when _slow != null => through - _time.elapsed,
    _ => null,
  };

  /// Until [bytes] that come [way] now are there.
  Future<void> _carried(_Way way, int bytes) async {
    final slow = _slow;
    if (slow == null) return;
    final now = _time.elapsed;
    final before = _through[way] ?? now;
    final through =
        (before > now ? before : now) +
        Duration(microseconds: bytes * 1000000 ~/ slow.bytesPerSecond);
    _through[way] = through;
    await Future<void>.delayed(through - now + slow.later);
  }

  /// The phone changes to another: nothing passes on what it opened before,
  /// and nothing says so.
  void changes() => _which++;

  void _breaks() {
    for (final socket in [..._open]) {
      socket.destroy();
    }
  }

  /// Until what's sent now [way] on a connection opened over network [which]
  /// passes: never, once the phone is on another.
  Future<void> _passes(int which, _Way way) async {
    if (_nothingDown case final nothing? when way == _Way.down) {
      await nothing.future;
    }
    if (_signal case final signal?) {
      final waited = Stopwatch()..start();
      await signal.future;
      await Future<void>.delayed(waited.elapsed);
    }
    if (which != _which) await Completer<void>().future;
  }

  /// Has the system hold little of what waits to be read on [socket]: left to
  /// itself, it has room for tens of MB, and a phone would be rid of a whole
  /// picture in a second. The rest waits at the phone, whose own system has
  /// little room too ([PhoneSockets]).
  static void _holdsLittle(Socket socket) =>
      // SO_RCVBUF, which Dart has no name for.
      _systemHolds(socket, 64 * 1024, option: Platform.isLinux ? 8 : 0x1002);

  Future<ServerSocket> _opens(int port) async {
    if (_ways.isEmpty) addTearDown(_breaks);
    final way = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(way.close);
    way.listen((phones) async {
      if (!_has) return phones.destroy();
      final which = _which;
      _open.add(phones);
      try {
        _holdsLittle(phones);
        await _passes(which, _Way.up);
        final there = await Socket.connect(InternetAddress.loopbackIPv4, port);
        _holdsLittle(there);
        await passBetween(
          _over(phones, which, _Way.up),
          _over(there, which, _Way.down),
        );
      } on SocketException {
        // Nothing answers there now.
        phones.destroy();
      } finally {
        _open.remove(phones);
      }
    });
    return way;
  }

  /// [socket]'s side of what passes over network [which], each packet once it
  /// passes, going [way].
  PassSide _over(Socket socket, int which, _Way way) {
    final side = socketSide(socket);
    return (
      sends: _inLine(side.sends, way).asyncMap((bytes) async {
        await _passes(which, way);
        return bytes;
      }),
      take: side.take,
      end: side.end,
      destroy: side.destroy,
    );
  }
}

/// The sockets a phone's isolate opens, on a system that holds a megabyte or two of
/// what waits to go on each, as a phone's does. This machine's took over 7 MB of a
/// picture at once: a slow network carries those for half a minute, in which the app
/// sees none of its bytes go, and gives its call up 20 s in.
final class PhoneSockets extends IOOverrides {
  @override
  Future<ConnectionTask<Socket>> socketStartConnect(
    dynamic host,
    int port, {
    dynamic sourceAddress,
    int sourcePort = 0,
  }) async {
    final connecting = await super.socketStartConnect(
      host,
      port,
      sourceAddress: sourceAddress,
      sourcePort: sourcePort,
    );
    return ConnectionTask.fromSocket(
      connecting.socket.then((socket) {
        // SO_SNDBUF, which Dart has no name for.
        _systemHolds(socket, 512 * 1024, option: Platform.isLinux ? 7 : 0x1001);
        return socket;
      }),
      connecting.cancel,
    );
  }
}

/// Has the system hold [bytes] of what waits on [socket], twice as many on Linux,
/// going the way that [option] says.
void _systemHolds(Socket socket, int bytes, {required int option}) =>
    socket.setRawOption(
      RawSocketOption.fromInt(RawSocketOption.levelSocket, option, bytes),
    );

/// The two ways a phone's network goes: from the phone, and to it.
enum _Way { up, down }
