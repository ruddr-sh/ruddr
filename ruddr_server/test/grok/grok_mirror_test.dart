import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirror.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../transcripts/support/mirror_lists.dart';
import 'support/grok_lines.dart';
import 'support/grok_mirrors.dart';

/// Grok's own lines in its transcript, which the server writes from its
/// session's files at each rest hc reports (S317; grok/p2 B), as its kit's
/// live run recorded those rests (`rests.jsonl`): each turn's end once a
/// message went in since the last, at hc's `done` or `idle`, as its
/// `usage.json` ended it, on the model it ran on; its compactions; what it
/// runs on as it changes; each once. Its words and calls come from its
/// store, through the reader (grok_reader_test.dart).
void main() {
  final mirror = programOf(AgentKind.grok)!.mirror!;

  /// Grok's recorded rests, in order: its first session's, launched (0),
  /// at the end of its turn that ran `ls` (1), of its image's (2), after
  /// its `/compact` (3) and after its pick of Grok 4.7 by its 500k, at medium
  /// (4);
  /// then Allow?'s session's, launched (7), blocked on its first ask (8),
  /// done (9), blocked on its second (10), then done (11).
  final rests = [
    for (final line in Kit.named('grok').lines('rests.jsonl'))
      MirrorRest.fromJson(jsonDecode(line))!,
  ];
  final sessions = [
    for (final line in Kit.named('grok').lines('rests.jsonl'))
      (jsonDecode(line) as Map)['session'] as String,
  ];

  /// The rest lines of session [session] once its mirror wrote each of
  /// [read], in order, after [written] (mechanics only).
  List<String> writes(
    String session,
    Iterable<MirrorRest> read, {
    List<String> written = const [],
  }) {
    final lines = [...written];
    for (final rest in read) {
      lines.addAll(mirror.linesFor(session, written: lines, rest: rest));
    }
    return lines;
  }

  /// [lines] as their kind and what each says.
  List<(String?, String)> said(List<String> lines) => [
    for (final line in lines)
      switch (jsonDecode(line) as Map<String, Object?>) {
        {'grok': 'turn', 'turn': final turn, 'at': final at} && final json => (
          'turn',
          '$turn on ${json['model']} at $at',
        ),
        {'grok': 'context', 'tokens': final tokens, 'model': final model} => (
          'context',
          '$tokens on $model',
        ),
        {'grok': 'runs_on', 'model': final model, 'effort': final effort} => (
          'runs_on',
          '$model at $effort',
        ),
        {'grok': final String kind, 'id': final String id} => (kind, id),
        final json => (json['grok'] as String?, ''),
      },
  ];

  group(
    'Given Grok\'s recorded session at the end of its first turn, where you asked it to run `ls`,',
    () {
      test(
        'when its mirror writes that rest\'s lines into none, '
        'then they are its first turn\'s end, on grok-4.7 as its usage.json ended it, and what it runs on, Grok 4.7 by the 256k its turns took, at low.',
        () {
          expect(said(writes(sessions[1], [rests[1]])), [
            ('turn', '1 on grok-4.7 at 2026-12-17T06:06:45.975050Z'),
            ('runs_on', 'grok-4.7[context=256k] at low'),
          ]);
        },
      );

      test(
        'when its mirror reads the same rest again, after the lines it wrote of it, '
        'then it adds none.',
        () {
          final written = writes(sessions[1], [rests[1]]);

          expect(
            mirror.linesFor(sessions[1], written: written, rest: rests[1]),
            isEmpty,
          );
        },
      );
    },
  );

  group(
    'Given Grok\'s recorded session at the end of its first turn, read at a rest where it waits on you, as a turn may go on with a call,',
    () {
      late MirrorRest blocked;

      setUpAll(() {
        blocked = MirrorRest(
          state: 'blocked',
          at: rests[1].at,
          started: rests[1].started,
          sent: rests[1].sent,
          runsOn: rests[1].runsOn,
          files: rests[1].files,
        );
      });

      test(
        'when its mirror writes that rest\'s lines, '
        'then its turn\'s end waits: they are what it runs on alone.',
        () {
          expect(said(writes(sessions[1], [blocked])), [
            ('runs_on', 'grok-4.7[context=256k] at low'),
          ]);
        },
      );

      test(
        'when it rests done after, and its mirror writes that rest\'s lines too, '
        'then its turn\'s end comes then, once.',
        () {
          expect(said(writes(sessions[1], [blocked, rests[1]])), [
            ('runs_on', 'grok-4.7[context=256k] at low'),
            ('turn', '1 on grok-4.7 at 2026-12-17T06:06:45.975050Z'),
          ]);
        },
      );
    },
  );

  test(
    'Given Grok\'s recorded session at the end of its first turn, read once your second message had gone in, after that rest, '
    'when its mirror writes that rest\'s lines, then the rest\'s after its second turn, '
    'then it ends each turn at its own rest, as its usage.json ended them.',
    () {
      final late = MirrorRest(
        state: rests[1].state,
        at: rests[1].at,
        started: rests[1].started,
        sent: rests[2].sent,
        runsOn: rests[1].runsOn,
        files: rests[1].files,
      );

      expect(
        [
          for (final (kind, what) in said(
            writes(sessions[1], [late, rests[2]]),
          ))
            if (kind == 'turn') what,
        ],
        [
          '1 on grok-4.7 at 2026-12-17T06:06:45.975050Z',
          '2 on grok-4.7 at 2026-12-17T06:06:55.788430Z',
        ],
      );
    },
  );

  test(
    'Given Grok\'s recorded session at the end of its first turn, read at a rest that came before the end its usage.json names, a later turn\'s, '
    'when its mirror writes that rest\'s lines, '
    'then its first turn ends at the rest, on no model.',
    () {
      final early = DateTime.utc(2026, 12, 17, 6, 6, 45);
      final rest = MirrorRest(
        state: 'done',
        at: early,
        started: rests[1].started,
        sent: rests[1].sent,
        runsOn: rests[1].runsOn,
        files: rests[1].files,
      );

      expect(
        [
          for (final (kind, what) in said(writes(sessions[1], [rest])))
            if (kind == 'turn') what,
        ],
        ['1 on null at 2026-12-17T06:06:45.000Z'],
      );
    },
  );

  test(
    'Given Grok\'s recorded session at the end of its first turn, its usage.json telling that turn two calls of its model\'s, of 33,807 input tokens in all, '
    'when its mirror writes that rest\'s lines, '
    'then its turn\'s end carries those tokens and its two calls, and no context, which their sum doesn\'t tell.',
    () {
      final lines = [
        for (final line in writes(sessions[1], [rests[1]]))
          jsonDecode(line) as Map<String, Object?>,
      ];

      expect(
        [
          for (final line in lines)
            if (line['grok'] case 'turn' || 'context')
              (line['grok'], line['tokens'], line['calls']),
        ],
        [('turn', 33807, 2)],
      );
    },
  );

  test(
    'Given Grok\'s recorded session at the end of its first turn, its usage.json telling that turn one call of its model\'s, of 33,807 input tokens, '
    'when its mirror writes that rest\'s lines, '
    'then its turn\'s end comes after its context, 33,807 tokens on grok-4.7.',
    () {
      final usage =
          jsonDecode(rests[1].files['usage.json']!) as Map<String, Object?>;
      final rest = MirrorRest(
        state: 'done',
        at: rests[1].at,
        started: rests[1].started,
        sent: rests[1].sent,
        files: {
          ...rests[1].files,
          'usage.json': jsonEncode({
            'turns': [
              for (final turn in usage['turns']! as List)
                {...turn as Map, 'modelCalls': 1},
            ],
          }),
        },
      );

      expect(said(writes(sessions[1], [rest])).take(2), [
        ('context', '33807 on grok-4.7'),
        ('turn', '1 on grok-4.7 at 2026-12-17T06:06:45.975050Z'),
      ]);
    },
  );

  test(
    'Given Grok\'s recorded Allow? session, launched, blocked on its first ask, done, blocked on its second, then done, '
    'when its mirror writes each rest\'s lines after those before, '
    'then it tells what it runs on at its first block, and ends two turns, one at each done, as its usage.json ended them.',
    () {
      expect(said(writes(sessions[11], rests.sublist(7, 12))), [
        ('runs_on', 'grok-4.7[context=256k] at low'),
        ('turn', '1 on grok-4.7 at 2026-12-17T06:08:05.680038Z'),
        ('turn', '2 on grok-4.7 at 2026-12-17T06:08:11.648547Z'),
      ]);
    },
  );

  group(
    'Given Grok\'s recorded session after its first two turns, their lines written,',
    () {
      late List<String> written;

      setUpAll(() {
        written = writes(sessions[2], rests.sublist(1, 3));
      });

      test(
        'when its mirror writes the rest after its `/compact`, '
        'then it gains the compaction its session lists, by its id, and no turn.',
        () {
          expect(
            said(
              mirror.linesFor(sessions[3], written: written, rest: rests[3]),
            ),
            [
              (
                'compaction',
                'grok:${sessions[3]}:compaction:0366d001-210a-4a91-b992-95fa21fb14fe',
              ),
            ],
          );
        },
      );

      test(
        'when its mirror writes the rest after its `/compact`, then the rest after its pick of Grok 4.7 by its 500k, at medium, '
        'then the pick\'s rest gains what it runs on, Grok 4.7 by the 500k its next turn takes, at medium.',
        () {
          final compacted = writes(sessions[3], [rests[3]], written: written);

          expect(
            said(
              mirror.linesFor(sessions[4], written: compacted, rest: rests[4]),
            ),
            [('runs_on', 'grok-4.7[context=500k] at medium')],
          );
        },
      );

      test(
        'when its mirror writes the rest after its `/compact`, then the rest after a pick of Composer 2.5, its session\'s model file naming composer-2.5 and its effort file that model alone, as Grok 2.0.9 keeps a model that takes no effort, '
        'then the pick\'s rest gains what it runs on, composer-2.5 with no effort.',
        () {
          final compacted = writes(sessions[3], [rests[3]], written: written);
          final composer = MirrorRest(
            state: rests[4].state,
            at: rests[4].at,
            started: rests[4].started,
            sent: rests[4].sent,
            runsOn: rests[4].runsOn,
            files: {
              ...rests[4].files,
              'grok-session-model': 'composer-2.5',
              'grok-session-effort': 'composer-2.5\n',
            },
          );

          expect(
            [
              for (final line in mirror.linesFor(
                sessions[4],
                written: compacted,
                rest: composer,
              ))
                if (jsonDecode(line) case {
                  'grok': 'runs_on',
                  'model': final model,
                  'effort': final effort,
                })
                  (model, effort),
            ],
            [('composer-2.5', '')],
          );
        },
      );
    },
  );

  test(
    'Given Grok\'s recorded session after its `/compact`, its lines written, and a third turn after it, which its usage.json numbers 4, past the compaction\'s 3, ended at 06:08:00 on grok-4.7, '
    'when its mirror writes the rest that ended it, '
    'then its third turn ends at 06:08:00 on grok-4.7.',
    () {
      final written = writes(sessions[3], rests.sublist(1, 4));
      final usage =
          jsonDecode(rests[3].files['usage.json']!) as Map<String, Object?>;
      final ended = MirrorRest(
        state: 'done',
        at: DateTime.utc(2026, 12, 17, 6, 8, 5),
        started: DateTime.utc(2026, 12, 17, 6, 7, 58),
        sent: [...rests[3].sent, DateTime.utc(2026, 12, 17, 6, 7, 59)],
        runsOn: rests[3].runsOn,
        files: {
          ...rests[3].files,
          'usage.json': jsonEncode({
            'turns': [
              ...usage['turns']! as List,
              {
                'turnNumber': 4,
                'endedAt': '2026-12-17T06:08:00Z',
                'modelCalls': 2,
                'inputTokens': 43000,
                'primaryModelId': 'grok-4.7',
              },
            ],
          }),
        },
      );

      expect(
        said(mirror.linesFor(sessions[3], written: written, rest: ended)),
        [('turn', '3 on grok-4.7 at 2026-12-17T06:08:00.000Z')],
      );
    },
  );

  group(
    'Given a Grok transcript that holds your messages of 13:00:00 and 13:00:06,',
    () {
      const session = 'c0ffee00-0000-4000-8000-000000000674';
      final written = [
        grokUser(session, 0, 'Count them.', DateTime.utc(2026, 12, 11, 13)),
        grokUser(
          session,
          2,
          'And the folders.',
          DateTime.utc(2026, 12, 11, 13, 0, 6),
        ),
      ];
      final end =
          jsonDecode(
                grokTurn(
                  session,
                  1,
                  DateTime.utc(2026, 12, 11, 13, 0, 5),
                  sent: 1,
                ),
              )
              as Map<String, Object?>;

      test(
        'when the end of the first one\'s turn is written after both, '
        'then it says it comes before one message (S674).',
        () {
          final placed = mirror.placed(
            end,
            held: null,
            sent: mirror.sentIn(written).length,
          );

          expect(placed, {...end, 'before': 1});
        },
      );

      test(
        'when that end is given again, a third message written since, '
        'then it stands as it was first written (S674).',
        () {
          final held = jsonEncode({...end, 'before': 1});

          final again = mirror.placed(
            end,
            held: held,
            sent: mirror.sentIn([
              ...written,
              held,
              grokUser(
                session,
                4,
                'Thanks.',
                DateTime.utc(2026, 12, 11, 13, 0, 9),
              ),
            ]).length,
          );

          expect(jsonEncode(again), held);
        },
      );
    },
  );

  test(
    'Given a Grok session whose mirror wrote its first turn\'s end at 13:00:05, then Grok\'s own message at 13:01:00, whose turn its usage.json ended at 13:01:03 on gpt-6-luna, then your message at 13:05:00, its usage.json not yet holding the turn that answered it, '
    'when its mirror writes the rest at 13:05:10, '
    'then its turn\'s end is the rest\'s, 13:05:10, after your message, on gpt-6-luna as the turn since its first line ran, with no context.',
    () {
      const session = 'c0ffee00-0000-4000-8000-000000000435';
      final rest = MirrorRest(
        state: 'done',
        at: DateTime.utc(2026, 12, 11, 13, 5, 10),
        sent: [
          DateTime.utc(2026, 12, 11, 13),
          DateTime.utc(2026, 12, 11, 13, 1),
          DateTime.utc(2026, 12, 11, 13, 5),
        ],
        files: {
          'usage.json': grokUsage([
            (
              number: 1,
              ended: DateTime.utc(2026, 12, 11, 13, 0, 5),
              model: 'gpt-6-luna',
              calls: 2,
              tokens: 20000,
            ),
            (
              number: 2,
              ended: DateTime.utc(2026, 12, 11, 13, 1, 3),
              model: 'gpt-6-luna',
              calls: 1,
              tokens: 21000,
            ),
          ]),
        },
      );

      expect(
        said(
          mirror.linesFor(
            session,
            written: [
              grokTurn(session, 1, DateTime.utc(2026, 12, 11, 13, 0, 5)),
            ],
            rest: rest,
          ),
        ),
        [('turn', '2 on gpt-6-luna at 2026-12-11T13:05:10.000Z')],
      );
    },
  );

  group(
    'Given a Grok session whose mirror wrote its first turn\'s end at 13:00:05, then the line of its rest at 13:01:26, after Grok\'s own messages at 13:01:00, 13:01:10 and 13:01:20, its usage.json ending three turns more by then, the newest at 13:01:25,',
    () {
      const session = 'c0ffee00-0000-4000-8000-000000000435';
      final sent = [
        DateTime.utc(2026, 12, 11, 13),
        DateTime.utc(2026, 12, 11, 13, 1),
        DateTime.utc(2026, 12, 11, 13, 1, 10),
        DateTime.utc(2026, 12, 11, 13, 1, 20),
      ];
      final turns = <GrokUsageTurn>[
        (
          number: 1,
          ended: DateTime.utc(2026, 12, 11, 13, 0, 5),
          model: 'grok-4.7',
          calls: 2,
          tokens: 20000,
        ),
        (
          number: 2,
          ended: DateTime.utc(2026, 12, 11, 13, 1, 3),
          model: 'grok-4.7',
          calls: 1,
          tokens: 21000,
        ),
        (
          number: 3,
          ended: DateTime.utc(2026, 12, 11, 13, 1, 14),
          model: 'grok-4.7',
          calls: 1,
          tokens: 22000,
        ),
        (
          number: 4,
          ended: DateTime.utc(2026, 12, 11, 13, 1, 25),
          model: 'grok-4.7',
          calls: 1,
          tokens: 23000,
        ),
      ];
      late MirrorRest rest;
      late List<String> written;

      setUpAll(() {
        rest = MirrorRest(
          state: 'done',
          at: DateTime.utc(2026, 12, 11, 13, 1, 26),
          sent: sent,
          files: {'usage.json': grokUsage(turns)},
        );
        written = writes(
          session,
          [rest],
          written: [grokTurn(session, 1, DateTime.utc(2026, 12, 11, 13, 0, 5))],
        );
      });

      test(
        'when its mirror reads the same rest again, '
        'then it adds none.',
        () {
          expect(
            mirror.linesFor(session, written: written, rest: rest),
            isEmpty,
          );
        },
      );
    },
  );

  test(
    'Given a Grok session whose transcript holds your message at 15:00:20, then Grok\'s own notice at 15:00:10, appended after it as the follow appends a line it reads late, and a usage.json ending one turn, at 15:00:15, '
    'when its mirror writes the rest at 15:00:30, '
    'then its turn\'s end is the rest\'s, 15:00:30, after your message, the newest by its time, which that turn ended before.',
    () {
      const session = 'c0ffee00-0000-4000-8000-000000000435';
      final rest = MirrorRest(
        state: 'done',
        at: DateTime.utc(2026, 12, 11, 15, 0, 30),
        sent: mirror.sentIn([
          grokUser(
            session,
            0,
            'Summarize the output.',
            DateTime.utc(2026, 12, 11, 15, 0, 20),
          ),
          grokNotice(
            session,
            1,
            'Build',
            DateTime.utc(2026, 12, 11, 15, 0, 10),
          ),
        ]),
        files: {
          'usage.json': grokUsage([
            (
              number: 1,
              ended: DateTime.utc(2026, 12, 11, 15, 0, 15),
              model: 'grok-4.7',
              calls: 2,
              tokens: 9000,
            ),
          ]),
        },
      );

      expect(
        [
          for (final line in mirror.linesFor(
            session,
            written: const [],
            rest: rest,
          ))
            if (jsonDecode(line) case {
              'grok': 'turn',
              'sent': final sent,
              'at': final at,
            })
              (sent, at),
        ],
        [(2, '2026-12-11T15:00:30.000Z')],
      );
    },
  );

  test(
    'Given Grok\'s recorded transcript of its first session\'s two turns, '
    'when its mirror reads when its messages went in, '
    'then they are its two messages\' times, in order.',
    () {
      final kit = Kit.named('grok');

      expect(
        mirror.sentIn([
          ...kit.lines('transcripts/turn.jsonl'),
          ...kit.lines('transcripts/image.jsonl'),
        ]),
        [
          DateTime.utc(2026, 12, 17, 6, 6, 38, 885),
          DateTime.utc(2026, 12, 17, 6, 6, 53, 323),
        ],
      );
    },
  );

  test(
    'Given Grok\'s recorded notices session as its reader wrote it (notices.jsonl), your six messages and Grok\'s seven of its own, '
    'when its mirror reads when its messages went in, '
    'then they are all thirteen\'s times, in order, as each of Grok\'s begins a turn of its own (S429).',
    () {
      expect(
        mirror.sentIn(Kit.named('grok').lines('transcripts/notices.jsonl')),
        [
          DateTime.utc(2026, 12, 11, 13, 27, 23, 765),
          DateTime.utc(2026, 12, 11, 13, 27, 50, 664),
          DateTime.utc(2026, 12, 11, 13, 28, 24, 119),
          DateTime.utc(2026, 12, 11, 13, 28, 47, 32),
          DateTime.utc(2026, 12, 11, 13, 29, 0, 302),
          DateTime.utc(2026, 12, 11, 13, 29, 31, 944),
          DateTime.utc(2026, 12, 11, 13, 29, 35, 92),
          DateTime.utc(2026, 12, 11, 13, 34, 6, 252),
          DateTime.utc(2026, 12, 11, 13, 34, 16, 922),
          DateTime.utc(2026, 12, 11, 13, 36, 37, 947),
          DateTime.utc(2026, 12, 11, 13, 36, 49, 972),
          DateTime.utc(2026, 12, 11, 13, 36, 56, 184),
          DateTime.utc(2026, 12, 11, 13, 37, 0, 636),
        ],
      );
    },
  );

  test(
    'Given a Grok home that keeps no folder of session c0ffee00-0000-4000-8000-000000000317, as before its first turn, '
    'when its mirror reads it, '
    'then it reads nothing.',
    () async {
      final home = await Directory.systemTemp.createTemp('grok-home.');
      addTearDown(() => home.delete(recursive: true));

      expect(
        await mirror.read(home.path, 'c0ffee00-0000-4000-8000-000000000317'),
        isEmpty,
      );
    },
  );

  group(
    'Given a Grok session at rest, its model file naming grok-4.7 and its effort file high, whose turns took Grok 4.7 at 500k as its transcript\'s reader names them from its store (S499\'s probe of 2.0.21),',
    () {
      const session = 'c0ffee00-0000-4000-8000-000000000499';
      const files = {
        'grok-session-model': 'grok-4.7\n',
        'grok-session-effort': 'grok-4.7\nhigh\n',
      };

      /// The rest of [session] at 12:00 on 16 December 2026 with [files],
      /// its turns having run on [runsOn].
      MirrorRest restWith(Map<String, String> files, {MirrorRunsOn? runsOn}) =>
          MirrorRest(
            state: 'idle',
            at: DateTime.utc(2026, 12, 16, 12),
            files: files,
            runsOn: runsOn,
          );

      test(
        'when its mirror writes that rest, '
        'then what it runs on is Grok 4.7 by its 500k, at high.',
        () {
          expect(
            said(
              writes(session, [
                restWith(files, runsOn: (model: 'grok-4.7', context: '500k')),
              ]),
            ),
            [('runs_on', 'grok-4.7[context=500k] at high')],
          );
        },
      );

      test(
        'when its mirror writes that rest, Grok having asked its 256k for its next turn, as a pick back to it writes, '
        'then what it runs on is Grok 4.7 by its 256k, at high.',
        () {
          expect(
            said(
              writes(session, [
                restWith(
                  {
                    ...files,
                    'grok-asked-model':
                        'grok-4.7[context=256k,reasoning_effort=high,fast=false]\n',
                  },
                  runsOn: (model: 'grok-4.7', context: '500k'),
                ),
              ]),
            ),
            [('runs_on', 'grok-4.7[context=256k] at high')],
          );
        },
      );

      test(
        'when its mirror writes that rest, the model Grok asked for its next turn cut short at its bracket, as a file read while Grok writes it, '
        'then what it runs on is Grok 4.7 by the 500k its turns took, at high.',
        () {
          expect(
            said(
              writes(session, [
                restWith(
                  {
                    ...files,
                    'grok-asked-model': 'grok-4.7[',
                  },
                  runsOn: (model: 'grok-4.7', context: '500k'),
                ),
              ]),
            ),
            [('runs_on', 'grok-4.7[context=500k] at high')],
          );
        },
      );

      test(
        'when its mirror writes that rest, its transcript naming no turn of grok-4.7 yet, '
        'then what it runs on is grok-4.7 alone, at high.',
        () {
          expect(
            said(
              writes(session, [
                restWith(files, runsOn: (model: 'gpt-6-luna', context: '272k')),
              ]),
            ),
            [('runs_on', 'grok-4.7 at high')],
          );
        },
      );
    },
  );

  test(
    'Given a Grok transcript whose reader named its turns\' model gpt-6-luna at 272k, then grok-4.7 at 500k, as a pick and a turn after it change its store, '
    'when its mirror reads what its turns ran on, '
    'then it is grok-4.7 at 500k (S499).',
    () {
      expect(
        mirror.runsOnIn([
          '{"type":"title","id":"title","title":"Count the files"}',
          '{"type":"runsOn","id":"runsOn","model":"gpt-6-luna","context":"272k"}',
          '{"type":"userText","id":"m1","at":"2026-12-16T12:00:00Z","text":"Count the files."}',
          '{"type":"runsOn","id":"runsOn","model":"grok-4.7","context":"500k"}',
        ]),
        (model: 'grok-4.7', context: '500k'),
      );
    },
  );

  group(
    'Given a Grok session launched logged out, at a rest where hc reports it blocked on its sign-in, `auth`, as Grok keeps nothing of it then (S318\'s probe),',
    () {
      final signIn = MirrorRest(
        state: 'blocked',
        kind: 'auth',
        at: DateTime.utc(2026, 12, 6, 4, 2, 22),
        files: const {},
      );

      test(
        'when its mirror writes that rest\'s lines into none, '
        'then they are its stop on its login, at that rest.',
        () {
          expect(writes('c0ffee00-0000-4000-8000-000000000318', [signIn]), [
            jsonEncode({
              'grok': 'stop',
              'id': 'grok:c0ffee00-0000-4000-8000-000000000318:stop:1',
              'cause': 'login',
              'at': '2026-12-06T04:02:22.000Z',
            }),
          ]);
        },
      );

      test(
        'when its mirror reads the same rest again, after the lines it wrote of it, '
        'then it adds none.',
        () {
          final written = writes('c0ffee00-0000-4000-8000-000000000318', [
            signIn,
          ]);

          expect(
            mirror.linesFor(
              'c0ffee00-0000-4000-8000-000000000318',
              written: written,
              rest: signIn,
            ),
            isEmpty,
          );
        },
      );

      test(
        'when its relaunch rests on its sign-in again a minute later, and its mirror writes that rest\'s lines too, '
        'then it stops again, its second stop.',
        () {
          final again = MirrorRest(
            state: 'blocked',
            kind: 'auth',
            at: DateTime.utc(2026, 12, 6, 4, 3, 22),
            files: const {},
          );

          expect(
            said(
              writes('c0ffee00-0000-4000-8000-000000000318', [signIn, again]),
            ),
            [
              ('stop', 'grok:c0ffee00-0000-4000-8000-000000000318:stop:1'),
              ('stop', 'grok:c0ffee00-0000-4000-8000-000000000318:stop:2'),
            ],
          );
        },
      );
    },
  );

  test(
    'Given Grok\'s recorded Allow? session, blocked on its first ask, as hc says it\'s blocked on a permission, '
    'when its mirror writes that rest\'s lines, '
    'then they hold no stop.',
    () {
      final asking = MirrorRest(
        state: 'blocked',
        kind: 'permission',
        at: rests[8].at,
        started: rests[8].started,
        sent: rests[8].sent,
        files: rests[8].files,
      );

      expect([
        for (final (kind, _) in said(writes(sessions[8], [asking])))
          if (kind == 'stop') kind,
      ], isEmpty);
    },
  );

  test(
    'Given a Grok home whose session c0ffee00-0000-4000-8000-000000000317 keeps its usage.json, its meta.json and its store, '
    'when its mirror reads it, '
    'then it reads its usage.json alone.',
    () async {
      final home = await Directory.systemTemp.createTemp('grok-home.');
      addTearDown(() => home.delete(recursive: true));
      final session =
          '${home.path}/agent-host/sessions/c0ffee00-0000-4000-8000-000000000317';
      for (final (name, text) in const [
        ('usage.json', '{"turns":[]}'),
        ('meta.json', '{"title":"Probe"}'),
        ('session.sqlite', 'a store'),
      ]) {
        final file = File('$session/$name');
        await file.create(recursive: true);
        await file.writeAsString(text);
      }

      expect(
        await mirror.read(home.path, 'c0ffee00-0000-4000-8000-000000000317'),
        {'usage.json': '{"turns":[]}'},
      );
    },
  );

  test(
    'Given a Grok home with no runtime of its own, '
    'when its mirror follows session c0ffee00-0000-4000-8000-000000000317, '
    'then the follow fails, saying Grok\'s own Node isn\'t in its runtime.',
    () async {
      final home = await Directory.systemTemp.createTemp('grok-home.');
      addTearDown(() => home.delete(recursive: true));

      final following = mirror
          .follow(
            home.path,
            'c0ffee00-0000-4000-8000-000000000317',
            restLines: '${home.path}/rests.jsonl',
          )
          .lines
          .toList();

      await expectLater(
        following,
        throwsA(
          isA<MirrorException>().having(
            (error) => error.message,
            'message',
            'Grok\'s own Node isn\'t in ${home.path}/runtime',
          ),
        ),
      );
    },
  );
}
