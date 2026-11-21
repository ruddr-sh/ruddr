import 'package:flutter/foundation.dart';

/// What a chat's agent's live terminal tells as it is watched (S142;
/// shell.md, *The agent's live terminal*): its size first, then its output
/// from the screen it shows now on, a new size before the output drawn at
/// it, a drop and its watch again, and its end last, when its program
/// ends.
@immutable
sealed class TerminalEvent {
  const TerminalEvent();
}

/// Its size, in cells, which the output after it is drawn at.
final class TerminalSized extends TerminalEvent {
  const TerminalSized({required this.cols, required this.rows});

  final int cols;
  final int rows;

  @override
  bool operator ==(Object other) =>
      other is TerminalSized && other.cols == cols && other.rows == rows;

  @override
  int get hashCode => Object.hash(cols, rows);
}

/// Bytes for a terminal emulator, as its program printed them, colours and
/// all. The first paint its screen; one that starts with CAN (0x18) paints
/// it whole again, in place of what a slow app missed.
final class TerminalOutput extends TerminalEvent {
  const TerminalOutput(this.bytes);

  final Uint8List bytes;

  @override
  bool operator ==(Object other) =>
      other is TerminalOutput && listEquals(other.bytes, bytes);

  @override
  int get hashCode => Object.hashAll(bytes);
}

/// Its watch dropped, as when the server's connection went, and it is
/// watched again: what comes after it is the new watch's, from its size and
/// its screen painted whole.
final class TerminalDropped extends TerminalEvent {
  const TerminalDropped();

  @override
  bool operator ==(Object other) => other is TerminalDropped;

  @override
  int get hashCode => (TerminalDropped).hashCode;
}

/// Its program ended, after its last output: nothing more comes.
final class TerminalEnded extends TerminalEvent {
  const TerminalEnded();

  @override
  bool operator ==(Object other) => other is TerminalEnded;

  @override
  int get hashCode => (TerminalEnded).hashCode;
}
