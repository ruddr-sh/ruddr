import 'agent_program.dart';
import 'message_chips.dart';

/// The start of [text] that goes into an agent's box as a paste of its own
/// (S786): a command's name and the space after it, `/goal `, whose words are
/// long or of several lines; null for any other text, which goes in whole.
///
/// An agent's box folds such a paste into a mark of its own, `[Pasted Content
/// 1107 chars]`. Pasted whole, the command is inside the fold, where Claude,
/// Codex and Antigravity read none, so it goes to the model as a message. After
/// a name that stands in the box they take the fold as the command's words, as
/// Grok does, which reads either (the probe of 2026-12-26):
///
/// | | Folds a paste | Its box then |
/// |---|---|---|
/// | Claude 2.1.358 | past 800 characters, or 2 line breaks | `[Pasted text #1 +5 lines]` |
/// | Codex 0.180.0 | past 1,000 characters | `[Pasted Content 1107 chars]` |
/// | Antigravity 1.6.4 | past 1,000 characters, or some 12 lines | `[Pasted text #1 2107 chars]` |
/// | Grok 2.0.25 | of several lines | `[Pasted: 6 lines]` |
///
/// So it's told by less than any of them folds, never by their own limits,
/// which a new version may move.
String? commandApart(String text, AgentProgram program) {
  if (text.length <= _staysWhole && !_lineBreak.hasMatch(text)) return null;
  final name = MessageChips.commandOf(text, program);
  if (name == null) return null;
  final command = '${program.commandMark}$name';
  final words = text.trimLeft().substring(command.length);
  // A path, as `/etc/hosts`, goes on where a name ends; and a command alone has
  // no words to fold.
  if (words.trim().isEmpty || words.trimLeft() == words) return null;
  // One white space, never the blank lines after it: some boxes fold those.
  return '$command${words[0]}';
}

final _lineBreak = RegExp(r'[\r\n]');

/// How many characters a command of one line may have and still go in whole:
/// fewer than any agent's box folds.
const _staysWhole = 500;
