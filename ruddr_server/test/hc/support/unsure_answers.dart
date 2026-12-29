import 'dart:async';

import '../../agents/support/fake_terminals.dart';
import 'fake_core.dart';

/// hc's answer to a call it can't tell the end of: it acts, then waits 10 s
/// for its registry's write, which a slow disk holds for longer (hc 0.1.18),
/// and answers so whether it acted or not.
FakeHcError unsure() => FakeHcError(
  'unavailable',
  'registry persistence timed out; the operation may already have completed',
);

/// Has [core] answer the next call that [asks] picks as [unsure], once it did
/// it, or, where not [does], with nothing of it done, and [once] came
/// meanwhile, when given; every other call as before (mechanics only).
void nextUnsure(
  FakeHcCore core,
  bool Function(String method, Map<String, Object?> params) asks, {
  required bool does,
  Future<void> Function()? once,
}) {
  final answer = core.onCall;
  var answered = false;
  core.onCall = (method, params) async {
    if (answered || !asks(method, params)) return answer(method, params);
    answered = true;
    if (does) await Future.value(answer(method, params));
    await once?.call();
    throw unsure();
  };
}

/// Whether a call types: the core does it with `terminal.send`.
bool typing(String method, Map<String, Object?> params) =>
    method == 'terminal.send';

/// Ends every connection of [core]'s, once, as the server next types into an
/// agent at work, which it does through hc's stream (S661) and not with a
/// call: after hc typed the words and their Enter, once [once] came
/// meanwhile, when given, or, where not [does], before a word of them
/// (mechanics only).
void nextCutOff(
  FakeHcCore core,
  FakeTerminals terminals, {
  required bool does,
  Future<void> Function()? once,
}) {
  void cut() {
    for (final client in [...core.subscribers]) {
      client.drop();
    }
  }

  if (!does) {
    terminals.onTypist = (_) {
      terminals.onTypist = null;
      cut();
    };
    return;
  }
  final answering = terminals.answeringSend;
  terminals.answeringSend = (terminal, text) async {
    terminals.answeringSend = answering;
    await answering?.call(terminal, text);
    await once?.call();
    cut();
  };
}

/// What hc types into its terminals from now on, in order: none of what it
/// was asked and did nothing of (mechanics only).
List<String> typedBy(FakeTerminals terminals) {
  final typed = <String>[];
  final answering = terminals.answeringSend;
  terminals.answeringSend = (terminal, text) {
    typed.add(text);
    return answering?.call(terminal, text);
  };
  return typed;
}
