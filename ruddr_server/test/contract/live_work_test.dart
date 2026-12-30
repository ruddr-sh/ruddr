@Tags(['hc'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../tool/live/agents.dart';
import '../../tool/live/into_kit.dart';
import '../../tool/live/way_in.dart';
import '../../tool/live/work.dart';
import '../support/executables.dart' show copyExecutable;
import '../support/scratch_files.dart' show takeAway;

/// A live run's work session (S850; tool/live/work.dart), each step on a
/// stand-in of its agent (support/work_agent.py), on a scratch hc core: what
/// its transcript gains goes into the kit under the step's own name.
void main() {
  late Directory scratch;

  setUp(() async => scratch = await Directory.systemTemp.createTemp('work.'));
  tearDown(() => takeAway(scratch));

  /// Records the work session of [agent]'s stand-in, which [differs] from it as
  /// its environment says (support/work_agent.py): the steps that failed, and
  /// what each left in its kit. With [said], it looks for a way in without typing
  /// at its end, and says there what it found.
  Future<({List<String> failed, Map<String, String> kept})> recorded(
    LiveAgent agent, {
    Map<String, String> differs = const {},
    Duration patience = const Duration(seconds: 40),
    List<String>? said,
  }) async {
    final cli = copyExecutable(
      'test/contract/support/work_agent.py',
      '${scratch.path}/bin/${agent.name}',
    );
    final failed = await recordWork(
      agent,
      '${scratch.path}/raw/work',
      '${Directory.current.path}/hooks',
      cli: cli.path,
      exports: {
        'WORK_AGENT_FOLDER': scratch.path,
        'CODEX_HOME': scratch.path,
        ...differs,
      },
      note: (_) {},
      patience: patience,
      then: said == null
          ? null
          : (session) => lookForWayIn(
              session,
              note: said.add,
              patience: const Duration(seconds: 15),
            ),
    );
    final kit = '${scratch.path}/kit';
    final paths = await intoKit(
      agent.kind,
      '${scratch.path}/raw',
      kit,
      const {},
    );
    return (
      failed: failed,
      kept: {
        for (final path in paths) path: File('$kit/$path').readAsStringSync(),
      },
    );
  }

  test(
    'Given a Claude, '
    'when a live run records its work session, '
    'then its kit has each step, holding what the step is for.',
    () async {
      final (:failed, :kept) = await recorded(LiveAgent.claude);

      expect(failed, isEmpty);
      expect(kept, {
        'work/left_running.jsonl': contains('<task-notification>'),
        'work/queued.jsonl': contains('"operation":"enqueue"'),
        'work/stopped.jsonl': contains('[Request interrupted by user'),
        'work/files.jsonl': allOf(
          contains('"name":"Write"'),
          contains('"name":"Edit"'),
        ),
        'work/pasted.jsonl': contains('tide 40'),
        'work/goal_met.jsonl': contains('"met":true'),
        'work/goal_cleared.jsonl': allOf(
          contains('"met":true'),
          contains('"sentinel":true'),
        ),
        'work/woken.jsonl': contains('scheduled_task_fire'),
        'work/compacted.jsonl': allOf(
          contains('compact_boundary'),
          contains('Reply with one word: after.'),
        ),
      });
    },
  );

  test(
    'Given a Codex whose account lists a model with the effort persistent, '
    'when a live run records its work session, '
    'then its kit has each step, and where its goal stood after each, its launch on a list without that effort.',
    () async {
      await File('${scratch.path}/models_cache.json').writeAsString(
        jsonEncode({
          'models': [
            {
              'slug': 'gpt-6-luna',
              'supported_reasoning_levels': [
                {'effort': 'low'},
                {'effort': 'persistent'},
              ],
            },
          ],
        }),
      );

      final (:failed, :kept) = await recorded(LiveAgent.codex);

      expect(failed, isEmpty);
      expect(kept, {
        'work/left_running.jsonl': contains('"process_id":"81943"'),
        'work/queued.jsonl': contains('the word zeta'),
        'work/stopped.jsonl': contains('turn_aborted'),
        'work/files.jsonl': allOf(
          contains('"phase":"commentary"'),
          contains('"type":"FileChange"'),
        ),
        'work/goal_paused.jsonl': contains('"status":"paused"'),
        'work/goal_paused.goal.json':
            '{"goal":{"objective":"tide","status":"paused"}}\n',
        'work/goal_cleared.jsonl': isNotEmpty,
        'work/goal_cleared.goal.json': '{"goal":null}\n',
        'work/compacted.jsonl': contains('"type":"compacted"'),
        'work/compacted.goal.json': '{"goal":null}\n',
      });
      final launched = File('${scratch.path}/argv').readAsStringSync();
      final list = RegExp(
        r'model_catalog_json=\\"([^"\\]+)',
      ).firstMatch(launched)![1]!;
      expect(
        jsonDecode(File(list).readAsStringSync()),
        {
          'models': [
            {
              'slug': 'gpt-6-luna',
              'supported_reasoning_levels': [
                {'effort': 'low'},
              ],
            },
          ],
        },
      );
    },
  );

  test(
    'Given a Claude that never wakes itself, '
    'when a live run records its work session, '
    'then that step alone fails, naming its recording and what never came.',
    () async {
      final (:failed, :kept) = await recorded(
        LiveAgent.claude,
        differs: {'WORK_AGENT_DEAF': 'CronCreate'},
        patience: const Duration(seconds: 8),
      );

      expect(failed, ['work/woken.jsonl: never came: its rest']);
      expect(
        [
          kept.containsKey('work/woken.jsonl'),
          kept.containsKey('work/compacted.jsonl'),
        ],
        [false, true],
      );
    },
  );

  test(
    'Given a Claude that asks before it runs `sleep 6`, '
    'when a live run records its work session, '
    'then that step alone fails, and the ones after it are recorded.',
    () async {
      final (:failed, :kept) = await recorded(
        LiveAgent.claude,
        differs: {'WORK_AGENT_ASKS': 'sleep 6'},
      );

      expect(
        [
          for (final each in failed) each.split(': ').first,
          kept.containsKey('work/queued.jsonl'),
          kept.containsKey('work/stopped.jsonl'),
          kept.containsKey('work/compacted.jsonl'),
        ],
        ['work/queued.jsonl', false, true, true],
      );
    },
  );

  test(
    'Given a Claude that goes on through Escape and writes no file, '
    'when a live run records its work session, '
    'then those two steps fail, each naming what never came.',
    () async {
      final (:failed, kept: _) = await recorded(
        LiveAgent.claude,
        differs: {'WORK_AGENT_IGNORES': 'sleep 40,Write tool'},
        patience: const Duration(seconds: 8),
      );

      expect(failed, [
        'work/stopped.jsonl: never came: its turn cut short',
        'work/files.jsonl: never came: its write of the file',
      ]);
    },
  );

  test(
    "Given a Codex whose goals can't be read, "
    'when a live run records its work session, '
    'then what fails is where its goal stood, and each step is recorded.',
    () async {
      final (:failed, :kept) = await recorded(
        LiveAgent.codex,
        differs: {'WORK_AGENT_GOALS_UNREAD': 'true'},
      );

      expect(
        [for (final each in failed) each.split(': ').first],
        [
          'work/goal_paused.goal.json',
          'work/goal_cleared.goal.json',
          'work/compacted.goal.json',
        ],
      );
      expect(kept.keys, [
        for (final step in workOf(AgentKind.codex)) 'work/${step.name}.jsonl',
      ]);
    },
  );

  test(
    'Given a Claude that takes what a mod hands over as 2.1.358 did, '
    "when a live run looks for a way in without typing at its work session's end, "
    'then it says each thing found, as on 2.1.358, and the kit holds none of it (S914).',
    () async {
      final said = <String>[];

      final (:failed, :kept) = await recorded(LiveAgent.claude, said: said);

      expect(said, [
        for (final MapEntry(key: what, value: answer) in known.entries)
          'claude: a way in without typing: $what: $answer, as on 2.1.358',
      ]);
      expect(failed, isEmpty);
      expect(kept.values, everyElement(isNot(contains('one word: handed'))));
    },
  );

  test(
    'Given a Claude that takes what a mod hands over as what you typed, '
    "when a live run looks for a way in without typing at its work session's end, "
    'then it says what changed since 2.1.358, and that it is worth weighing again, and nothing fails (S914).',
    () async {
      final said = <String>[];

      final (:failed, kept: _) = await recorded(
        LiveAgent.claude,
        differs: {'WORK_AGENT_WAY': 'yours'},
        said: said,
      );

      const name = 'claude: a way in without typing:';
      expect(said, [
        '$name a message at rest: taken, as on 2.1.358',
        '$name how its transcript marks it: origin human, turnOrigin human. '
            'CHANGED: origin plugin as yours, turnOrigin system on 2.1.358',
        '$name a permission it gives at rest, in auto mode: counts as yours, '
            'as on 2.1.358',
        '$name a permission it gives in a turn, in auto mode: counts as yours. '
            "CHANGED: doesn't count on 2.1.358",
        '$name a message after an Esc: taken. CHANGED: refused, "the session '
            'was stopped and nobody has sent input since" on 2.1.358',
        '$name 3 CHANGED since 2.1.358: weigh it again, by '
            'docs/probes/s912-typed-way-in.md',
      ]);
      expect(failed, isEmpty);
    },
  );

  test(
    "Given a Claude whose session isn't in auto mode and lets every request by, "
    "when a live run looks for a way in without typing at its work session's end, "
    'then it says that neither permission is known, and why, and names no change of them (S914).',
    () async {
      final said = <String>[];

      await recorded(
        LiveAgent.claude,
        differs: {'WORK_AGENT_MODE': 'bypassPermissions'},
        said: said,
      );

      const why = "not known, as its session isn't in auto mode; ";
      expect(
        said.where((line) => line.contains('a permission it gives')),
        [
          'claude: a way in without typing: a permission it gives at rest, in '
              'auto mode: ${why}counts as yours on 2.1.358',
          'claude: a way in without typing: a permission it gives in a turn, in '
              "auto mode: ${why}doesn't count on 2.1.358",
        ],
      );
    },
  );

  test(
    'Given a Claude that loads no mod, '
    "when a live run looks for a way in without typing at its work session's end, "
    'then it says that it looked at nothing, and why, and nothing fails (S914).',
    () async {
      final said = <String>[];

      final (:failed, kept: _) = await recorded(
        LiveAgent.claude,
        differs: {'WORK_AGENT_WAY': 'none'},
        said: said,
      );

      expect(said, [
        'claude: a way in without typing: no more looked at: never came: its '
            'mod, loaded',
      ]);
      expect(failed, isEmpty);
    },
  );

  test(
    'Given the four agents a live run records, '
    'when it is asked what to look for in their release notes, '
    'then it names something for each but Claude, whose way in it tries itself (S914).',
    () {
      final named = {
        for (final agent in [
          LiveAgent.claude,
          LiveAgent.codex,
          LiveAgent.grok,
          LiveAgent.antigravity,
        ])
          agent.name: lookFor(agent.kind) != null,
      };

      expect(named, {
        'claude': false,
        'codex': true,
        'grok': true,
        'antigravity': true,
      });
    },
  );

  test(
    'Given what a Claude and a Codex each wrote of two answers, one in two lines, '
    'when their tokens are counted, '
    'then each answer counts once, with what its cache read.',
    () {
      String claude(String id, int output) => jsonEncode({
        'type': 'assistant',
        'message': {
          'id': id,
          'usage': {
            'input_tokens': 10,
            'cache_read_input_tokens': 200,
            'cache_creation_input_tokens': 30,
            'output_tokens': output,
          },
        },
      });
      String codex(int total) => jsonEncode({
        'payload': {
          'type': 'token_count',
          'info': {
            'last_token_usage': {'total_tokens': total},
          },
        },
      });

      final took = [
        tokensOf([claude('a', 1), claude('a', 5), claude('b', 5)]),
        tokensOf([codex(240), '{"type":"compacted"}', codex(260)]),
      ];

      expect(took, [(calls: 2, tokens: 490), (calls: 2, tokens: 500)]);
    },
  );

  test('Given Grok, whose live run is on demand alone, '
      'when its work session is asked for, '
      'then it has no steps.', () {
    expect(workOf(AgentKind.grok), isEmpty);
  });
}
