import 'dart:async';

import 'package:hc_client/hc_client.dart';

/// What a look at an agent's screen tells before words go into it (S775;
/// [AgentPanels.look]).
enum PanelLook {
  /// No panel stands there.
  clear,

  /// One does, and would take the words as its keys.
  stands,

  /// hc hasn't shown its screen yet: one may stand there.
  unseen,
}

/// The panels and menus standing open in agents' terminals (S775), as Claude's
/// `/config` and Codex's `/status` open there. hc tells nothing of one, its
/// agent at rest to it, and one takes whatever is typed next: a message's words
/// as its keys, and its Enter as a choice. So the server looks at an agent's
/// screen before it types into it, and from the look that finds one, looks
/// again [every] so often until it's closed.
///
/// A screen hc is slow to show may have one too: what's for its agent waits
/// for that same read, however late it comes.
///
/// One that asks what Ruddr has the answer to ([answerOn]; S534), as Codex's
/// `Resume paused goal?`, a look answers itself. An agent may draw one a moment
/// after hc calls it at rest, so where one may still come ([expect]), a look
/// goes on until it's drawn or that moment is over:
///
/// ```text
///  a look ──► its screen ──┬─ a question Ruddr answers ─► its keys ─► again
///      ▲                   ├─ a panel ─────────────────► it stands
///      └── one may come ───┴─ neither ─────────────────► clear
/// ```
final class AgentPanels {
  AgentPanels(
    this.gateway, {
    required this.panelOn,
    required this.onChange,
    this.answerOn = _answersNone,
    this.every = const Duration(seconds: 1),
    this.within = const Duration(seconds: 10),
    this.drawnWithin = const Duration(seconds: 3),
    this.drawnEvery = const Duration(milliseconds: 50),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final HcGateway gateway;

  /// How an agent's screen shows a panel of its own, by its terminal; null
  /// for one whose panels Ruddr doesn't know, and one hc tells is blocked.
  final bool Function(String screen)? Function(String agentId) panelOn;

  /// The keys that answer the question an agent's screen shows, by its
  /// terminal; null for one that asks nothing Ruddr answers.
  final List<String>? Function(String agentId, String screen) answerOn;
  static List<String>? _answersNone(String agentId, String screen) => null;

  /// Told once a panel stands on an agent, and once words may go into it
  /// again: its panel closed, or its screen shown at last, with none.
  final void Function(String agentId) onChange;

  /// How long a panel found is left before its next look.
  final Duration every;

  /// How long hc has to show a screen before what's for its agent waits.
  final Duration within;

  /// How long a question that may come has to be drawn, and an answered one to
  /// go; and how often its screen is read meanwhile.
  final Duration drawnWithin;
  final Duration drawnEvery;
  final void Function(String message) _log;

  /// The agents a question may still come from, each with how long since it
  /// may ([expect]).
  final _expected = <String, Stopwatch>{};

  /// The look under way at each agent, which every ask of one meanwhile
  /// shares: a question is answered once.
  final _looks = <String, Future<PanelLook>>{};

  /// Each agent a panel stands on, [since] then, or may stand on, its screen
  /// not shown yet, with null; and its [next] look, null while hc's answer to
  /// one is awaited.
  final _standing = <String, ({DateTime? since, Timer? next})>{};
  var _closed = false;

  /// Since when a panel stands on [agentId], as its last look found it; null
  /// with none.
  DateTime? since(String agentId) => _standing[agentId]?.since;

  /// Has a question of [agentId]'s own that may come in a moment looked for,
  /// and answered as it does ([answerOn]): until then no look finds it clear.
  /// With [looks] false, by the next look alone, whoever asks for it.
  void expect(String agentId, {bool looks = true}) {
    if (_closed) return;
    _expected[agentId] = Stopwatch()..start();
    if (!looks) return;
    unawaited(() async {
      try {
        // One under way may be past seeing that it's expected.
        await _looks[agentId]?.then((_) {}, onError: (_) {});
        await look(agentId);
      } on Object catch (error) {
        _unread(agentId, error);
      }
    }());
  }

  /// Whether a panel stands on [agentId], as its screen reads now, or once hc
  /// shows it, where a read of it is late already; a question Ruddr answers is
  /// answered first.
  ///
  /// Throws what hc throws within [within].
  Future<PanelLook> look(String agentId) =>
      _looks[agentId] ??= _look(agentId).whenComplete(() {
        _looks.remove(agentId)?.ignore();
      });

  Future<PanelLook> _look(String agentId) async {
    Stopwatch? answered;
    while (true) {
      final (:found, :screen) = await _seen(agentId);
      if (screen == null) return found;
      final keys = answerOn(agentId, screen);
      if (keys != null) {
        _expected.remove(agentId);
        if (answered == null) {
          await gateway.keys(agentId, keys);
          _log('answered $agentId\'s own question with ${keys.join(' ')}');
          answered = Stopwatch()..start();
        }
      }
      final waits = keys != null
          ? answered!.elapsed < drawnWithin
          : switch (_expected[agentId]) {
              final since? => since.elapsed < drawnWithin,
              null => false,
            };
      if (!waits || _closed) {
        _expected.remove(agentId);
        return sees(agentId, screen) ? PanelLook.stands : PanelLook.clear;
      }
      // Another panel stands already: what may come draws over it.
      if (keys == null && sees(agentId, screen)) return PanelLook.stands;
      await Future<void>.delayed(drawnEvery);
    }
  }

  /// [agentId]'s screen as it reads now; with none to read, what's [found] of
  /// it without one.
  Future<({PanelLook found, String? screen})> _seen(String agentId) async {
    if (panelOn(agentId) == null) return (found: PanelLook.clear, screen: null);
    if (_standing[agentId] case (:final since, next: null)) {
      return (
        found: since == null ? PanelLook.unseen : PanelLook.stands,
        screen: null,
      );
    }
    final read = gateway.read(agentId);
    final shown = await read
        .then<HcScreen?>((it) => it)
        .timeout(
          within,
          onTimeout: () => null,
        );
    if (shown != null) return (found: PanelLook.clear, screen: shown.text);
    _log('$agentId\'s screen isn\'t shown in $within: what\'s for it waits');
    final since = this.since(agentId);
    _await(agentId, since: since, next: null);
    unawaited(
      read.then<void>(
        (it) => _shownLate(agentId, it.text),
        onError: (Object error) => _unread(agentId, error),
      ),
    );
    return (
      found: since == null ? PanelLook.unseen : PanelLook.stands,
      screen: null,
    );
  }

  /// hc shows [agentId]'s [screen] at last. With no panel on it, that's told
  /// as a panel's close is, [every] later: by then what was refused meanwhile
  /// waits for it.
  void _shownLate(String agentId, String screen) {
    if (panelOn(agentId)?.call(screen) ?? false) {
      sees(agentId, screen);
      return;
    }
    _await(
      agentId,
      since: since(agentId),
      next: Timer(every, () => _clear(agentId)),
    );
  }

  /// Whether [screen], [agentId]'s as it reads now, shows a panel.
  bool sees(String agentId, String screen) {
    final stands = panelOn(agentId)?.call(screen) ?? false;
    if (!stands) {
      _clear(agentId);
      return false;
    }
    final before = since(agentId);
    _await(
      agentId,
      since: before ?? DateTime.now().toUtc(),
      next: _nextLook(agentId),
    );
    if (before == null) {
      _log('$agentId stands at a panel of its own');
      onChange(agentId);
    }
    return true;
  }

  /// Keeps [agentId] as one a panel stands on, or may, until its [next] look.
  void _await(
    String agentId, {
    required DateTime? since,
    required Timer? next,
  }) {
    _standing.remove(agentId)?.next?.cancel();
    if (_closed) {
      next?.cancel();
    } else {
      _standing[agentId] = (since: since, next: next);
    }
  }

  /// No panel stands on [agentId]: told if one did, or might have.
  void _clear(String agentId) {
    final before = _standing.remove(agentId);
    if (before == null) return;
    before.next?.cancel();
    _log('$agentId stands at no panel of its own');
    onChange(agentId);
  }

  Timer _nextLook(String agentId) =>
      Timer(every, () => unawaited(_again(agentId)));

  Future<void> _again(String agentId) async {
    // It went, or hc tells itself what it asks: what comes after looks anew.
    if (panelOn(agentId) == null) return _clear(agentId);
    try {
      await look(agentId);
    } on Object catch (error) {
      _unread(agentId, error);
    }
  }

  /// hc didn't show [agentId]'s screen, as [error] tells. With its terminal
  /// went its panel; with hc away, or its answer unreadable, it stands as it
  /// did, until a look tells.
  void _unread(String agentId, Object error) {
    if (error is HcException) return _clear(agentId);
    if (!_standing.containsKey(agentId)) return;
    _await(agentId, since: since(agentId), next: _nextLook(agentId));
  }

  /// Looks no more.
  void close() {
    _closed = true;
    for (final it in _standing.values) {
      it.next?.cancel();
    }
    _standing.clear();
    _expected.clear();
  }
}
