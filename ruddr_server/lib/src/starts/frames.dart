import 'dart:math' show max;
import 'dart:typed_data';

/// What a frame between the server and its spawner says (S546; [Starts]),
/// by its byte on the wire: the server's asks, then the spawner's answers.
enum FrameKind {
  /// Start a command: its executable, arguments, environment and folder,
  /// as JSON.
  start(1),

  /// Bytes for a command's stdin, as they are.
  input(2),

  /// Close a command's stdin.
  close(3),

  /// Send a command a signal: its number, 4 bytes.
  signal(4),

  /// Let a command's stdout or stderr give that many more bytes: the
  /// stream, by its frame's kind's byte, [out] or [err], then the count,
  /// 4 bytes ([outputAhead], and the one read of dart:io's it may take
  /// past it).
  more(5),

  /// Stop reading a command's stdout or stderr, its reader gone, so the
  /// command meets a closed pipe, as dart:io's own does: the stream, by
  /// its frame's kind's byte.
  drop(6),

  /// A command started: its pid, 4 bytes.
  started(11),

  /// A command couldn't start: the ProcessException's message and code, as
  /// JSON.
  failed(12),

  /// Bytes a command wrote to its stdout, as they are.
  out(13),

  /// Bytes a command wrote to its stderr, as they are.
  err(14),

  /// A command ended, its output all given before: its exit code, 4 bytes,
  /// negative for a signal's, as dart:io gives it.
  exit(15);

  const FrameKind(this.byte);

  final int byte;

  /// The kind whose byte is [byte], or null for one no kind has.
  static FrameKind? of(int byte) => _byByte[byte];

  static final _byByte = {for (final kind in values) kind.byte: kind};
}

/// How many bytes of a command's stdout, and of its stderr, the spawner
/// reads ahead of what the server's reader took (S546): it reads no more
/// until the server gives it more ([FrameKind.more]), which it does as
/// its reader takes them, so a reader that pauses holds the command at
/// its pipe, as dart:io's does. Past it, the spawner takes at most one of
/// dart:io's reads, which goes on while the pipe refills, up to 4 MiB,
/// so a held reader's command can give that much more into the server,
/// once, before it waits at its pipe (L501). The spawner reads none
/// before the server's reader listens, as dart:io reads none, and all
/// that's left once the command ended, or the server's frames did, which
/// let none go on after.
const outputAhead = 1 << 18;

/// One frame: its [kind], the [id] of the command it's of, and its
/// [payload].
typedef Frame = ({FrameKind kind, int id, Uint8List payload});

/// The bytes of a frame of [kind] for the command [id], with [payload]:
/// its length after the length's own 4 bytes, its kind's byte, its id in
/// 4 bytes, then the payload as it is, so a command's bytes cross as bytes.
Uint8List frameOf(FrameKind kind, int id, [List<int> payload = const []]) {
  final bytes = Uint8List(_head + payload.length);
  ByteData.sublistView(bytes)
    ..setUint32(0, _head - 4 + payload.length)
    ..setUint8(4, kind.byte)
    ..setUint32(5, id);
  bytes.setRange(_head, bytes.length, payload);
  return bytes;
}

/// The 4 bytes of [value], as a signal's frame, a pid's and an exit's
/// carry it.
Uint8List intBytes(int value) =>
    Uint8List(4)..buffer.asByteData().setInt32(0, value);

/// The number [payload] holds, as [intBytes] wrote it, from its byte
/// [at].
int intOf(Uint8List payload, [int at = 0]) =>
    ByteData.sublistView(payload).getInt32(at);

/// A [FrameKind.more] frame's payload: the [stream], [FrameKind.out] or
/// [FrameKind.err], and how many more [bytes] it may give.
Uint8List moreOf(FrameKind stream, int bytes) => Uint8List(5)
  ..[0] = stream.byte
  ..buffer.asByteData().setInt32(1, bytes);

/// The frames [bytes] holds, each once it has come whole, however its
/// bytes were cut.
///
/// Throws [FormatException] for a kind no frame has, and for bytes that end
/// inside a frame.
Stream<Frame> framesOf(Stream<List<int>> bytes) async* {
  var held = Uint8List(1 << 16);
  var start = 0;
  var end = 0;
  await for (final chunk in bytes) {
    if (end + chunk.length > held.length) {
      final kept = end - start;
      final next = kept + chunk.length > held.length
          ? Uint8List(max(held.length * 2, kept + chunk.length))
          : held;
      next.setRange(0, kept, held, start);
      held = next;
      start = 0;
      end = kept;
    }
    held.setRange(end, end + chunk.length, chunk);
    end += chunk.length;
    while (end - start >= 4) {
      final view = ByteData.sublistView(held, start, end);
      final length = view.getUint32(0);
      if (end - start < 4 + length) break;
      final kind = FrameKind.of(view.getUint8(4));
      if (kind == null) {
        throw FormatException('no frame is of kind ${view.getUint8(4)}');
      }
      yield (
        kind: kind,
        id: view.getUint32(5),
        payload: Uint8List.fromList(
          Uint8List.sublistView(held, start + _head, start + 4 + length),
        ),
      );
      start += 4 + length;
    }
    if (start == end) start = end = 0;
  }
  if (end > start) throw const FormatException('the bytes end inside a frame');
}

/// A frame's bytes before its payload: its length, kind and id.
const _head = 9;
