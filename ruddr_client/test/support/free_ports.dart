/// Ports a test names before anything binds them (L648), for the client's
/// tests, the app's and the server's alike: it imports Dart's own libraries
/// alone, so each imports it by its path.
library;

import 'dart:collection';
import 'dart:io';

/// The ports it names from, below every system's own range, which starts at
/// 32768 on Linux and at 49152 on macOS and Windows: the system hands a
/// port of its range to any connection and any bind of port 0, so one named
/// from there could be taken before its test binds it. Above Serverpod's
/// defaults, 8080 to 8082, which other projects hold, and Ruddr's, 8740 to
/// 8744, which the owner's server holds.
const _from = 20000, _to = 30000;

/// How many ports one block of them has, its first the block's mark.
const _block = 100;

/// The marks this isolate holds, one for each block it has taken: held
/// until its process ends, when the system lets go of them, however it
/// ended.
final _marks = <ServerSocket>[];

/// The ports of this isolate's blocks it hasn't named yet.
final _left = Queue<int>();

/// [count] ports nothing listens on at 127.0.0.1, for a test that needs a
/// port's number before anything binds it, such as one a server comes up on
/// later, one that serves at two addresses, or one nobody answers on. A test
/// whose server can bind first binds port 0 and reads its port instead.
///
/// No connection and no bind of port 0 takes one meanwhile, as they stand
/// outside the system's range. No other test is given one, in this process
/// or another: each isolate names ports from blocks of its own, and holds a
/// block by listening on its first port, which the system lets one socket
/// do. So a block that's held is passed over for the next, and no port is
/// named twice.
Future<List<int>> freePorts(int count) async {
  final ports = <int>[];
  while (ports.length < count) {
    if (_left.isEmpty) _left.addAll(await _takeBlock());
    final port = _left.removeFirst();
    // One a program that is no test listens on is passed over too.
    final socket = await _listen(port);
    if (socket == null) continue;
    await socket.close();
    ports.add(port);
  }
  return ports;
}

/// The ports of the first block no other isolate or process holds, its mark
/// held from here on.
Future<List<int>> _takeBlock() async {
  for (var mark = _from; mark < _to; mark += _block) {
    final socket = await _listen(mark);
    if (socket == null) continue;
    _marks.add(socket);
    return [for (var port = mark + 1; port < mark + _block; port++) port];
  }
  throw StateError('Every block of ports from $_from to $_to is held.');
}

/// A socket listening on [port] of 127.0.0.1, or null where another does.
Future<ServerSocket?> _listen(int port) async {
  try {
    return await ServerSocket.bind(InternetAddress.loopbackIPv4, port);
  } on SocketException {
    return null;
  }
}
