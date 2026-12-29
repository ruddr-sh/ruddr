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
  ) => written(text, chips, program).text;

  /// [write], and [chips] where each stands in what it writes, in order: so
  /// words another agent takes later are written again in that one's form,
  /// from these (S757).
  static ({String text, List<MessageChip> chips}) written(
    String text,
    List<MessageChip> chips,
    AgentProgram program,
  ) {
    if (chips.isEmpty) return (text: text, chips: const []);
    final ordered = [...chips]..sort((a, b) => a.start.compareTo(b.start));
    final written = StringBuffer();
    final placed = <MessageChip>[];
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
      written.write(text.substring(at, chip.start));
      final start = written.length;
      written.write(switch (chip.kind) {
        MessageChipKind.skill when lists => program.skillIn(value),
        MessageChipKind.command when lists => program.commandIn(value),
        MessageChipKind.file => program.fileIn(value),
        MessageChipKind.skill || MessageChipKind.command => throw _invalid(
          '${program.name} lists no skills or commands',
        ),
        MessageChipKind.unknown => throw _invalid('a chip of no kind'),
      });
      placed.add(chip.copyWith(start: start, end: written.length));
      at = chip.end;
    }
    written.write(text.substring(at));
    return (text: written.toString(), chips: placed);
  }

  /// [chips], each [by] characters further on, as the words they stand in
  /// come after what's put ahead of them.
  static List<MessageChip> movedBy(int by, List<MessageChip> chips) => by == 0
      ? chips
      : [
          for (final chip in chips)
            chip.copyWith(start: chip.start + by, end: chip.end + by),
        ];

  /// Refuses a command among [chips], a note's, an answer's, a question's
  /// or an edit's: its words reach the agent inside it, so no command runs
  /// there (S230; shortcuts.md, Whose lists).
  ///
  /// Throws [AgentException] `invalid` for one.
  static void refuseCommands(List<MessageChip> chips) {
    if (chips.any((chip) => chip.kind == MessageChipKind.command)) {
      throw _invalid(
        'a note takes no command: its words reach the agent inside it',
      );
    }
  }

  /// [chips] as a thread's file keeps them, on their entry's `chips`
  /// ([of]); null for none.
  static List<Map<String, Object?>>? kept(List<MessageChip> chips) =>
      chips.isEmpty
      ? null
      : [
          for (final chip in chips)
            {
              'kind': chip.kind.name,
              'start': chip.start,
              'end': chip.end,
              'value': chip.value,
            },
        ];

  /// The chips [entry], a line of a thread's file, keeps ([kept]); null for
  /// none.
  static List<MessageChip>? of(Map<Object?, Object?> entry) =>
      switch (entry['chips']) {
        final List chips when chips.isNotEmpty => [
          for (final chip in chips.cast<Map<String, Object?>>())
            MessageChip(
              kind: MessageChipKind.fromJson('${chip['kind']}'),
              start: chip['start'] as int,
              end: chip['end'] as int,
              value: chip['value'] as String,
            ),
        ],
        _ => null,
      };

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

  /// [chips], where each stands in [text], as they fall in [tail], the words
  /// [text] ends with, any space after them aside: a goal's without the
  /// `/goal ` before it (S804). One that stands ahead of them is left out.
  static List<MessageChip> inTail(
    String text,
    String tail,
    List<MessageChip> chips,
  ) => [
    for (final chip in movedBy(tail.length - text.trimRight().length, chips))
      if (chip.start >= 0) chip,
  ];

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

  /// [text] with no space at either end, as an ask goes at its message's
  /// start (S757), and [chips] as they fall in it then.
  static ({String text, List<MessageChip> chips}) bare(
    String text,
    List<MessageChip> chips,
  ) => (
    text: text.trim(),
    chips: movedBy(text.trimLeft().length - text.length, chips),
  );

  /// A picture's token in your words, as the box writes one where the
  /// picture stood: `[image 1]` (A66).
  static final _pictures = RegExp(r'\[image [1-9][0-9]*\]');

  /// The command [text] starts with, typed whole, by its name, as
  /// [program] takes one at a message's start: `/config` and
  /// `/model opus`' `config` and `model`; null for a message that starts
  /// with none, as one with a path, `/etc/hosts`, which goes on where a name
  /// ends (S791).
  static String? commandOf(String text, AgentProgram program) {
    final words = text.trimLeft();
    final mark = program.commandMark;
    if (!words.startsWith(mark)) return null;
    return _name.stringMatch(words.substring(mark.length));
  }

  static final _name = RegExp(r'^[A-Za-z0-9][\w:.-]*(?!\S)');

  /// Refuses [text], your message for [program]'s agent, on its CLI's
  /// [version], when it starts with a command its terminal keeps (p2 A):
  /// "config is for Claude Code's terminal", and it never reaches the
  /// agent. One it keeps only typed alone, as Codex's `/goal`, goes with words
  /// after it (S775).
  ///
  /// Throws [AgentException] `invalid` for one.
  static void refuseKept(
    String text,
    AgentProgram program,
    String? version,
  ) {
    if (keptIn(text, program, version) case final why?) throw _invalid(why);
  }

  /// Why [program]'s agent takes no [text], as [refuseKept] says it; null when
  /// it takes it.
  static String? keptIn(String text, AgentProgram program, String? version) {
    final name = commandOf(text, program);
    if (name == null) return null;
    final alone = text.trim() == '${program.commandMark}$name';
    return program.keptCommands(version).contains(name) ||
            alone && program.keptAlone(version).contains(name)
        ? '$name is for ${program.productName}\'s terminal'
        : null;
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);
}
