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
final class AgentPanels {
  AgentPanels(
    this.gateway, {
    required this.panelOn,
    required this.onChange,
    this.every = const Duration(seconds: 1),
    this.within = const Duration(seconds: 10),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final HcGateway gateway;

  /// How an agent's screen shows a panel of its own, by its terminal; null
  /// for one whose panels Ruddr doesn't know, and one hc tells is blocked.
  final bool Function(String screen)? Function(String agentId) panelOn;

  /// Told once a panel stands on an agent, and once words may go into it
  /// again: its panel closed, or its screen shown at last, with none.
  final void Function(String agentId) onChange;

  /// How long a panel found is left before its next look.
  final Duration every;

  /// How long hc has to show a screen before what's for its agent waits.
  final Duration within;
  final void Function(String message) _log;

  /// Each agent a panel stands on, [since] then, or may stand on, its screen
  /// not shown yet, with null; and its [next] look, null while hc's answer to
  /// one is awaited.
  final _standing = <String, ({DateTime? since, Timer? next})>{};
  var _closed = false;

  /// Since when a panel stands on [agentId], as its last look found it; null
  /// with none.
  DateTime? since(String agentId) => _standing[agentId]?.since;

  /// Whether a panel stands on [agentId], as its screen reads now, or once hc
  /// shows it, where a read of it is late already.
  ///
  /// Throws what hc throws within [within].
  Future<PanelLook> look(String agentId) async {
    if (panelOn(agentId) == null) return PanelLook.clear;
    if (_standing[agentId] case (:final since, next: null)) {
      return since == null ? PanelLook.unseen : PanelLook.stands;
    }
    final read = gateway.read(agentId);
    final shown = await read
        .then<HcScreen?>((it) => it)
        .timeout(
          within,
          onTimeout: () => null,
        );
    if (shown != null) {
      return sees(agentId, shown.text) ? PanelLook.stands : PanelLook.clear;
    }
    _log('$agentId\'s screen isn\'t shown in $within: what\'s for it waits');
    final since = this.since(agentId);
    _await(agentId, since: since, next: null);
    unawaited(
      read.then<void>(
        (it) => _shownLate(agentId, it.text),
        onError: (Object error) => _unread(agentId, error),
      ),
    );
    return since == null ? PanelLook.unseen : PanelLook.stands;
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
  }
}
