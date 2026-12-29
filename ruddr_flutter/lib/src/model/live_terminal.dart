import 'package:flutter/foundation.dart';

import 'chat.dart' show AgentKind, ChatId;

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
  const TerminalEnded({this.at, this.restarted = false});

  /// When it ended, as hc tells it of one that ended before this watch
  /// opened; null for one that ends now.
  final DateTime? at;

  /// Whether its PC's restart ended it, as hc tells it, rather than its
  /// program or you: hc then keeps no screen of it.
  final bool restarted;

  @override
  bool operator ==(Object other) =>
      other is TerminalEnded && other.at == at && other.restarted == restarted;

  @override
  int get hashCode => Object.hash(TerminalEnded, at, restarted);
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

/// Which terminal a view watches (terminal.md): a chat's agent's, a
/// terminal of yours its door shows ([ChatTerminal]), or a subscription's
/// sign-in ([SignInTerminal]). [chat] is the chat a link in it opens from;
/// none for a sign-in's.
@immutable
sealed class TerminalOf {
  const TerminalOf();

  ChatId? get chat;
}

/// Chat [chat]'s agent's live terminal (S142, A124).
final class AgentTerminal extends TerminalOf {
  const AgentTerminal(this.chat);

  @override
  final ChatId chat;

  @override
  bool operator ==(Object other) =>
      other is AgentTerminal && other.chat == chat;

  @override
  int get hashCode => Object.hash(AgentTerminal, chat);
}

/// The terminal of yours at [address] in hc, as chat [chat]'s door shows
/// it (S378; terminal.md, *A chat's own terminals*).
final class YourTerminal extends TerminalOf {
  const YourTerminal(this.address, {required this.chat});

  final String address;

  @override
  final ChatId chat;

  @override
  bool operator ==(Object other) =>
      other is YourTerminal && other.address == address && other.chat == chat;

  @override
  int get hashCode => Object.hash(YourTerminal, address, chat);
}

/// The terminal of a new subscription's sign-in of [agent]'s (S411;
/// subscriptions.md, *Grok's subscriptions*), as Add shows it: its
/// program's login, run by the server under a new login file. Each Add
/// opened is an [attempt] of its own, a sign-in of its own.
final class SignInTerminal extends TerminalOf {
  const SignInTerminal(this.agent, {required this.attempt});

  final AgentKind agent;
  final int attempt;

  @override
  ChatId? get chat => null;

  @override
  bool operator ==(Object other) =>
      other is SignInTerminal &&
      other.agent == agent &&
      other.attempt == attempt;

  @override
  int get hashCode => Object.hash(SignInTerminal, agent, attempt);
}

/// A terminal of yours, started from a chat (S378; terminal.md, *A chat's
/// own terminals*): a login shell in hc, its team's, which is never an
/// agent. Ruddr reads nothing on its screen, only what hc reports of it.
@immutable
class ChatTerminal {
  const ChatTerminal({
    required this.address,
    required this.chat,
    required this.name,
    required this.startedAt,
    this.running = true,
    this.endedAt,
    this.printing = false,
    this.printedAt,
    this.unseen = false,
  });

  /// Its address in hc, as `t7`: its id, for its view and its ×.
  final String address;

  /// The team's chat it's listed under, the coordinator's, whichever of
  /// the team's chats started it.
  final ChatId chat;

  /// What runs in it: its title, as hc reports it, else its command, as
  /// its tab names it.
  final String name;

  /// Whether its shell still runs. One that ended stays, its last screen
  /// kept, until its × closes it.
  final bool running;

  /// When hc started it.
  final DateTime startedAt;

  /// When its shell ended, as hc reports it; null while it runs.
  final DateTime? endedAt;

  /// Whether it's printing now: from a print until it printed nothing for
  /// a few seconds, as the server's watch of its output sees it (S393).
  final bool printing;

  /// When it last printed, as the server's watch of its output saw it: as
  /// it started printing, then as it turned quiet; null when no server saw
  /// it print.
  final DateTime? printedAt;

  /// Whether it printed since you last looked at it, which its tab's dot,
  /// its chat's door's and its project's Terminals' say.
  final bool unseen;

  @override
  bool operator ==(Object other) =>
      other is ChatTerminal &&
      other.address == address &&
      other.chat == chat &&
      other.name == name &&
      other.running == running &&
      other.startedAt == startedAt &&
      other.endedAt == endedAt &&
      other.printing == printing &&
      other.printedAt == printedAt &&
      other.unseen == unseen;

  @override
  int get hashCode => Object.hash(
    address,
    chat,
    name,
    running,
    startedAt,
    endedAt,
    printing,
    printedAt,
    unseen,
  );

  @override
  String toString() => 'ChatTerminal($address, $name)';
}
