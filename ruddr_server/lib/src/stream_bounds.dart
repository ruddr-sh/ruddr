import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:ruddr_client/socket_pass.dart';
import 'package:serverpod/serverpod.dart';

/// Bounds what one message to a server holds on its method streams' WebSocket
/// (S962; SPEC §15), as the Wi-Fi listener's: a longer one ends its connection
/// before it's held whole. dart:io joins a message's parts whatever they come
/// to, and Serverpod asks who calls only once it has read one, so anybody on
/// your network could fill the server's memory with a single message.
///
/// dart:io has no such limit to set, so each connection's bytes are read here
/// on their way to it ([over]): the head of its first request, and where that
/// one opens the streams, the messages after it. Each goes on as it was read
/// here, whole, inflated and in one frame, so dart:io makes of it nothing else.
///
/// A connection opens the streams with its first request or not at all
/// ([hold]), as dart:io's own clients do, on a connection of its own.
final class StreamBounds {
  StreamBounds({this.most = mostInMessage, void Function(String message)? log})
    : _log = log ?? ((_) {});

  /// The most bytes a message holds, unless it's told otherwise: more than any
  /// app of Ruddr's sends. The largest is what you paste in a chat's terminal,
  /// which goes in one, in base64, so 768 KB of text do. The next is what an app
  /// holds of its chats as it opens their list again, some 200 bytes for each.
  static const mostInMessage = 1024 * 1024 + 1024;

  /// The most bytes a message holds.
  final int most;

  final void Function(String message) _log;

  /// The header that says a request was read here, and what this run's says,
  /// which nobody else can.
  static const _mark = 'x-ruddr-bounded';
  final _marked = base64Url.encode(
    List.generate(24, (_) => Random.secure().nextInt(256)),
  );

  /// Whether it has said why it ended one: once is enough to see that it was one
  /// of ours, and never a caller's to fill the log with.
  var _said = false;

  /// [connection] as its server is to read it.
  Socket over(Socket connection) => SocketBringing(
    connection,
    Stream.eventTransformed(
      connection,
      (sink) => _Reader(
        sink,
        most: most,
        mark: ascii.encode('$_mark: $_marked\r\n'),
        ended: (why) {
          if (_said) return;
          _said = true;
          _log('a stream\'s connection was ended: $why');
        },
      ),
    ),
  );

  /// Has [server], whose connections come [over] this, open streams on those
  /// alone whose messages are read here.
  void hold(Server server) => server.addMiddleware(
    (next) =>
        (request) async => switch (await next(request)) {
          WebSocketUpgrade()
              when !(request.headers[_mark]?.contains(_marked) ?? false) =>
            Response.badRequest(
              body: Body.fromString(
                'The streams open on their own connection.',
              ),
            ),
          final result => result,
        },
  );
}

/// What a [_Reader] reads of its connection.
enum _Reads {
  /// The head of its first request.
  head,

  /// Calls, which go on as they come.
  calls,

  /// The messages after a request that opened the streams.
  messages,

  /// No more of it, after a message that ended it.
  nothing,
}

/// Reads a connection's bytes on their way to dart:io's server ([_out]).
final class _Reader implements EventSink<Uint8List> {
  _Reader(
    this._out, {
    required this.most,
    required this.mark,
    required this.ended,
  });

  final EventSink<Uint8List> _out;
  final int most;

  /// The line that marks a head read here.
  final List<int> mark;

  /// Told why it ended the connection.
  final void Function(String why) ended;

  var _reads = _Reads.head;

