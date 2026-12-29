import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ruddr_client/text_way.dart';

/// The skills an agent with no plugins the app launches is taught, as
/// Codex (S45, S180; SPEC §20; quiet.md, Every chat's own agent runs
/// quiet; AgentProgram.takesSkillsAsText): the text of Claude's plugins,
/// read from the hooks' folder, since Codex has no plugins and the app
/// installs nothing of its own. A new Codex session gets them in
/// its launch's developer instructions, after its role's body; one whose
/// session holds no skills, or older ones, is typed them once, in the
/// transcripts' `skillsNote`, as Codex's resume keeps a session's first
/// developer instructions.
final class TaughtSkills {
  const TaughtSkills({required this.ruddr, required this.quiet});

  /// The `ruddr` skill's section, which teaches the agents' CLI.
  final String ruddr;

  /// The quiet skill's section, for a chat's own agent only.
  final String quiet;

  /// Reads the skills from the hooks' folder [hooksDirectory]: the
  /// plugins' `plugin/skills/ruddr/SKILL.md` and
  /// `quiet/skills/quiet/SKILL.md`, each as its section ([sectionOf]).
  static Future<TaughtSkills> read(String hooksDirectory) async => TaughtSkills(
    ruddr: sectionOf(
      await File(
        '$hooksDirectory/plugin/skills/ruddr/SKILL.md',
      ).readAsString(),
    ),
    quiet: sectionOf(
      await File(
        '$hooksDirectory/quiet/skills/quiet/SKILL.md',
      ).readAsString(),
    ),
  );

  /// A skill file's section in the developer instructions: its body, after
  /// its front matter, under `## <name>: <description>`, so what says when
  /// it applies stays with it.
  static String sectionOf(String skill) {
    final lines = const LineSplitter().convert(skill);
    final end = _frontEnd(lines);
    if (end == null) return skill.trim();
    String? field(String name) => lines
        .sublist(1, end)
        .where((line) => line.startsWith('$name:'))
        .map((line) => line.substring(name.length + 1).trim())
        .firstOrNull;
    return '## ${field('name')}: ${field('description')}\n\n'
        '${bodyOf(skill)}';
  }

  /// A skill file's body, after its front matter, trimmed: what Claude
  /// loads of it under its folder's line (S289; heldSkillOf).
  static String bodyOf(String skill) {
    final lines = const LineSplitter().convert(skill);
    final end = _frontEnd(lines);
    if (end == null) return skill.trim();
    return lines.sublist(end + 1).join('\n').trim();
  }

  /// The index of the line that ends [lines]' front matter; null for a
  /// file with none.
  static int? _frontEnd(List<String> lines) {
    if (lines.firstOrNull != '---') return null;
    final end = lines.indexOf('---', 1);
    return end < 0 ? null : end;
  }

  /// The skills' text for a chat's agent: the `ruddr` skill's section, then
  /// the quiet skill's for a chat's own agent ([quiet]), never a member's;
  /// each call's text given as the agent gives one, its [way] (S609;
  /// AgentProgram.textWay).
  String textFor({required bool quiet, required TextWay way}) =>
      way.read([ruddr, if (quiet) this.quiet].join('\n\n'));

  /// The hash a chat keeps of the skills' [text] its session holds.
  static String hashOf(String text) =>
      sha256.convert(utf8.encode(text)).toString();

  /// The line that tells a session Ruddr's skill [skill], as the Skill
  /// tool names it, changed since it loaded it (S289; SkillLines).
  static String changedLine(String skill) =>
      'Ruddr\'s `$skill` skill changed since you loaded it: load it again '
      'with the Skill tool.';

  /// What each [changedLine] holds: a transcript's line that holds none
  /// tells no skill changed.
  static const changedMark = 'skill changed since you loaded it';

  /// The skills [text] tells changed, by their names: each of its lines
  /// that is a [changedLine].
  static Iterable<String> changedIn(String text) =>
      _changed.allMatches(text).map((line) => line[1]!);

  /// Whether [text]'s every line is a [changedLine].
  static bool isChanged(String text) =>
      text.split('\n').every((line) => _changed.stringMatch(line) == line);

  static final _changed = RegExp(
    r"^Ruddr's `([^`\n]+)` skill changed since you loaded it: load it again "
    r'with the Skill tool\.$',
    multiLine: true,
  );
}

/// The line that tells a session one of Ruddr's skills changed, and the copy
/// of that skill it holds, as its transcript tells it.
typedef ChangedSkill = ({String copy, String line});

/// The lines that tell chats' sessions which of Ruddr's skills changed since
/// they loaded them (S289; SkillLines): each goes ahead of its agent's next
/// work, never as a message of its own (S782).
abstract interface class ChangedSkills {
  /// The lines chat [chatId]'s session is owed now.
  List<ChangedSkill> owedTo(int chatId);

  /// Keeps that [lines] went into chat [chatId]'s agent.
  void given(int chatId, Iterable<ChangedSkill> lines);
}
