import '../generated/protocol.dart';
import 'agent_programs.dart';

/// Your message's chips in its agent's own form (S230; shortcuts.md, What
/// the agent gets, p3 A): the box sends what you picked, and the server
/// writes it as the agent's contract says (AgentProgram.skillIn,
/// commandIn, fileIn), a file as its path, never its contents.
abstract final class MessageChips {
  /// [text] with each of [chips] written in [program]'s form, in place of
  /// its words there.
  ///
  /// Throws [AgentException] `invalid` for a chip outside [text], one over
  /// another, a command anywhere but at the message's start, a skill or a
  /// command [program] has no mark for, one of a kind the server doesn't
  /// know, or one with no value.
  static String write(
    String text,
    List<MessageChip> chips,
    AgentProgram program,
  ) {
    if (chips.isEmpty) return text;
    final ordered = [...chips]..sort((a, b) => a.start.compareTo(b.start));
    final written = StringBuffer();
    var at = 0;
    for (final chip in ordered) {
      if (chip.start < at || chip.end < chip.start || chip.end > text.length) {
        throw _invalid(
          'a chip from ${chip.start} to ${chip.end} isn\'t '
          'apart in the message\'s ${text.length} characters',
        );
      }
      final value = chip.value.trim();
      if (value.isEmpty) throw _invalid('a chip names nothing');
      if (chip.kind == MessageChipKind.command &&
          text.substring(0, chip.start).trim().isNotEmpty) {
        throw _invalid('the command $value goes at the message\'s start');
      }
      final lists = program.shortcuts != null;
      written
        ..write(text.substring(at, chip.start))
        ..write(switch (chip.kind) {
          MessageChipKind.skill when lists => program.skillIn(value),
          MessageChipKind.command when lists => program.commandIn(value),
          MessageChipKind.file => program.fileIn(value),
          MessageChipKind.skill || MessageChipKind.command => throw _invalid(
            '${program.name} lists no skills or commands',
          ),
          MessageChipKind.unknown => throw _invalid('a chip of no kind'),
        });
      at = chip.end;
    }
    written.write(text.substring(at));
    return written.toString();
  }

  /// Your own words in [text], each of [chips] blanked where it stands,
  /// each of its characters a space: what an @ names a member in, never a
  /// chip's, as Claude's `@` before a file (S230).
  static String wordsOf(String text, List<MessageChip> chips) {
    if (chips.isEmpty) return text;
    final words = text.split('');
    for (final chip in chips) {
      final start = chip.start < 0 ? 0 : chip.start;
      for (var i = start; i < chip.end && i < words.length; i++) {
        words[i] = ' ';
      }
    }
    return words.join();
  }

  /// [text] trimmed, as a note keeps it, but for the space a chip keeps
  /// beside it at either end, a picture's token's too (A343): a note that
  /// ends on a file you picked, or on a picture, keeps the space after it
  /// as the box sent it. And [chips] as they fall in it then: each moved
  /// back by the space cut from its start, and kept within it.
  static ({String text, List<MessageChip> chips}) trimmed(
    String text,
    List<MessageChip> chips,
  ) {
    var cut = text.length - text.trimLeft().length;
    var end = text.trimRight().length;
    if (cut < end) {
      if (cut > 0 &&
          (chips.any((chip) => chip.start == cut) ||
              _pictures.matchAsPrefix(text, cut) != null)) {
        cut--;
      }
      if (end < text.length &&
          (chips.any((chip) => chip.end == end) ||
              _pictures.allMatches(text).any((token) => token.end == end))) {
        end++;
      }
    }
    final words = cut < end ? text.substring(cut, end) : '';
    int within(int at) => (at - cut).clamp(0, words.length);
    return (
      text: words,
      chips: [
        for (final chip in chips)
          chip.copyWith(start: within(chip.start), end: within(chip.end)),
      ],
    );
  }

  /// A picture's token in your words, as the box writes one where the
  /// picture stood: `[image 1]` (A66).
  static final _pictures = RegExp(r'\[image [1-9][0-9]*\]');

  /// The command [text] starts with, typed whole, by its name, as
  /// [program] takes one at a message's start: `/config` and
  /// `/model opus`' `config` and `model`; null for a message that starts
  /// with none.
  static String? commandOf(String text, AgentProgram program) {
    final words = text.trimLeft();
    final mark = program.commandMark;
    if (!words.startsWith(mark)) return null;
    final name = RegExp(r'^[A-Za-z0-9][\w:.-]*').stringMatch(
      words.substring(mark.length),
    );
    return name;
  }

  /// Refuses [text], your message for [program]'s agent, on its CLI's
  /// [version], when it starts with a command its terminal keeps (p2 A):
  /// "config is for Claude Code's terminal", and it never reaches the
  /// agent.
  ///
  /// Throws [AgentException] `invalid` for one.
  static void refuseKept(
    String text,
    AgentProgram program,
    String? version,
  ) {
    final name = commandOf(text, program);
    if (name == null || !program.keptCommands(version).contains(name)) return;
    throw _invalid('$name is for ${program.productName}\'s terminal');
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);
}