  @override
  void add(Uint8List bytes) {
    switch (_reads) {
      case _Reads.head:
        _readHead(bytes);
      case _Reads.calls:
        _out.add(bytes);
      case _Reads.messages:
        _readFrames(bytes);
      case _Reads.nothing:
        break;
    }
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _out.addError(error, stackTrace);

  @override
  void close() {
    if (_reads == _Reads.nothing) return;
    if (_reads == _Reads.head && _head.isNotEmpty) _passes();
    _out.close();
  }

  /// What a request that opens the streams starts with.
  static final _opens = ascii.encode('GET /v1/websocket');

  /// The most it holds of a head to find its end: far more than a client of ours
  /// sends.
  static const _mostInHead = 16 * 1024;

  static const _cr = 13;
  static const _lf = 10;

  /// The head of the first request, as far as it came.
  final _head = <int>[];

  void _readHead(Uint8List bytes) {
    var at = _head.length;
    _head.addAll(bytes);
    for (var i = 0; i < _head.length && i < _opens.length; i++) {
      if (_head[i] != _opens[i]) return _passes();
    }
    for (; at < _head.length; at++) {
      if (_head[at] != _lf) continue;
      // dart:io ends a line, and so a head, at a line feed alone too: what comes
      // that way opens no stream, or the two would end the head apart.
      if (_head[at - 1] != _cr) return _passes();
      if (_head[at - 2] != _lf) continue;
      final line = _head.indexOf(_lf) + 1;
      _out.add(
        Uint8List.fromList([
          ..._head.take(line),
          ...mark,
          ..._head.getRange(line, at + 1),
        ]),
      );
      final rest = Uint8List.fromList(_head.sublist(at + 1));
      _head.clear();
      _reads = _Reads.messages;
      return _readFrames(rest);
    }
    if (_head.length > _mostInHead) _passes();
  }

  /// Its first request opens no stream: all of it goes on as it comes.
  void _passes() {
    _reads = _Reads.calls;
    _out.add(Uint8List.fromList(_head));
    _head.clear();
  }

  // The kinds of frame (RFC 6455, 5.2), and the codes a connection is ended with
  // (7.4.1).
  static const _continues = 0x0;
  static const _binary = 0x2;
  static const _closes = 0x8;
  static const _pong = 0xa;
  static const _brokenRules = 1002;
  static const _tooBig = 1009;

  /// The most a frame that isn't a message's holds (RFC 6455, 5.5).
  static const _mostInControl = 125;

  /// The start of the frame it's in: its kind, its length and its mask, [_got]
  /// bytes of it read, all of it once it's [_inside].
  final _start = Uint8List(14);
  var _got = 0;
  var _inside = false;

  /// How much of what the frame holds is read, and is left.
  var _taken = 0;
  var _left = 0;

  /// The kind of the message under way, whether it comes compressed, and what
  /// it holds so far; no kind between two.
  int? _message;
  var _compressed = false;
  final _holds = BytesBuilder();

  /// What a frame that isn't a message's holds so far: one may come between two
  /// of a message's.
  final _control = BytesBuilder();

  /// What a compressed message is inflated with: each may lean on those before
  /// it (RFC 7692, 7.2.2).
  late final _inflater = RawZLibFilter.inflateFilter(raw: true);

  /// What each compressed message is sent without (RFC 7692, 7.2.1).
  static final _tail = Uint8List.fromList(const [0, 0, 0xff, 0xff]);

  bool get _isControl => _start[0] & 0x08 != 0;

  /// How many bytes the frame's length takes after its second.
  int get _lengthBytes => switch (_start[1] & 0x7f) {
    126 => 2,
    127 => 8,
    _ => 0,
  };

  void _readFrames(Uint8List bytes) {
    for (var at = 0; at < bytes.length && _reads == _Reads.messages;) {
      if (!_inside) {
        _start[_got++] = bytes[at++];
        if (_got < 2 || _got < 6 + _lengthBytes) continue;
        _begins();
      } else {
        // Never a sum with a length its caller gave, which can wrap below zero.
        final part = min(bytes.length - at, _left);
        _takes(Uint8List.sublistView(bytes, at, at + part));
        at += part;
      }
      if (_reads == _Reads.messages && _inside && _left == 0) _ends();
    }
  }

  /// The frame's start is read: whether it may come, and is let in.
  void _begins() {
    final lengthBytes = _lengthBytes;
    final length = switch (ByteData.sublistView(_start)) {
      final start when lengthBytes == 2 => start.getUint16(2),
      final start when lengthBytes == 8 => start.getInt64(2),
      _ => _start[1] & 0x7f,
    };
    final kind = _start[0] & 0x0f;
    final keepsRules =
        _start[0] & 0x30 == 0 &&
        _start[1] & 0x80 != 0 &&
        length >= 0 &&
        (_isControl
            ? kind <= _pong && _isLast && length <= _mostInControl
            : kind <= _binary && (kind == _continues) == (_message != null));
    if (!keepsRules) {
      return _end(_brokenRules, 'it broke the rules of a WebSocket');
    }
    if (!_isControl) {
      if (kind != _continues) {
        _message = kind;
        _compressed = _start[0] & 0x40 != 0;
      }
      if (!_compressed && length > most - _holds.length) return _isTooBig();
    }
    _inside = true;
    _taken = 0;
    _left = length;
  }

  /// Whether the frame is its message's last.
  bool get _isLast => _start[0] & 0x80 != 0;

  /// [part] of the frame comes, under its mask.
  void _takes(Uint8List part) {
    final mask = 2 + _lengthBytes;
    final read = Uint8List(part.length);
    for (var i = 0; i < part.length; i++) {
      read[i] = part[i] ^ _start[mask + (_taken++ & 3)];
    }
    _left -= part.length;
    if (_isControl) {
      _control.add(read);
    } else if (_compressed) {
      _inflates(read);
    } else {
      _holds.add(read);
    }
  }

  /// Adds what [part] of a compressed message inflates to, no further than the
  /// message may go.
  void _inflates(Uint8List part) {
    try {
      _inflater.process(part, 0, part.length);
      for (
        var out = _inflater.processed();
        out != null;
        out = _inflater.processed()
      ) {
        if (_holds.length + out.length > most) return _isTooBig();
        _holds.add(out);
      }
    } on FormatException {
      _end(_brokenRules, 'a compressed message couldn\'t be read');
    }
  }

  /// The frame is read whole.
  void _ends() {
    _inside = false;
    _got = 0;
    if (_isControl) {
      return _gives(_start[0] & 0x0f, _control.takeBytes());
    }
    if (!_isLast) return;
    if (_compressed) _inflates(_tail);
    if (_reads == _Reads.nothing) return;
    _gives(_message!, _holds.takeBytes());
    _message = null;
  }

  /// Gives a message, or a frame of its own, of [kind] on in one frame, as a
  /// client's: its mask of zeros changes nothing.
  void _gives(int kind, List<int> holds) {
    final length = holds.length;
    final start = ByteData(14)..setUint8(0, 0x80 | kind);
    final int lengthBytes;
    if (length < 126) {
      lengthBytes = 0;
      start.setUint8(1, 0x80 | length);
    } else if (length <= 0xffff) {
      lengthBytes = 2;
      start
        ..setUint8(1, 0x80 | 126)
        ..setUint16(2, length);
    } else {
      lengthBytes = 8;
      start
        ..setUint8(1, 0x80 | 127)
        ..setUint64(2, length);
    }
    _out.add(
      (BytesBuilder(copy: false)
            ..add(Uint8List.sublistView(start, 0, 6 + lengthBytes))
            ..add(holds))
          .takeBytes(),
    );
  }

  void _isTooBig() => _end(_tooBig, 'a message held more than $most bytes');

  /// Ends the connection with [code], as though its caller had: dart:io answers
  /// a close with the same code, so the caller hears [why], and lets go of it.
  void _end(int code, String why) {
    _reads = _Reads.nothing;
    _holds.clear();
    _gives(_closes, [code >> 8, code & 0xff, ...ascii.encode(why)]);
    _out.close();
    ended(why);
  }
}
