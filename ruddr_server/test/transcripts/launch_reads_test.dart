import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudePermissionMode,
        claudeReply,
        claudeTurnEnd,
        codexSettings,
        codexTurnContext;
import 'support/fixtures.dart';

/// What a transcript names its agent last ran with (SPEC §8.5; S48's
/// probes): Claude's latest reply's model, as asked, and its effort, then
/// its latest permission mode; Codex's latest turn context's model, effort
/// and approval policy, the model and effort of thread settings its
/// `/model` applied after it in their place (S85).
void main() {
  final at = DateTime.utc(2026, 11, 10, 5, 30);

  group(
    'Given a Claude transcript whose replies asked for claude-haiku-5-5 at low, then claude-haiku-4-5 at high, '
    'answered by claude-haiku-4-5-20251001, and whose permission mode went to default, then acceptEdits, since,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/claude.jsonl';
        await writeLines(path, [
          claudeReply(
            'first',
            'Ready.',
            at,
            tokens: 20000,
            requestedModel: 'claude-haiku-5-5',
            effort: 'low',
          ),
          claudeTurnEnd('first-end', at),
          claudeReply(
            'second',
            'Done.',
            at.add(const Duration(minutes: 1)),
            tokens: 21000,
            model: 'claude-haiku-4-5-20251001',
            requestedModel: 'claude-haiku-4-5',
            effort: 'high',
          ),
          claudeTurnEnd('second-end', at.add(const Duration(minutes: 1))),
          claudePermissionMode('default'),
          claudePermissionMode('acceptEdits'),
        ]);
      });

      test(
        'when its choices are read, '
        'then they are claude-haiku-4-5 as asked, high, and acceptEdits.',
        () async {
          expect(await launchNamedIn(AgentKind.claude, path), (
            model: 'claude-haiku-4-5',
            effort: 'high',
            permissionMode: 'acceptEdits',
          ));
        },
      );
    },
  );

  group(
    'Given a Claude transcript from before replies named what they asked for, its reply by claude-opus-5-5, '
    'then one Claude made up, and no permission mode line,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/older.jsonl';
        await writeLines(path, [
          claudeReply(
            'reply',
            'Ready.',
            at,
            tokens: 20000,
            model: 'claude-opus-5-5',
          ),
          claudeTurnEnd('end', at),
          claudeReply(
            'made-up',
            'No response requested.',
            at.add(const Duration(minutes: 1)),
            tokens: 20000,
            model: '<synthetic>',
          ),
        ]);
      });

      test(
        'when its choices are read, '
        'then its model is the one claude-opus-5-5 answered on, with no effort or permission mode.',
        () async {
          expect(await launchNamedIn(AgentKind.claude, path), (
            model: 'claude-opus-5-5',
            effort: null,
            permissionMode: null,
          ));
        },
      );
    },
  );

  group(
    'Given a Codex rollout whose turns ran gpt-6 at low on never, then gpt-6-luna at medium on on-request,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/codex.jsonl';
        await writeLines(path, [
          codexTurnContext('gpt-6', 'low', at, approval: 'never'),
          codexTurnContext('gpt-6-luna', 'medium', at),
        ]);
      });

      test(
        'when its choices are read, '
        'then they are gpt-6-luna, medium, and on-request.',
        () async {
          expect(await launchNamedIn(AgentKind.codex, path), (
            model: 'gpt-6-luna',
            effort: 'medium',
            permissionMode: 'on-request',
          ));
        },
      );
    },
  );

  group(
    'Given a Codex rollout whose last turn ran gpt-6-luna at low on on-request, '
    'then whose /model applied gpt-6.1-terra at high for its session,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/picked.jsonl';
        await writeLines(path, [
          codexTurnContext('gpt-6-luna', 'low', at),
          codexSettings(
            'gpt-6.1-terra',
            'high',
            at.add(const Duration(minutes: 1)),
          ),
        ]);
      });

      test(
        'when its choices are read, '
        'then they are gpt-6.1-terra, high, and the turn\'s on-request.',
        () async {
          expect(await launchNamedIn(AgentKind.codex, path), (
            model: 'gpt-6.1-terra',
            effort: 'high',
            permissionMode: 'on-request',
          ));
        },
      );
    },
  );

  group(
    'Given a Codex rollout whose /model applied gpt-6.1-terra at high, '
    'then whose next turn ran gpt-6-luna at xhigh on never,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/turned.jsonl';
        await writeLines(path, [
          codexSettings('gpt-6.1-terra', 'high', at),
          codexTurnContext(
            'gpt-6-luna',
            'xhigh',
            at.add(const Duration(minutes: 1)),
            approval: 'never',
          ),
        ]);
      });

      test(
        'when its choices are read, '
        'then they are that turn\'s gpt-6-luna, xhigh, and never.',
        () async {
          expect(await launchNamedIn(AgentKind.codex, path), (
            model: 'gpt-6-luna',
            effort: 'xhigh',
            permissionMode: 'never',
          ));
        },
      );
    },
  );
}
