/// What you wrote a chat's agent beside your messages, owed to it until it goes
/// in: your notes and answers on its decisions, your notes and writes on its
/// pages, and your questions on its state (DecisionService). It's in no row of
/// what's held for that agent, as a note can still be edited or deleted: the one
/// line you wrote asks for it as its turn there comes (S967;
/// AgentService's `_typeHeld`).
abstract interface class YoursOwed {
  /// Whether chat [chatId]'s agent is owed any now, one going in included.
  bool owesYours(int chatId);

  /// Has [type] type what chat [chatId]'s agent is owed of yours: all of it, or
  /// with [before] what you wrote, or sent, before then. [type] is given its text
  /// and what counts as given with it (AgentService.typeFor), and answers whether
  /// it went in; then it's owed no more. One going in already is waited for first.
  /// Returns what [type] did, or null where nothing is owed.
  Future<bool?> typeBefore(
    int chatId, {
    required DateTime? before,
    required Future<bool> Function(String text, String gives) type,
  });
}
