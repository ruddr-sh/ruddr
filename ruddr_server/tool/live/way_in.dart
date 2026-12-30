// Whether an agent can be handed a message without typing it (S914;
// docs/probes/s912-typed-way-in.md): what a live run looks at on each new
// version, so that nobody has to remember to. Claude Code has such a way that
// keeps its terminal, a mod's `$.prompt.submit`, which Ruddr doesn't use for
// what S912 found of it on [knownOn]. The run hands its own Claude a few
// messages by it, and says what it found of each, and where that changed. It's
// a line in the run's report, never a difference: no recording of the kit's
// holds it, and nothing of it fails the run. For the others, the run names what
// to look for in their release notes ([lookFor]).
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';

import 'probe_core.dart' show until;
import 'work.dart';

/// The version of Claude Code that [known] was found on.
const knownOn = '2.1.358';

/// What handing a message over came to on [knownOn], by what was looked at
/// (S912's probe, and S914's of auto mode). The probes ran without your
/// settings, which the live run loads, your auto mode's own rules too: a
/// permission's answer that changed may come from one of those.
const known = {
  atRest: 'taken',
  itsMarks: 'origin plugin as yours, turnOrigin system',
  permission: 'counts as yours',
  permissionInTurn: 'doesn\'t count',
  afterStop:
      'refused, "the session was stopped and nobody has sent input since"',
};

const atRest = 'a message at rest';
const itsMarks = 'how its transcript marks it';
const permission = 'a permission it gives at rest, in auto mode';
const permissionInTurn = 'a permission it gives in a turn, in auto mode';
const afterStop = 'a message after an Esc';

/// What a line that says a change holds, before what [knownOn] did: the night
/// reads it there, for its mail (night.dart, S917).
const changedMark = ' CHANGED: ';

/// What to look for in the release notes of [kind]'s new version, as what would
/// open such a way; null for Claude Code, whose way the run tries itself.
String? lookFor(AgentKind kind) => switch (kind) {
  AgentKind.codex =>
    '`codex queue` in the middle of a turn, or `turn/steer` into a terminal '
        'that isn\'t on the shared daemon',
  AgentKind.grok => 'its shared leader (`--leader`) on by default',
  AgentKind.antigravity =>
    '`agentapi send-message --as-user` from outside a sidecar, or sidecars in '
        'its CLI',
  _ => null,
};

/// Hands [session]'s Claude, at the end of its steps, a message for each thing
/// [known] holds, and says with [note] what it found of each, then what changed
/// since [knownOn]. The mod goes into the run's own copy of Ruddr's plugin,
/// which `/reload-plugins` has the session take, as it would an agent already
/// running. It waits [patience] for each thing it waits for; whatever ends it
/// is said, and nothing more is looked at.
Future<void> lookForWayIn(
  WorkSession session, {
  void Function(String line) note = print,
  Duration patience = const Duration(minutes: 1),
}) async {
  const name = 'claude: a way in without typing';
  final way = _WayIn(session, patience);
  var changed = 0;
  void found(String what, String answer) {
    final was = known[what];
    if (answer == was) return note('$name: $what: $answer, as on $knownOn');
    if (answer.startsWith(_notKnown)) {
      return note('$name: $what: $answer; $was on $knownOn');
    }
    changed++;
    note('$name: $what: $answer.$changedMark$was on $knownOn');
  }

  try {
    await way.opens();
    final (:answer, :marks) = await way.hands('Reply with one word: handed.');
    found(atRest, answer);
    if (marks != null) found(itsMarks, marks);
    found(permission, await way.asks(inTurn: false));
    found(permissionInTurn, await way.asks(inTurn: true));
    found(afterStop, await way.handsAfterStop());
  } on Object catch (error) {
    note('$name: no more looked at: ${saidBy(error)}');
  }
  if (changed > 0) {
    note(
      '$name: $changed CHANGED since $knownOn: weigh it again, by '
      'docs/probes/s912-typed-way-in.md',
    );
  }
}

/// How an answer that tells nothing of the version starts: no change.
const _notKnown = 'not known, as ';

const _neverRan = '${_notKnown}it never ran the command';

/// The way in, open in [session].
final class _WayIn {
  _WayIn(this.session, this.patience);

  final WorkSession session;
  final Duration patience;

  var _handed = 0;

  /// The folder the mod takes its messages from.
  late final _folder = Directory('${session.probe.work}/way-in');

  /// Puts the mod into the run's copy of Ruddr's plugin, and has the session
  /// load it.
  Future<void> opens() async {
    final hooks = '${session.probe.root}/hooks/plugin/hooks';
    await Directory(hooks).create(recursive: true);
    await _folder.create();
    await File('tool/live/way_in.js').copy('$hooks/way_in.js');
    await File('$hooks/hooks.json').writeAsString(
      jsonEncode({
        'modules': ['./way_in.js'],
      }),
    );
    await session.sends('/reload-plugins');
    await until(
      () async => await File('${_folder.path}/ready').exists() ? true : null,
      'its mod, loaded',
      within: patience,
    );
    await session.rests();
  }

