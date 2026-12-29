import 'dart:async';

import 'package:hc_client/hc_client.dart';

import '../serial.dart';
import 'agent_panels.dart';
import 'command_apart.dart';
import 'enter_pressed.dart';
import 'hc_word.dart';
import 'server_hc.dart';

/// The one way the server types a message, a note or a command into an
/// agent's terminal, its words, then its Enter (S661;
/// docs/probes/s661-type-and-look.md).
///
/// hc's `terminal.send` looks once, pastes, waits 200 ms and presses Enter
/// whatever came meanwhile: a permission its agent asked for in between
/// takes that Enter as Yes. So into an agent at work the words go through a
/// typist ([HcTypist]) and Enter only after a look of the server's own,
/// [lookWithin] old at most:
///
/// ```text
///  at rest ──► hc's send, as an agent asks for nothing before a turn
///  at work ──► hc's send, only if idle ──► it came to rest: in
///                  │ refused as at work: nobody is typing there
///                  ▼
///              the words, [gap] ──► a look ──► clear: Enter
///                                    ▲  │ blocked, or a dialog drawn
///                                    │  ▼
///                                    └─ they wait in its box, unentered
/// ```
///
/// hc's send that goes only if idle does what a typist can't: it waits for
/// a person's unfinished draft and refuses a blocked agent, typing nothing.
///
/// A long command goes through a typist at rest too, its name and its words a
/// paste each (S786; [commandApart]): hc's send pastes all it's given as one,
/// which the agent's box folds, and no command is read in it.
///
/// The words of two messages in one box would join, so what's given for an
/// agent while one goes in waits for that one's Enter, in order: a moment,
/// unless that one comes to wait in the box. Then what's behind it is
/// refused, as hc refuses what comes for a blocked agent ([behind]): its
/// caller holds it or gives it again, and no call hangs for as long as a
/// permission stands. What goes to an agent at rest waits for nothing: hc
/// orders its own sends.
final class WordsIn {
  WordsIn(
    this.gateway, {
    required this.asksOn,
    this.atPanel = _knowsNone,
    this.gap = const Duration(milliseconds: 200),
    this.lookWithin = const Duration(milliseconds: 20),
    this.lookEvery = const Duration(milliseconds: 250),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final HcGateway gateway;

  /// Whether the screen given shows a dialog of the agent's, by its
  /// terminal, which would take an Enter: one drawn already may not have
  /// reached hc yet.
  final bool Function(String agentId, String screen) asksOn;

  /// Whether a panel of an agent's own stands open on its screen, by its
  /// terminal, as it's looked at now ([AgentPanels.look]): it would take the
  /// words as its keys (S775). Null for an agent whose panels Ruddr doesn't
  /// know.
  final Future<PanelLook>? Function(String agentId) atPanel;
  static Future<PanelLook>? _knowsNone(String agentId) => null;

  /// How long after a paste its Enter goes, so the agent takes them apart:
  /// as long as hc's own send waits.
  final Duration gap;

  /// How old a look may be as Enter goes: one that took longer, as on a
  /// loop that stalls, is made again, each allowed this much more, so a slow
  /// machine's gets through.
  final Duration lookWithin;

  /// How often a screen that shows a dialog hc doesn't tell of is read
  /// again.
  final Duration lookEvery;
  final void Function(String message) _log;

  /// What goes into each agent, by its terminal, its words and their Enter
  /// one piece.
  final _into = KeyedSerial<String>('words typed in');

  /// The agents whose words wait in their box.
  final _waiting = <String>{};

  /// What stands behind the words going into each agent, each by what
  /// refuses it once they come to wait.
  final _line = <String, List<void Function()>>{};

  /// Why words that came behind others waiting in their agent's box weren't
  /// typed: hc's own refusal of a blocked agent, as it asks for something.
  static const behind = HcException(
    'blocked',
    'the agent asks for something, and words before these wait in its box',
  );

  /// Why words for an agent at a panel of its own weren't typed: as hc refuses
  /// what comes for a blocked agent (S775).
  static const panel = HcException(
    'blocked',
    'a panel of the agent\'s own stands open in its terminal',
  );

  /// Why words for an agent whose screen hc is slow to show weren't typed: a
  /// panel may stand there (S775).
  static const unseen = HcException(
    'blocked',
    'hc hasn\'t shown the agent\'s screen yet, where a panel may stand open',
  );

  /// Whether [error] refused words that wait for their agent to take them, its
  /// own look or the words before them telling, never hc.
  static bool waits(Object error) =>
      identical(error, behind) ||
      identical(error, panel) ||
      identical(error, unseen);

  /// hc's refusal to type into [agentId], blocked as [now] tells it; null
  /// for one that isn't.
  static HcException? refusalOf(String agentId, HcTerminal? now) =>
      EnterPressed.isBlocked(now)
      ? HcException(
          'blocked',
          '$agentId is blocked (${now?.word?.kind ?? 'waiting'})',
        )
      : null;
  final _closed = Completer<void>();

  /// Stops waiting for any agent's dialog: the words in its box stay there,
  /// and their call fails as one whose answer was lost.
  void close() {
    if (!_closed.isCompleted) _closed.complete();
  }

  /// Types [text] into [agentId], as it is, and presses Enter: done once it
  /// went in, as hc's send answers.
  ///
  /// [inBox] runs once, when an agent at work asks for something before its
  /// Enter: the words stay in its box, and Enter goes once that's over,
  /// however long it takes. What it returns is waited for.
  ///
  /// Throws what hc throws. An [HcException] before the words went in typed
  /// nothing, those that wait ([waits]) among them; one after [inBox] says
  /// the agent's terminal ended. With [staysBehind], [text] is never refused for
  /// the words before it: it waits for their Enter, however long that takes, as
  /// what answers the very question they wait for.
  ///
  /// [command], the start of [text], goes in as a paste of its own (S786;
  /// [commandApart]).
  Future<HcSendResult> send(
    String agentId,
    String text, {
    String? command,
    Future<void> Function()? inBox,
    bool staysBehind = false,
  }) {
    Future<HcSendResult> types() => switch (command) {
      final command? => _typed(agentId, text, command: command, inBox: inBox),
      null when _atWork(agentId) => _apart(agentId, text, inBox: inBox),
      null => gateway.send(agentId, text),
    };
    Future<HcSendResult> goes() =>
        switch (staysBehind ? null : atPanel(agentId)) {
          final look? => _clearOf(look, types),
          null => types(),
        };
    // Its two pastes and its Enter are one piece, at rest too.
    if (command == null && _into.isIdleOf(agentId) && !_atWork(agentId)) {
      return goes();
    }
    return staysBehind ? _into.run(agentId, goes) : _inLine(agentId, goes);
  }

  /// [types] once [look] finds no panel; else refused, with nothing typed
  /// ([panel], [unseen]).
  Future<HcSendResult> _clearOf(
    Future<PanelLook> look,
    Future<HcSendResult> Function() types,
  ) async {
    return switch (await _typesNothing(look)) {
      PanelLook.clear => types(),
      PanelLook.stands => throw panel,
      PanelLook.unseen => throw unseen,
    };
  }

  /// What [asked] of hc before anything is typed answers: an answer that never
  /// came leaves nothing in.
  static Future<T> _typesNothing<T>(Future<T> asked) async {
    try {
      return await asked;
    } on HcUnavailableException catch (error) {
      throw HcUnavailableException(error.message, sent: false);
    } on HcProtocolException catch (error) {
      throw HcUnavailableException(error.message, sent: false);
    }
  }

  /// [goes] in its turn, or refused with nothing typed ([behind]) once the
  /// words before it wait in [agentId]'s box.
  Future<HcSendResult> _inLine(
    String agentId,
    Future<HcSendResult> Function() goes,
  ) {
    if (_waiting.contains(agentId)) return Future.error(behind);
    final answer = Completer<HcSendResult>();
    void refuse() => answer.completeError(behind);
    (_line[agentId] ??= []).add(refuse);
    unawaited(
      _into.run(agentId, () async {
        if (answer.isCompleted) return;
        _line[agentId]!.remove(refuse);
        if (_line[agentId]!.isEmpty) _line.remove(agentId);
        await goes().then(answer.complete, onError: answer.completeError);
      }),
    );
    return answer.future;
  }

  /// Presses the Enter of words left in [agentId]'s box, once no dialog of
  /// its would take it, however long that takes: a server before typed them
  /// and stopped as they waited.
  Future<HcSendResult> enterWaiting(String agentId) =>
      _into.run(agentId, () => _enter(agentId, null, inBox: null));

  /// Presses Enter alone in [agentId] on one look, when it's clear and
  /// [when] holds of its terminal as hc tells it then. Null when it pressed
  /// none.
  Future<HcSendResult?> enterIf(
    String agentId,
    bool Function(HcTerminal now) when,
  ) async {
    final typist = await gateway.typist(agentId);
    try {
      final look = await _freshLook(agentId);
      if (!look.clear || !when(look.terminal)) return null;
      return await _press(typist, look.terminal);
    } finally {
      unawaited(typist.close());
    }
  }

  bool _atWork(String agentId) =>
      gateway.terminals[agentId]?.status?.state == 'working';

  Future<HcSendResult> _apart(
    String agentId,
    String text, {
    required Future<void> Function()? inBox,
  }) async {
    try {
      return await gateway.send(agentId, text, onlyIf: 'idle');
    } on HcException catch (error) {
      if (error.kind != 'status_mismatch') rethrow;
    }
    return _typed(agentId, text, inBox: inBox);
  }

  /// [text] through a typist, [command], its start, a paste of its own, then
  /// its Enter once a look is clear.
  Future<HcSendResult> _typed(
    String agentId,
    String text, {
    String? command,
    required Future<void> Function()? inBox,
  }) async {
    // No key pressed, hc waits here for what a person types there to pause, as
    // its own send does.
    if (command != null) await _typesNothing(gateway.keys(agentId, const []));
    final HcTypist typist;
    try {
      typist = await gateway.typist(agentId);
    } on HcProtocolException catch (error) {
      // An hc this server wasn't tested with, that takes no typist: its own
      // send still takes the message, as before.
      _log('$agentId takes its words by hc\'s own send: $error');
      return gateway.send(agentId, text);
    }
    // Its typist took a moment to open: what its agent asked for by now, as
    // hc told it, would take the paste.
    if (refusalOf(agentId, gateway.terminals[agentId]) case final refusal?) {
      unawaited(typist.close());
      throw refusal;
    }
    if (command != null) typist.paste(command);
    typist.paste(text.substring(command?.length ?? 0));
    await Future<void>.delayed(gap);
    return _enter(agentId, typist, inBox: inBox);
  }

  /// Presses the Enter of the words in [agentId]'s box, through [typist] or
  /// one of its own, once a look is clear.
  Future<HcSendResult> _enter(
    String agentId,
    HcTypist? typist, {
    required Future<void> Function()? inBox,
  }) => _entered(
    agentId,
    typist,
    inBox: inBox,
  ).whenComplete(() => _waiting.remove(agentId));

  Future<HcSendResult> _entered(
    String agentId,
    HcTypist? typist, {
    required Future<void> Function()? inBox,
  }) async {
    // They wait there: only the agent's end, or the server's, ends the wait.
    var waits = typist == null;
    if (waits) _waiting.add(agentId);
    var by = typist;
    while (true) {
      var pressing = false;
      try {
        by ??= await gateway.typist(agentId);
        final look = await _freshLook(agentId);
        if (look.clear) {
          pressing = true;
          return await _press(by, look.terminal);
        }
      } on HcUnavailableException catch (error) {
        // An Enter whose answer was lost may be in, so none follows it, and
        // the words may be lost with the connection they went by: either
        // way, not known. Else only the look had no answer.
        if (pressing || (!waits && by!.ended)) {
          throw HcUnavailableException(error.message);
        }
      } on HcException catch (error) {
        // Its box went with its terminal; any other is a look hc refused.
        if (const {'finished', 'not_found'}.contains(error.kind)) rethrow;
      } finally {
        // A typist reads all its terminal prints: none stays for the wait.
        unawaited(by?.close());
        by = null;
      }
      if (!waits) {
        _log('$agentId\'s message waits in its box: no look was clear');
        waits = true;
        _waiting.add(agentId);
        // Its own place first, then theirs behind it.
        final shown = inBox?.call();
        for (final refuse in _line.remove(agentId) ?? const []) {
          refuse();
        }
        await shown;
      }
      await _untilClear(agentId);
    }
  }

  /// Presses Enter through [typist], [now] what the look before it found.
  Future<HcSendResult> _press(HcTypist typist, HcTerminal now) async {
    typist.enter();
    if (!await typist.close()) {
      throw const HcUnavailableException(
        'hc\'s connection or the program ended as Enter went in',
      );
    }
    return HcSendResult(turn: now.turn, status: now.status?.state);
  }

  /// A look at [agentId] no older than it may be as Enter goes
  /// ([lookWithin]), or one that isn't clear: its screen first, then hc's
  /// word, which its mirror may hear of later.
  Future<({bool clear, HcTerminal terminal})> _freshLook(String agentId) async {
    for (var within = lookWithin; ; within += lookWithin) {
      final age = Stopwatch()..start();
      final screen = (await gateway.read(agentId)).text;
      final terminal = await gateway.get(agentId);
      if (!terminal.live) {
        throw HcException('finished', '$agentId has finished');
      }
      final clear =
          !asksOn(agentId, screen) &&
          !EnterPressed.isBlocked(terminal) &&
          !EnterPressed.isBlocked(gateway.terminals[agentId]);
      if (!clear || age.elapsed <= within) {
        return (clear: clear, terminal: terminal);
      }
    }
  }

  /// Until [agentId] may be clear: hc tells it out of its block, or its
  /// screen is worth another read.
  Future<void> _untilClear(String agentId) async {
    if (_closed.isCompleted) throw _stopped;
    if (EnterPressed.isBlocked(gateway.terminals[agentId])) {
      await Future.any([
        _closed.future,
        gateway.mirroredWhen(
          agentId,
          (terminal) => !EnterPressed.isBlocked(terminal),
          within: const Duration(minutes: 1),
        ),
      ]);
    } else {
      await Future.any([_closed.future, Future<void>.delayed(lookEvery)]);
    }
    if (_closed.isCompleted) throw _stopped;
  }

  static const _stopped = HcUnavailableException(
    'the server stopped as the words waited in their box',
  );
}
