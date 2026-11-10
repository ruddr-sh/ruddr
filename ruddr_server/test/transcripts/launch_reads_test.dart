import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePermissionMode, claudeReply, claudeTurnEnd;
import 'support/fixtures.dart';

/// What a transcript names its agent last ran with (SPEC §8.5; S48's
/// probes): Claude's latest reply's model, as asked, and its effort, then
/// its latest permission mode; Codex's latest turn context's model, effort
/// and approval policy.
void main() {
  final at = DateTime.utc(2026, 11, 10, 5, 30);

  /// Codex's line of a turn's context.
  String codexTurn(String model, String effort, String approval) => jsonEncode({
    'timestamp': at.toIso8601String(),
    'type': 'turn_context',
    'payload': {
      'cwd': '/work',
      'approval_policy': approval,
      'model': model,
      'effort': effort,
      'summary': 'none',
    },
  });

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
          codexTurn('gpt-6', 'low', 'never'),
          codexTurn('gpt-6-luna', 'medium', 'on-request'),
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
}
