import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_mirror.dart';
import 'package:ruddr_server/src/transcripts/chat_tokens.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirror.dart';
import 'package:ruddr_server/src/units/unit_report.dart';
import 'package:test/test.dart';

import '../grok/support/grok_lines.dart' show grokUser;
import '../transcripts/support/fixtures.dart' show scratchFolder, writeLines;
import '../transcripts/support/mirror_lists.dart';

/// Which round of which unit a member's request goes to in `ruddr team
/// report` (S357), from a unit's steps as the server keeps them: a hold
/// takes the unit from its builder until its release, a drop ends the
/// build it ends, and a Grok turn that hands its unit in counts for it,
/// dated by when it began, as the server mirrors it.
void main() {
  DateTime at(int hour, int minute) => DateTime.utc(2026, 12, 6, hour, minute);

  /// S79, [status] at [round], built by server-implementer and reviewed by
  /// server-reviewer, added at 09:00 (mechanics only).
  TeamUnit s79(UnitStatus status, {required int round}) => TeamUnit(
    id: 1,
    coordinatorChatId: 10,
    name: 'S79',
    title: 'Reported',
    member: 'server-implementer',
    reviewer: 'server-reviewer',
    lane: 'standard',
    status: status,
    place: 0,
    round: round,
    addedAt: at(9, 0),
    steppedAt: at(9, 0),
  );

  /// S79's step [kind] by [by] at [time], in [round] (mechanics only).
  UnitStep step(UnitStepKind kind, String by, DateTime time, {int round = 0}) =>
      UnitStep(unitId: 1, at: time, kind: kind, by: by, round: round);

  /// The report's lines of [unit], whose steps are [steps], its builder's
  /// requests [requests], read at 10:00 (mechanics only).
  List<String> reported(
    TeamUnit unit,
    List<UnitStep> steps,
    List<RequestTokens> requests,
  ) => reportLines(
    shown: [unit],
    held: [unit],
    steps: {1: steps},
    requests: {'server-implementer': requests},
    now: at(10, 0),
    statusOf: (unit) => unit.status.name,
  );

  test(
    'Given S79 started by its server-implementer at 09:00, held by its coordinator at 09:05 and released at 09:15, handed in at 09:30 and passed at 09:45, '
    'and its builder\'s requests of 100 tokens at 09:01, 5,000 at 09:06 on other work, and 200 at 09:16, '
    'when its rounds are reported, '
    'then r1 counts 300 for its builder: the hold took S79 from it until its release.',
    () {
      final lines = reported(
        s79(UnitStatus.passed, round: 1),
        [
          step(UnitStepKind.started, 'server-implementer', at(9, 0)),
          step(UnitStepKind.held, 'coordinator', at(9, 5)),
          step(UnitStepKind.released, 'coordinator', at(9, 15)),
          step(UnitStepKind.done, 'server-implementer', at(9, 30), round: 1),
          step(UnitStepKind.passed, 'server-reviewer', at(9, 45), round: 1),
        ],
        [
          (at: at(9, 1), tokens: 100),
          (at: at(9, 6), tokens: 5000),
          (at: at(9, 16), tokens: 200),
        ],
      );

      expect(lines, [
        'S79 · passed · 1 round · blocker 0 · fix 0 · nit 0 · flag 0',
        '  r1 · server-implementer 300',
      ]);
    },
  );

  test(
    'Given S79 started by its server-implementer at 09:00 and passed at 09:10 as it worked on it, read by mail to go in with others, '
    'and its builder\'s requests of 100 tokens at 09:05 and 5,000 at 09:15 on other work, '
    'when its rounds are reported, '
    'then r1 counts 100 for its builder: its pass ended its work (S1031).',
    () {
      final lines = reported(
        s79(UnitStatus.passed, round: 0),
        [
          step(UnitStepKind.started, 'server-implementer', at(9, 0)),
          step(UnitStepKind.passed, 'server-reviewer', at(9, 10)),
        ],
        [
          (at: at(9, 5), tokens: 100),
          (at: at(9, 15), tokens: 5000),
        ],
      );

      expect(lines, [
        'S79 · passed · 0 rounds · blocker 0 · fix 0 · nit 0 · flag 0',
        '  r1 · server-implementer 100',
      ]);
    },
  );

  test(
    'Given S79 built by its server-implementer from 09:00 to its done at 09:10, given findings at 09:20 that its coordinator parked at 09:21, held at 09:25 and its hold released at 09:30, still parked, then released from its park at 09:40, handed in again at 09:50 and passed at 10:00, '
    'and its builder\'s requests of 100 tokens at 09:05, 5,000 at 09:35 on other work, and 200 at 09:45, '
    'when its rounds are reported, '
    'then r1 counts 100 and r2 200 for its builder: the hold\'s release leaves it parked.',
    () {
      final lines = reported(
        s79(UnitStatus.passed, round: 2),
        [
          step(UnitStepKind.started, 'server-implementer', at(9, 0)),
          step(UnitStepKind.done, 'server-implementer', at(9, 10), round: 1),
          step(UnitStepKind.findings, 'server-reviewer', at(9, 20), round: 1),
          step(UnitStepKind.parked, 'ruddr', at(9, 21), round: 1),
          step(UnitStepKind.held, 'coordinator', at(9, 25), round: 1),
          step(UnitStepKind.released, 'coordinator', at(9, 30), round: 1),
          step(UnitStepKind.released, 'coordinator', at(9, 40), round: 1),
          step(UnitStepKind.done, 'server-implementer', at(9, 50), round: 2),
          step(UnitStepKind.passed, 'server-reviewer', at(10, 0), round: 2),
        ],
        [
          (at: at(9, 5), tokens: 100),
          (at: at(9, 35), tokens: 5000),
          (at: at(9, 45), tokens: 200),
        ],
      );

      expect(lines, [
        'S79 · passed · 2 rounds · blocker 0 · fix 0 · nit 0 · flag 0',
        '  r1 · server-implementer 100',
        '  r2 · server-implementer 200',
      ]);
    },
  );

  test(
    'Given S79 started by its server-implementer at 09:00 and dropped by its coordinator at 09:05, '
    'and its builder\'s request of 100 tokens at 09:01, '
    'when its rounds are reported, '
    'then r1 counts those 100 for its builder.',
    () {
      final lines = reported(
        s79(UnitStatus.dropped, round: 0),
        [
          step(UnitStepKind.started, 'server-implementer', at(9, 0)),
          step(UnitStepKind.dropped, 'coordinator', at(9, 5)),
        ],
        [(at: at(9, 1), tokens: 100)],
      );

      expect(lines, [
        'S79 · dropped · 0 rounds · blocker 0 · fix 0 · nit 0 · flag 0',
        '  r1 · server-implementer 100',
      ]);
    },
  );

  test(
    'Given S79 started by its server-implementer, on Grok, at 09:00, its one turn beginning with S79\'s line at 09:01, handing S79 in at 09:30 and ending at 09:31 having read 3,000 tokens, as the server mirrors it at its rest, and S79 passed at 09:45, '
    'when its rounds are reported, '
    'then r1 counts those 3,000 for its builder.',
    () async {
      final path = '${(await scratchFolder()).path}/grok.jsonl';
      await writeLines(path, [
        grokUser('session-1', 1, 'unit S79 is yours', at(9, 1)),
        ...const GrokMirror().linesFor(
          'session-1',
          written: const [],
          rest: MirrorRest(
            state: 'done',
            at: at(9, 31),
            sent: [at(9, 1)],
            files: {
              'usage.json': jsonEncode({
                'turns': [
                  {
                    'turnNumber': 1,
                    'endedAt': at(9, 31).toIso8601String(),
                    'modelCalls': 2,
                    'inputTokens': 3000,
                  },
                ],
              }),
            },
          ),
        ),
      ]);
      final requests = await ChatTokensReader().read(1, AgentKind.grok, [
        path,
      ]);

      final lines = reported(
        s79(UnitStatus.passed, round: 1),
        [
          step(UnitStepKind.started, 'server-implementer', at(9, 0)),
          step(UnitStepKind.done, 'server-implementer', at(9, 30), round: 1),
          step(UnitStepKind.passed, 'server-reviewer', at(9, 45), round: 1),
        ],
        requests,
      );

      expect(lines, [
        'S79 · passed · 1 round · blocker 0 · fix 0 · nit 0 · flag 0',
        '  r1 · server-implementer 3,000',
      ]);
    },
  );
}