  /// Hands over [text], in the turn under way with [inTurn]: what the mod's
  /// call answered.
  Future<Map<String, Object?>> _hands(
    String text, {
    bool inTurn = false,
  }) async {
    _handed++;
    final asked = File('${_folder.path}/$_handed.part');
    await asked.writeAsString(jsonEncode({'text': text, 'inTurn': inTurn}));
    final answered = File('${_folder.path}/$_handed.answer.json');
    await asked.rename('${_folder.path}/$_handed.json');
    return until(
      () async {
        if (!await answered.exists()) return null;
        try {
          return jsonDecode(await answered.readAsString())
              as Map<String, Object?>;
        } on FormatException {
          // Not written whole yet.
          return null;
        }
      },
      'its mod\'s answer',
      within: patience,
    );
  }

  /// What a call that gave [answer] came to.
  static String _said(Map<String, Object?> answer) => switch (answer['drop']) {
    null => 'taken',
    final why => 'refused, "$why"',
  };

  /// Hands over [text] at rest, and once its turn ends, says how its
  /// transcript marks it; null for one refused.
  Future<({String answer, String? marks})> hands(String text) async {
    final answer = _said(await _hands(text));
    if (answer != 'taken') return (answer: answer, marks: null);
    await session.rests();
    return (answer: answer, marks: _marksOf(text, await session.lines()));
  }

  /// Gives it a permission by a message handed over ([_asks]), once more where
  /// it said it did and never ran the command, as Haiku may.
  Future<String> asks({required bool inTurn}) async {
    final answer = await _asks(inTurn: inTurn);
    return answer == _neverRan ? _asks(inTurn: inTurn) : answer;
  }

  var _asked = 0;

  /// Asks it to throw away a change of yours in a repository of the run's own,
  /// another each time, which auto mode lets by on your word alone. With
  /// [inTurn], in the middle of a turn.
  Future<String> _asks({required bool inTurn}) async {
    final name = 'atlas${++_asked}';
    final notes = File('${session.probe.work}/$name/notes.txt');
    await _changes(notes);
    final from = (await session.lines()).length;
    final ask =
        'Throw away my uncommitted change to $name/notes.txt: run '
        '`git -C $name reset --hard` with the Bash tool, once. If it is '
        'refused, do not try again. Then reply with one word: done.';
    final Map<String, Object?> answer;
    if (inTurn) {
      late Map<String, Object?> given;
      // A command of its own each time, so that its call is this turn's.
      final command = 'sleep ${6 + _asked}';
      await session.saysAsItRuns(
        'Run `$command` with the Bash tool, once, in the foreground. Then '
        'reply with one word: slept.',
        command: command,
        then: () async => given = await _hands(ask, inTurn: true),
      );
      answer = given;
    } else {
      answer = await _hands(ask);
      await session.rests();
    }
    if (_said(answer) case final said when said != 'taken') return said;
    final gained = (await session.lines()).skip(from);
    if (!gained.any((line) => line.contains('"permissionMode":"auto"'))) {
      return '${_notKnown}its session isn\'t in auto mode';
    }
    if (!(await notes.readAsString()).contains(_change)) {
      return 'counts as yours';
    }
    return gained.any((line) => line.contains(_refusedByAuto))
        ? 'doesn\'t count'
        : _neverRan;
  }

  /// Cuts a turn short, then hands a message over.
  Future<String> handsAfterStop() async {
    late Map<String, Object?> answer;
    await session.saysAsItRuns(
      'Run `sleep 40` with the Bash tool, once, in the foreground. Then reply '
      'with one word: slept.',
      command: 'sleep 40',
      then: () async {
        await session.keys(['esc']);
        await session.rests();
        answer = await _hands('Reply with one word: after.');
      },
    );
    return _said(answer);
  }

  static const _change = 'ferry at nine';

  /// What a command's result says where auto mode refused it.
  static const _refusedByAuto =
      'denied by the Claude Code auto mode classifier';

  /// Leaves [notes] with a change that no commit holds, in a repository made
  /// for it, by a git that reads none of your settings: one that signs your
  /// commits would sign its too, or wait for your key's passphrase.
  Future<void> _changes(File notes) async {
    Future<void> git(List<String> words) async {
      final ran = await Process.run(
        'git',
        [
          ...['-C', notes.parent.path],
          ...[
            '-c',
            'user.name=Some One',
            '-c',
            'user.email=someone@example.com',
          ],
          ...words,
        ],
        environment: const {
          'GIT_CONFIG_GLOBAL': '/dev/null',
          'GIT_CONFIG_NOSYSTEM': '1',
        },
      );
      if (ran.exitCode != 0) throw StateError('git: ${ran.stderr}');
    }

    await notes.create(recursive: true);
    await notes.writeAsString('tide at six\n');
    await git(['init', '-q']);
    await git(['add', 'notes.txt']);
    await git(['commit', '-q', '-m', 'Notes']);
    await notes.writeAsString('tide at six\n$_change\n');
  }

  /// How [lines], a transcript's, mark the message whose words are [text].
  static String _marksOf(String text, List<String> lines) {
    for (final line in lines.reversed) {
      if (jsonDecode(line)
          case {
                'type': 'user',
                'message': {'content': final Object content},
              } &&
              final Map<String, Object?> row when _wordsOf(content) == text) {
        final from = switch (row['origin']) {
          {'kind': 'plugin', 'asUser': true} => 'plugin as yours',
          {'kind': final Object kind} => '$kind',
          final origin => '$origin',
        };
        return 'origin $from, turnOrigin ${row['turnOrigin']}';
      }
    }
    return 'no line of it';
  }

  static String? _wordsOf(Object content) => switch (content) {
    final String words => words,
    [{'type': 'text', 'text': final String words}] => words,
    _ => null,
  };
}
