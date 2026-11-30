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

/// Its size, in cells, which the output after it is drawn at, and whether
/// it's narrower than the agent's screen's readers need, which the view
/// says (S228; terminal.md, *Its size*).
final class TerminalSized extends TerminalEvent {
  const TerminalSized({
    required this.cols,
    required this.rows,
    this.narrow = false,
  });

  final int cols;
  final int rows;
  final bool narrow;

  @override
  bool operator ==(Object other) =>
      other is TerminalSized &&
      other.cols == cols &&
      other.rows == rows &&
      other.narrow == narrow;

  @override
  int get hashCode => Object.hash(cols, rows, narrow);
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

/// What a view of a chat's agent's live terminal tells as it watches it
/// (S228; terminal.md, *Its size*): its size first, as it opens, and again
/// as it changes; how much of the output it has drawn; and what you type
/// in it, from the view that holds your keys.
@immutable
sealed class TerminalViewEvent {
  const TerminalViewEvent();
}

/// The view's size, in cells at its font: the terminal takes the narrowest
/// open view's.
final class TerminalViewSized extends TerminalViewEvent {
  const TerminalViewSized({required this.cols, required this.rows});

  final int cols;
  final int rows;

  @override
  bool operator ==(Object other) =>
      other is TerminalViewSized && other.cols == cols && other.rows == rows;

  @override
  int get hashCode => Object.hash(cols, rows);
}

/// How many bytes of the watch's output the view has drawn, in all.
final class TerminalDrawn extends TerminalViewEvent {
  const TerminalDrawn(this.count);

  final int count;

  @override
  bool operator ==(Object other) =>
      other is TerminalDrawn && other.count == count;

  @override
  int get hashCode => count.hashCode;
}

/// Bytes you typed, as a terminal sends a key press or a paste, in the
/// program's modes (terminal.md, *Your keys reach the program as bytes*).
final class TerminalTyped extends TerminalViewEvent {
  const TerminalTyped(this.bytes);

  final Uint8List bytes;

  @override
  bool operator ==(Object other) =>
      other is TerminalTyped && listEquals(other.bytes, bytes);

  @override
  int get hashCode => Object.hashAll(bytes);
}
