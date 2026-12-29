/// Bytes passed both ways between two sockets, unread: the server's localhost
/// proxy's tunnel (S375) and the Windows app's Wi-Fi relay (A310) pass a
/// connection on through it, and the server's Anywhere endpoint passes a
/// QUIC stream on to a socket through [passBetween] (S479). Apart from the
/// client's main library, as it reads `dart:io`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Passes [a]'s bytes, or [aSends] in their place where [a]'s first ones
/// were read already, to [b], and [b]'s to [a], until both end, then ends
/// both. A side that ends ends what it sends to; one that breaks breaks
/// the other.
Future<void> passBothWays(
  Socket a,
  Socket b, {
  Stream<List<int>>? aSends,
}) => passBetween(socketSide(a, sends: aSends), socketSide(b));

/// One side of a pass ([passBetween]): the bytes it [sends], and its half
/// that takes the other side's, which [take] fills until they end and
/// [end] then ends; [destroy] breaks it whole.
typedef PassSide = ({
  Stream<List<int>> sends,
  Future<void> Function(Stream<List<int>> bytes) take,
  Future<void> Function() end,
  void Function() destroy,
});

/// [socket] as a side of a pass: its bytes, or [sends] in their place
/// where its first ones were read already.
PassSide socketSide(Socket socket, {Stream<List<int>>? sends}) => (
  sends: sends ?? socket,
  take: socket.addStream,
  end: socket.close,
  destroy: socket.destroy,
);

/// Passes [a]'s bytes to [b], and [b]'s to [a], as [passBothWays] passes
/// a socket's, for any two sides: until both end, then destroys both. A
/// side that ends ends what it sends to; one that breaks breaks the
/// other.
Future<void> passBetween(PassSide a, PassSide b) async {
  await Future.wait([_pipe(a.sends, b), _pipe(b.sends, a)]);
  a.destroy();
  b.destroy();
}

/// [from]'s bytes to [to] until [from] ends, which ends [to]'s half; one
/// that breaks breaks [to].
Future<void> _pipe(Stream<List<int>> from, PassSide to) async {
  try {
    await to.take(from);
    await to.end();
  } on Object {
    to.destroy();
  }
}

/// A connection that brings the bytes it's given, and is its socket's in all
/// else: its first ones again and then the rest, where they were read
/// already (the server's localhost proxy), or each as the phone hears it
/// (its https; A597). dart:io gives a socket it detaches from its server
/// the same shape.
final class SocketBringing extends Stream<Uint8List> implements Socket {
  SocketBringing(this._socket, this._incoming);

  final Socket _socket;
  final Stream<Uint8List> _incoming;

  @override
  StreamSubscription<Uint8List> listen(
    void Function(Uint8List bytes)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _incoming.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  Encoding get encoding => _socket.encoding;

  @override
  set encoding(Encoding value) => _socket.encoding = value;

  @override
  void write(Object? object) => _socket.write(object);

  @override
  void writeln([Object? object = '']) => _socket.writeln(object);

  @override
  void writeCharCode(int charCode) => _socket.writeCharCode(charCode);

  @override
  void writeAll(Iterable<dynamic> objects, [String separator = '']) =>
      _socket.writeAll(objects, separator);

  @override
  void add(List<int> data) => _socket.add(data);

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _socket.addError(error, stackTrace);

  @override
  Future<dynamic> addStream(Stream<List<int>> stream) =>
      _socket.addStream(stream);

  @override
  void destroy() => _socket.destroy();

  @override
  Future<dynamic> flush() => _socket.flush();

  @override
  Future<dynamic> close() => _socket.close();

  @override
  Future<dynamic> get done => _socket.done;

  @override
  int get port => _socket.port;

  @override
  InternetAddress get address => _socket.address;

  @override
  InternetAddress get remoteAddress => _socket.remoteAddress;

  @override
  int get remotePort => _socket.remotePort;

  @override
  bool setOption(SocketOption option, bool enabled) =>
      _socket.setOption(option, enabled);

  @override
  Uint8List getRawOption(RawSocketOption option) =>
      _socket.getRawOption(option);

  @override
  void setRawOption(RawSocketOption option) => _socket.setRawOption(option);
}
