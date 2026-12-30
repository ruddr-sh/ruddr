import 'dart:async';

import '../generated/protocol.dart' show AgentKind;

/// Where a name that no reader knows was met (S848), in the words the server's
/// log says it by: these alone, never one an agent's program wrote.
enum UnreadIn {
  line('line'),
  lineWithout('line without'),
  userBlock('user block'),
  assistantBlock('assistant block'),
  laterBlock('assistant block after its first'),
  queuedBlock('queued message block'),
  queueOperation('queue operation'),
  attachment('attachment'),
  queuedMode('queued command mode'),
  systemSubtype('system subtype'),
  stopReason('stop reason'),
  event('event'),
  responseItem('response item'),
  messagePart('message part'),
  messagePhase('message phase'),
  step('step'),
  stepWithout('step without'),
  stepStatus('step status'),
  restLine('rest line'),
  turn('turn'),
  turnStep('turn step'),
  startHook('SessionStart hook without'),
  askHook('permission hook without'),
  statusLine('status line'),
  statusLineWithout('status line without'),
  usageWindow('usage window'),
  dialog("a dialog it doesn't know");

  const UnreadIn(this.words);

  final String words;
}

/// Hears a [name] an agent's program wrote where its [reader] knows none such
/// (S848), as `frame-link` of a [UnreadIn.line]: the reader's default branch
/// alone calls it, for a name it neither reads nor leaves out on purpose.
typedef OnUnread = void Function(UnreadIn reader, Object? name);

/// What the server's log says of the names the agents' programs write that no
/// reader of Ruddr's knows (S848): each program updates itself, and a line
/// passed over in silence is a reply missing with nobody knowing why. One for
/// all the agents: each by its agent, its program's version, the reader and
/// the name, a line the first time it's met, and one [every] and as the server
/// stops for each met again since, with how many it met since the server
/// started. A name alone is told, never what it holds ([sayable]).
final class UnreadNames {
  UnreadNames({required this.log, this.every = const Duration(hours: 1)});

  /// Where each line goes.
  final void Function(String line) log;

  /// How often the names met again are told.
  final Duration every;

  final _met = <_Met, ({int times, int told})>{};

  /// How many names each version of an agent's program was told of, and the
  /// most: one that wrote ids where names go would else fill the log. The log
  /// says so once, and the next version begins its own.
  final _names = <(AgentKind, String), int>{};
  static const most = 200;

  Timer? _timer;

  /// Tells the names met again [every], until [close].
  void start() => _timer ??= Timer.periodic(every, (_) => tellCounts());

  /// Tells the names met again, as the server stops, and no more after.
  void close() {
    _timer?.cancel();
    _timer = null;
    tellCounts();
  }

  /// Takes [name], which [agent]'s [reader] met and doesn't know, as its
  /// program's [version] wrote it, in chat [chatId], where it's known.
  void met(
    AgentKind agent,
    UnreadIn reader,
    Object? name, {
    String? version,
    int? chatId,
  }) {
    final key = (
      agent: agent,
      version: _versionOf(version),
      reader: reader,
      name: sayable(name),
    );
    if (_met[key] case (:final times, :final told)) {
      _met[key] = (times: times + 1, told: told);
      return;
    }
    final names = _names[(agent, key.version)] ?? 0;
    if (names > most) return;
    _names[(agent, key.version)] = names + 1;
    if (names == most) {
      log(
        '${agent.name} ${key.version}: more than $most new names, and no '
        'more of them are told',
      );
      return;
    }
    _met[key] = (times: 1, told: 1);
    log(
      '${_words(key)} is new to Ruddr'
      '${chatId == null ? '' : ', first in chat $chatId'}',
    );
  }

  /// Tells each name met again since it was last told, with how many times it
  /// was since the server started.
  void tellCounts() {
    for (final MapEntry(:key, value: (:times, :told)) in [..._met.entries]) {
      if (times == told) continue;
      _met[key] = (times: times, told: times);
      log('${_words(key)} came $times times since the server started');
    }
  }

  static String _words(_Met met) => [
    '${met.agent.name} ${met.version}:',
    met.reader.words,
    // A dialog has no name, and nothing it shows is told.
    if (met.reader != UnreadIn.dialog) met.name,
  ].join(' ');

  /// [name] as the log may say it: letters, digits and `_ - . :`, 60 at most,
  /// as a program names a thing; else that it isn't one, as it could hold
  /// anything of yours. One with a `/` is taken for a path.
  static String sayable(Object? name) => switch (name) {
    null => '(no name)',
    final String name when _name.hasMatch(name) => name,
    _ => "(a name that isn't one)",
  };

  static final _name = RegExp(r'^[A-Za-z0-9_\-.:]{1,60}$');

  /// [version] as the log may say it: a number's, as `2.1.370` or `0.180.0-rc.1`.
  static String _versionOf(String? version) =>
      version != null && _version.hasMatch(version)
      ? version
      : '(version unknown)';

  static final _version = RegExp(
    r'^\d{1,6}(?:\.\d{1,6}){1,3}(?:[-+][0-9A-Za-z.]{1,20})?$',
  );
}

typedef _Met = ({
  AgentKind agent,
  String version,
  UnreadIn reader,
  String name,
});
