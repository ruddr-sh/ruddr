import 'dart:io';

import 'agents/restart_words.dart' show clockWords;
import 'generated/protocol.dart';

/// What the words for a person call the machine the server runs on, as the
/// app does (S839).
String get yourPc => Platform.isMacOS ? 'your Mac' : 'your PC';

/// Refuses a call for a [kind] of reason whose [message] isn't fit for a
/// person, for its two readers (S839):
/// - [message] is an agent's, `ruddr`'s and the log's: it names the chat, the
///   state and the cause as they are;
/// - [says] is a person's, as the app shows it: what happened, then what to
///   do where something can be done, in a sentence or two, each with its
///   capital and its full stop. It names no chat or project by its number, no
///   path of Ruddr's, no exit code, and no other program's words. A time it
///   tells stands as `{at}`, which [at] is: the app writes it by the reader's
///   own clock.
///
/// A message that reads well to both needs no other words, and is thrown as an
/// [AgentException] of its own: the app gives it its capital and its full
/// stop. Of what isn't there, as `no chat 8`, it says [noLongerThere] by its
/// kind, as it's answered ([sayRefusals]).
AgentException refusal(
  AgentErrorKind kind,
  String message, {
  required String says,
  DateTime? at,
}) => AgentException(kind: kind, message: message, says: says, at: at);

/// What a refusal [says] to a person, whole, for what keeps it as text, with
/// no place for its time beside it: a send's record, a message Not sent. Its
/// time, [at], is by this machine's clock, always with its day, as it's read
/// later, and maybe elsewhere (S846).
String saysWhole(String says, DateTime? at) => at == null
    ? says
    : says.replaceAll('{at}', clockWords(at.toLocal(), now: null));

/// What a person reads of a refusal for what isn't there, whose [AgentException]
/// has no words of its own for them.
const noLongerThere = 'It\'s no longer there.';
