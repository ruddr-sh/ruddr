import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';

/// Grok's transcript as its chat reads it (S317; GrokAdapter): its reader's
/// lines, from its store, its words a progress note where a later call of
/// their turn follows them, else its reply, its calls by their tool, a
/// file's leading its line (L277), drawn ended, what its session runs on
/// read for its context window (S348); and the server's own lines, a turn's end, a compaction, what
/// it runs on, and its stop on its login (S318).
void main() {
  final adapter = programOf(AgentKind.grok)!.adapter();

  /// The line of Grok's kit's transcript [phase] whose `type`, or whose
  /// `grok` for the server's own, is [kind]: its first.
  String lineOf(String phase, String kind) => Kit.named('grok')
      .lines('transcripts/$phase.jsonl')
      .firstWhere(
        (line) => switch (jsonDecode(line)) {
          {'type': final type} || {'grok': final type} => type == kind,
          _ => false,
        },
      );

  test(
    'Given Grok\'s recorded image turn, whose one call read the image you sent, '
    'when its call\'s line is read, '
    'then it is a read call, ended, its file the image, which leads its line.',
    () {
      final entry = adapter.parse(lineOf('image', 'toolCall')) as ItemEntry;
      const image =
          '/tmp/claude-1000/s/671188111030/scratchpad/g317/guardtmp/tmp-run.Td1hA7/'
          'hc.AHGVNG/images/1/20261205T042231.485Z-square.png';

      expect(
        (
          entry.item.kind,
          entry.item.toolName,
          entry.item.toolSummary,
          entry.item.running,
        ),
        (ChatItemKind.toolCall, 'read', image, false),
      );
      expect(entry.item.toolFiles, [image]);
    },
  );

  test(
    'Given Grok\'s recorded first turn, whose call ran `ls`, '
    'when its call\'s line is read, '
    'then it is a command, ended, by what it ran.',
    () {
      final entry = adapter.parse(lineOf('turn', 'toolCall')) as ItemEntry;

      expect(
        (
          entry.item.kind,
          entry.item.toolName,
          entry.item.toolSummary,
          entry.item.running,
        ),
        (ChatItemKind.toolCall, 'command', 'ls', false),
      );
    },
  );

  test(
    'Given Grok\'s recorded first turn, its store\'s model kept out of its kit, '
    'when what its session runs on is read, '
    'then it tells no window.',
    () {
      final entry = adapter.parse(lineOf('turn', 'runsOn')) as WindowEntry;

      expect(entry.window, isNull);
    },
  );

  test(
    'Given its reader\'s line that its session runs gpt-6-luna with a 272k context, '
    'when that line is read, '
    'then it tells a window of 272,000 tokens.',
    () {
      final entry =
          adapter.parse(
                '{"type":"runsOn","id":"runsOn","model":"gpt-6-luna","context":"272k"}',
              )
              as WindowEntry;

      expect(entry.window, 272000);
    },
  );

  test(
    'Given its reader\'s line that its session runs gpt-6-luna with a 1m context, '
    'when that line is read, '
    'then it tells a window of 1,000,000 tokens.',
    () {
      final entry =
          adapter.parse(
                '{"type":"runsOn","id":"runsOn","model":"gpt-6-luna","context":"1m"}',
              )
              as WindowEntry;

      expect(entry.window, 1000000);
    },
  );

  test(
    'Given its reader\'s line that its session runs Composer 2.5, which names no context, '
    'when that line is read, '
    'then it tells no window.',
    () {
      final entry =
          adapter.parse(
                '{"type":"runsOn","id":"runsOn","model":"composer-2.5"}',
              )
              as WindowEntry;

      expect(entry.window, isNull);
    },
  );

  test(
    'Given its reader\'s line naming a context past any model\'s, 1000000000000000000000k, '
    'when that line is read, '
    'then it tells no window.',
    () {
      final entry =
          adapter.parse(
                '{"type":"runsOn","id":"runsOn","model":"gpt-6-luna","context":"1000000000000000000000k"}',
              )
              as WindowEntry;

      expect(entry.window, isNull);
    },
  );

  test(
    'Given words of Grok\'s that a later call of their turn follows, its reader\'s line marking them a note, '
    'when the line is read, '
    'then they are a progress note.',
    () {
      final entry =
          adapter.parse(
                jsonEncode({
                  'type': 'assistantText',
                  'id': 'm1:0',
                  'at': '2026-12-05T01:07:17.000Z',
                  'text': 'Listing.',
                  'note': true,
                }),
              )
              as ItemEntry;

      expect(
        (entry.item.kind, entry.item.text),
        (
          ChatItemKind.progressNote,
          'Listing.',
        ),
      );
    },
  );

  test(
    'Given Grok\'s recorded first turn, its reply 0 entries., '
    'when its reply\'s line is read, '
    'then it is its reply.',
    () {
      final entry = adapter.parse(lineOf('turn', 'assistantText')) as ItemEntry;

      expect(
        (entry.item.kind, entry.item.text),
        (
          ChatItemKind.assistantText,
          '0 entries.',
        ),
      );
    },
  );

  test(
    'Given Grok\'s recorded first turn, its end told by the server at its rest, '
    'when that line is read, '
    'then its turn ends as its usage.json ended it.',
    () {
      expect(
        adapter.parse(lineOf('turn', 'turn')),
        isA<TurnFinished>().having(
          (entry) => entry.at,
          'at',
          DateTime.utc(2026, 12, 5, 4, 22, 24, 731, 103),
        ),
      );
    },
  );

  test(
    'Given Grok\'s recorded pick, what it runs on told by the server at its rest, '
    'when that line is read, '
    'then it runs on gpt-6-luna at medium from there.',
    () {
      expect(
        adapter.parse(lineOf('pick-2', 'runs_on')),
        isA<RunsOnEntry>().having(
          (entry) => (entry.model, entry.effort),
          'its model and effort',
          ('gpt-6-luna', 'medium'),
        ),
      );
    },
  );

  test(
    'Given Grok\'s recorded `/compact`, its compaction told by the server at its rest, '
    'when that line is read, '
    'then it is a compaction.',
    () {
      final entry = adapter.parse(lineOf('pick-1', 'compaction')) as ItemEntry;

      expect(entry.item.kind, ChatItemKind.compaction);
    },
  );

  test(
    'Given Grok\'s recorded launch logged out, its stop told by the server at its rest on its sign-in, '
    'when that line is read, '
    'then it ends its turn, failed on its login, at that rest.',
    () {
      final entry = adapter.parse(lineOf('login', 'stop')) as TurnFinished;

      expect(
        (entry.at, entry.failure?.cause, entry.failure?.at),
        (
          DateTime.utc(2026, 12, 6, 4, 24, 27, 69, 575),
          InterruptionCause.login,
          DateTime.utc(2026, 12, 6, 4, 24, 27, 69, 575),
        ),
      );
    },
  );
}
