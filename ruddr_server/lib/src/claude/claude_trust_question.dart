import '../agents/trust_questions.dart';
import 'claude_dialog.dart';
import 'claude_select.dart';

/// Claude Code's trust question, as 2.1.332 and 2.1.356 ask it where they
/// start: "Yes, I trust this folder" and "No, exit", its cursor on either.
/// Its Yes is answered as Allow?'s card answers it ([ClaudeDialog]), and
/// only while the screen shows that option, never another dialog's Yes.
final class ClaudeTrustQuestion implements TrustQuestion {
  const ClaudeTrustQuestion();

  /// The words of the option that trusts the folder.
  static const yes = 'Yes, I trust this folder';

  @override
  List<String>? yesOn(String screen) {
    final options = ClaudeSelect.openOn(screen)?.options ?? const [];
    return options.any((option) => option.words == yes)
        ? const ClaudeDialog().keysOn(screen, allow: true)
        : null;
  }
}
