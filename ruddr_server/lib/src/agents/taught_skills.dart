import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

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
    if (lines.firstOrNull != '---') return skill.trim();
    final end = lines.indexOf('---', 1);
    if (end < 0) return skill.trim();
    String? field(String name) => lines
        .sublist(1, end)
        .where((line) => line.startsWith('$name:'))
        .map((line) => line.substring(name.length + 1).trim())
        .firstOrNull;
    final body = lines.sublist(end + 1).join('\n').trim();
    return '## ${field('name')}: ${field('description')}\n\n$body';
  }

  /// The skills' text for a chat's agent: the `ruddr` skill's section, then
  /// the quiet skill's for a chat's own agent ([quiet]), never a member's.
  String textFor({required bool quiet}) =>
      [ruddr, if (quiet) this.quiet].join('\n\n');

  /// The hash a chat keeps of the skills' [text] its session holds.
  static String hashOf(String text) =>
      sha256.convert(utf8.encode(text)).toString();
}
