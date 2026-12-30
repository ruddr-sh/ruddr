@Tags(['hc'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../tool/live/agents.dart';
import '../../tool/live/into_kit.dart';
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
  /// what each left in its kit.
  Future<({List<String> failed, Map<String, String> kept})> recorded(
    LiveAgent agent, {
    Map<String, String> differs = const {},
    Duration patience = const Duration(seconds: 40),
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
