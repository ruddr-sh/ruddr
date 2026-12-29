import 'package:flutter/foundation.dart';
import 'package:ruddr_client/message_words.dart' show ChipKind;

import 'agents.dart';
import 'chat.dart';
import 'thread.dart' show imageTokens;

// What a chip in your words names, which a message's words read too
// (A386).
export 'package:ruddr_client/message_words.dart' show ChipKind;

// What a box's $, / and # list, and what a pick makes (A175; shortcuts.md):
// the skills and commands a chat's agent lists itself (S230), and the
// chips your words carry to it.

/// A skill, a command or a file you picked in your words (S230's
/// MessageChip): the part of the words that go from [start] to [end], in
/// UTF-16 code units, which the server writes in the agent's own form, and
/// what it names, [value]: the skill's or the command's name with no mark,
/// or the file's path, from its project's top, or from `~/` or `/`.
@immutable
class MessageChip {
  const MessageChip({
    required this.kind,
    required this.start,
    required this.end,
    required this.value,
  });

  final ChipKind kind;
  final int start;
  final int end;
  final String value;

  /// It moved by [by] code units, as words before it come or go.
  MessageChip movedBy(int by) =>
      MessageChip(kind: kind, start: start + by, end: end + by, value: value);

  @override
  bool operator ==(Object other) =>
      other is MessageChip &&
      other.kind == kind &&
      other.start == start &&
      other.end == end &&
      other.value == value;

  @override
  int get hashCode => Object.hash(kind, start, end, value);

  @override
  String toString() => 'MessageChip(${kind.name}, $start-$end, $value)';
}

/// [text] with each of [chips] in [agent]'s own form in place of its
/// words there, as the server writes it for the agent (S230; shortcuts.md,
/// *What the agent gets*): a skill's name after its skill mark, a command's
/// after its command mark, and a file's path after its file mark, quoted
/// where it holds a space, as Claude reads `@"…"`, or alone. A skill or a
/// command [agent] has no mark for stays as its words.
String writtenFor(String text, List<MessageChip> chips, AgentDescriptor agent) {
  if (chips.isEmpty) return text;
  final ordered = [...chips]..sort((a, b) => a.start.compareTo(b.start));
  final written = StringBuffer();
  var at = 0;
  for (final chip in ordered) {
    if (chip.start < at || chip.end > text.length) continue;
    final form = switch (chip.kind) {
      ChipKind.skill => switch (agent.skillMark) {
        final mark? => '$mark${chip.value}',
        null => null,
      },
      ChipKind.command => switch (agent.commandMark) {
        final mark? => '$mark${chip.value}',
        null => null,
      },
      ChipKind.file => switch (agent.fileMark) {
        null => chip.value,
        final mark when chip.value.contains(RegExp(r'\s')) =>
          '$mark"${chip.value}"',
        final mark => '$mark${chip.value}',
      },
    };
    if (form == null) continue;
    written
      ..write(text.substring(at, chip.start))
      ..write(form);
    at = chip.end;
  }
  written.write(text.substring(at));
  return written.toString();
}

/// [text] trimmed, as a note's words go, but for the space a chip keeps
/// beside it at either end, a picture's token's too (A343), and [chips] as
/// they fall in it then, as the server keeps them.
({String text, List<MessageChip> chips}) trimmedWithChips(
  String text,
  List<MessageChip> chips,
) {
  var cut = text.length - text.trimLeft().length;
  var end = text.trimRight().length;
  if (cut < end) {
    if (cut > 0 &&
        (chips.any((chip) => chip.start == cut) ||
            imageTokens.matchAsPrefix(text, cut) != null)) {
      cut--;
    }
    if (end < text.length &&
        (chips.any((chip) => chip.end == end) ||
            imageTokens.allMatches(text).any((token) => token.end == end))) {
      end++;
    }
  }
  return (
    text: cut < end ? text.substring(cut, end) : '',
    chips: [for (final chip in chips) chip.movedBy(-cut)],
  );
}

/// Where a skill or a command comes from, as its agent says (S230).
enum ShortcutSource {
  /// The agent's own, built in.
  agent,

  /// Yours, in your home.
  user,

  /// The folder's project's.
  project,

  /// A plugin's, which [Shortcut.plugin] names when the agent does.
  plugin,

  /// Synced from your account.
  synced,

  /// Set by your organisation's admin.
  admin,

  /// One the app doesn't know yet.
  unknown,
}

/// A skill or a command a chat's agent lists (S230; shortcuts.md, *Each
/// agent lists its own*), as it answers it: its [name], with no mark, its
/// [description], what it takes after its name ([hint]), and where it
/// comes from.
@immutable
class Shortcut {
  const Shortcut({
    required this.name,
    this.description = '',
    this.source = ShortcutSource.agent,
    this.hint,
    this.plugin,
  });

  final String name;
  final String description;
  final ShortcutSource source;
  final String? hint;

  /// The plugin it comes from, as the agent names it.
  final String? plugin;

  @override
  bool operator ==(Object other) =>
      other is Shortcut &&
      other.name == name &&
      other.description == description &&
      other.source == source &&
      other.hint == hint &&
      other.plugin == plugin;

  @override
  int get hashCode => Object.hash(name, description, source, hint, plugin);

  @override
  String toString() => 'Shortcut($name)';
}

/// What a box lists for the agent that will read it (S230's
/// ChatShortcuts): [agent]'s skills, which `$` opens, and its commands,
/// which `/` opens, those its terminal keeps left out; and by name those it
/// keeps ([kept]), which a message never takes, of which those the agent's
/// card does ([card]) open the card, and those of [commands] it keeps with
/// no words after them ([keptAlone]), as Codex's `/goal`: none from a server
/// that doesn't say (S775).
@immutable
class ChatShortcuts {
  const ChatShortcuts({
    required this.agent,
    this.skills = const [],
    this.commands = const [],
    this.kept = const {},
    this.keptAlone = const {},
    this.card = const {},
  });

  final AgentKind agent;
  final List<Shortcut> skills;
  final List<Shortcut> commands;
  final Set<String> kept;
  final Set<String> keptAlone;
  final Set<String> card;

  /// Whether [kind]'s [name] is one of these lists': a skill's or a
  /// command's; a file names none.
  bool lists(ChipKind kind, String name) => switch (kind) {
    ChipKind.skill => skills.any((each) => each.name == name),
    ChipKind.command => commands.any((each) => each.name == name),
    ChipKind.file => false,
  };

  /// Whether the agent's terminal keeps its command [name] from a message
  /// that starts with it, [alone] where no words follow it.
  bool keeps(String name, {required bool alone}) =>
      kept.contains(name) || alone && keptAlone.contains(name);

  /// These lists by their names alone, as a bubble reads your picks back
  /// with them: what else a skill or a command says, and what the terminal
  /// keeps, change nothing it draws.
  ChatShortcuts get named => ChatShortcuts(
    agent: agent,
    skills: [for (final each in skills) Shortcut(name: each.name)],
    commands: [for (final each in commands) Shortcut(name: each.name)],
  );

  @override
  bool operator ==(Object other) =>
      other is ChatShortcuts &&
      other.agent == agent &&
      listEquals(other.skills, skills) &&
      listEquals(other.commands, commands) &&
      setEquals(other.kept, kept) &&
      setEquals(other.keptAlone, keptAlone) &&
      setEquals(other.card, card);

  @override
  int get hashCode => Object.hash(
    agent,
    Object.hashAll(skills),
    Object.hashAll(commands),
    Object.hashAllUnordered(kept),
    Object.hashAllUnordered(keptAlone),
    Object.hashAllUnordered(card),
  );
}
