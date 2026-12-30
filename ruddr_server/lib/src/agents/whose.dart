import '../generated/protocol.dart';
import '../transcripts/adapter.dart' show hcMessageIn, isTypedWhole;

/// Whose a message typed into an agent, or held for it, is (S853). What becomes
/// of one goes by this alone: what a pause or a limit holds back, who presses
/// Enter where its agent's box keeps it, and who is told once it never went in.
enum Whose {
  /// You sent it: where its agent's box keeps it, only you press Enter on it,
  /// and it's Not sent (S335).
  yours,

  /// Another agent's mail, typed back by Ruddr too, as Up pulled it back out
  /// of its agent's queue with yours (S57).
  agents,

  /// Ruddr's own, which nobody sent: its role's, its skills' and its move's
  /// notes, the lines of a page's notes, and hc's notice, typed back too.
  ruddrs;

  /// Whose [text] is, sent from [caller], null for none, and typed back as Up
  /// [pulledBack] what's none of yours. It's read of what a held one's row
  /// keeps, so a restart changes nothing of it.
  static Whose of(
    String text, {
    required String? caller,
    required bool pulledBack,
  }) => caller != null || hcMessageIn(text) != null
      ? agents
      : pulledBack || isTypedWhole(text)
      ? ruddrs
      : yours;
}

extension WhoseHeld on HeldMessage {
  /// Whose it is ([Whose.of]).
  Whose get whose => Whose.of(text, caller: caller, pulledBack: pulledBack);

  /// Whether nobody waits to hear of it: what Up pulled back, Ruddr's own, or
  /// another agent's whose row names no sender, its wrapper in its text. It goes
  /// once hc takes it, and where it can't go in, with no word. One that names its
  /// sender stays until its own line, and its sender is told (S934).
  bool get goesAsTaken => pulledBack && caller == null;
}
