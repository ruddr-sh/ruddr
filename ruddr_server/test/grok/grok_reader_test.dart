import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/grok/grok_reader.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'support/grok_kit.dart';

/// Grok's conversation, read through Cursor's own SDK by the reader beside
/// the server (S317, S186's Cursor reader made Grok's; grok/p2 B), on
/// Grok's own Node, from what its kit recorded of its live run's session
/// store: a first turn that ran `ls`, then a second that read an
/// image; and its Allow? session, whose first call you allowed, its second
/// denied.
void main() {
  const id = '8cd064c0-d6b0-4345-8351-548bfd753347';
  const allowId = 'fdb6f2b8-829e-4e79-9d2d-071100b11cbe';
  const first =
      'Run `ls` with your shell tool, then reply with how many entries it '
      'lists.';
  const image =
      '/tmp/ruddr-guard/tmp-run.9GpTmK/hc.EJKEIS/images/1/'
      '20261217T060652.510Z-square.png';
  const second = 'Reply with one word: the main color of this image.\n$image';
  const title = 'Count ls directory listing entries';
  const newTitle = 'List workspace files and name image color';

  /// Its first turn's lines after your words, as Grok 4.7 wrote them on
  /// 2.0.21 (S505): its thought, its words before its call, a note once
  /// the call followed them, the call, its thought on the call, its reply.
  const firstTurn = [
    'thinking: The user wants me to run `ls` with the shell tool and then '
        'reply with how many entries it lists.\n\nI will keep the reply brief '
        'while still completing the task.',
    'assistantText (note): I\'ll list the workspace and count the entries.',
    'toolCall: ls',
    'thinking: The ls output appears empty. Let me check - maybe the '
        'directory is empty or ls produced no output.\n\nThe directory '
        'contains 0 entries.',
    'assistantText: 0',
  ];

  /// Its second turn's lines after your words: its thought, the call that
  /// read the image, its thought on it, its reply.
  const secondTurn = [
    'thinking: The user wants me to look at an image and reply with one '
        'word: the main color.\n\nI\'ll use the Read tool to view the image.',
    'toolCall: $image',
    'thinking: The image is a solid blue square.',
    'assistantText: blue',
  ];

  test(
    'Given the session as its first turn left it, '
    'when the reader reads it, '
    'then it reads as that turn, on the model its turns take: your words, the agent\'s call of ls, its result and the agent\'s words.',
    () async {
      final reader = GrokReader(
        node: grokNode(),
        sessions: await sessionsAt('turn', id),
      );

      final lines = await reader.read(id);

      expect(said(lines), [
        'title: $title',
        'runsOn: grok-4.7',
        'userText: $first',
        ...firstTurn,
      ]);
    },
  );

  test(
    'Given the session as its first turn left it, its store\'s model taking grok-4.7 with a 256k context, '
    'when the reader reads it, '
    'then what it runs on names that context, as its store names it.',
    () async {
      final reader = GrokReader(
        node: grokNode(),
        sessions: await sessionsAt('turn', id),
      );

      final lines = await reader.read(id);

      expect(
        [
          for (final line in lines)
            if (line case {
              'type': 'runsOn',
              'model': final model,
              'context': final context,
            })
              (model, context),
        ],
        [('grok-4.7', '256k')],
      );
    },
  );

  test(
    'Given the session as its second turn left it, '
    'when the reader reads it, '
    'then it reads whole: its two turns, in order, the first ended, the second\'s call naming the image it read.',
    () async {
      final reader = GrokReader(
        node: grokNode(),
        sessions: await sessionsAt('image', id),
      );

      final lines = await reader.read(id);

      expect(said(lines), [
        'title: $newTitle',
        'runsOn: grok-4.7',
        'userText: $first',
        ...firstTurn,
        'turnEnded',
        'userText: $second',
        ...secondTurn,
      ]);
    },
  );

  test(
    'Given the Allow? session, whose second call you denied, '
    'when the reader reads it, '
    'then it gives both its calls, and neither call\'s result.',
    () async {
      final reader = GrokReader(
        node: grokNode(),
        sessions: await sessionsAt('permission', allowId),
      );

      final lines = await reader.read(allowId);

      expect(
        [
          for (final line in said(lines))
            if (line.startsWith('toolCall') || line.startsWith('toolResult'))
              line,
        ],
        [
          'toolCall: printf probe > notes.txt',
          'toolCall: printf probe > denied.txt',
        ],
      );
    },
  );

  test(
    'Given sessions holding none of session c0ffee00-0000-4000-8000-000000000317, '
    'when the reader reads it, '
    'then it fails, saying there\'s no such session.',
    () async {
      final sessions = await sessionsAt('turn', id);
      final reader = GrokReader(node: grokNode(), sessions: sessions);

      final reading = reader.read('c0ffee00-0000-4000-8000-000000000317');

      await expectLater(
        reading,
        throwsA(
          isA<GrokReaderException>().having(
            (error) => error.message,
            'message',
            'no session c0ffee00-0000-4000-8000-000000000317 in $sessions '
                '(exit 2)',
          ),
        ),
      );
    },
  );

  test(
    'Given the session\'s store holding no manifest yet, as a new session\'s store before its first message, '
    'when the reader reads it, '
    'then it fails, saying the session holds no conversation yet.',
    () async {
      final sessions = await sessionsAt('turn', id);
      final store = sqlite3.open('$sessions/$id/session.sqlite');
      store.execute('DELETE FROM ItemTable WHERE key = ?', [
        'agentHost:sessionManifest',
      ]);
      store.close();
      final reader = GrokReader(node: grokNode(), sessions: sessions);

      final reading = reader.read(id);

      await expectLater(
        reading,
        throwsA(
          isA<GrokReaderException>().having(
            (error) => error.message,
            'message',
            'no conversation in session $id yet (exit 2)',
          ),
        ),
      );
    },
  );

  test(
    'Given a turn, as the SDK reads it, whose words a call follows, then the call, then its last words, '
    'when the reader makes its lines, '
    'then the first words are marked a progress note, and the last are not.',
    () async {
      final turn = {
        'agentConversationTurn': {
          'userMessage': {
            'text': 'Run ls.',
            'messageId': 'm1',
            'startedAtMs': '1796432836000',
          },
          'steps': [
            {
              'assistantMessage': {
                'text': 'Listing.',
                'startedAtMs': '1796432837000',
              },
            },
            {
              'toolCall': {
                'shellToolCall': {
                  'args': {'command': 'ls'},
                },
                'toolCallId': 'c1',
                'startedAtMs': '1796432838000',
              },
            },
            {
              'assistantMessage': {
                'text': 'Two files.',
                'startedAtMs': '1796432839000',
              },
            },
          ],
        },
      };
      final lines = File(
        '${File(GrokReader.scriptHere()).parent.path}/transcript_lines.mjs',
      ).uri;

      final ran = await Process.run(grokNode(), [
        '--no-warnings',
        '--input-type=module',
        '-e',
        'import { linesOf } from "$lines";'
            'for (const line of linesOf({}, [JSON.parse(process.argv[1])])) '
            'console.log(JSON.stringify(line));',
        jsonEncode(turn),
      ]);

      expect(ran.exitCode, 0, reason: '${ran.stderr}');
      expect(
        said([
          for (final line in const LineSplitter().convert(
            ran.stdout as String,
          ))
            jsonDecode(line) as Map<String, Object?>,
        ]),
        [
          'userText: Run ls.',
          'assistantText (note): Listing.',
          'toolCall: ls',
          'assistantText: Two files.',
        ],
      );
    },
  );

  group(
    'Given a reader following the session as its first turn left it, while Grok runs, its eight lines given,',
    () {
      late RunningGrok grok;
      late Following following;

      setUp(() async {
        final sessions = await sessionsAt('turn', id);
        grok = RunningGrok(sessions, id);
        addTearDown(grok.end);
        following = Following(
          GrokReader(node: grokNode(), sessions: sessions),
          id,
        );
        await following.until(
          () => following.lines.length == 8,
          what: 'its eight lines',
        );
      });

      group('when Grok writes its second turn,', () {
        late List<Map<String, Object?>> given;

        setUp(() async {
          await grok.writes('image');
          await following.until(
            () =>
                following.lines.any((line) => line['text'] == 'blue') &&
                following.lines.any((line) => line['title'] == newTitle),
            what: 'the second turn\'s words and the session\'s new title',
          );
          given = following.lines.sublist(8);
        });

        test(
          'then the reader gives that turn\'s lines alone, as they come: the first turn\'s end, your words, the call that read the image, its result and the agent\'s words.',
          () {
            expect(said(given.where((line) => line['type'] != 'title')), [
              'turnEnded',
              'userText: $second',
              ...secondTurn,
            ]);
          },
        );

        test('then it gives the session\'s new title, once.', () {
          expect(
            said(given.where((line) => line['type'] == 'title')),
            ['title: $newTitle'],
          );
        });
      });
    },
  );

  group(
    'Given a reader following the session as its first turn left it, while Grok runs, its eight lines given, its Node paused,',
    () {
      late RunningGrok grok;
      late PausableNode node;
      late Following following;

      setUp(() async {
        final sessions = await sessionsAt('turn', id);
        grok = RunningGrok(sessions, id);
        addTearDown(grok.end);
        node = PausableNode();
        following = Following(
          GrokReader(node: grokNode(), sessions: sessions, start: node.start),
          id,
        );
        await following.until(
          () => following.lines.length == 8,
          what: 'its eight lines',
        );
        await node.pause();
      });

      group(
        'when it is asked to catch up, then Grok writes its second turn, and its Node goes on,',
        () {
          late List<Map<String, Object?>> given;

          setUp(() async {
            final asked = node.nextAsk;
            final answered = following.caughtUp();
            await asked;
            await grok.writes('image');
            await node.resume();
            given = await answered;
          });

          test(
            'then what it gave by its answer holds that turn, to the agent\'s words.',
            () {
              expect(
                said(given.skip(8).where((line) => line['type'] != 'title')),
                [
                  'turnEnded',
                  'userText: $second',
                  ...secondTurn,
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a reader following the session as its first turn left it, while Grok runs, its eight lines given, its Node watched,',
    () {
      late RunningGrok grok;
      late PausableNode node;
      late Following following;

      setUp(() async {
        final sessions = await sessionsAt('turn', id);
        grok = RunningGrok(sessions, id);
        addTearDown(grok.end);
        node = PausableNode();
        following = Following(
          GrokReader(node: grokNode(), sessions: sessions, start: node.start),
          id,
        );
        await following.until(
          () => following.lines.length == 8,
          what: 'its eight lines',
        );
      });

      group(
        'when Grok, holding its store for itself, writes its second turn, the reader is asked to catch up, and Grok lets go of its store once the reader waits on it,',
        () {
          late List<Map<String, Object?>> given;

          setUp(() async {
            grok.holds();
            await grok.writes('image');
            final answered = following.caughtUp();
            await node.waitsOnStore(unless: answered);
            grok.letsGo();
            given = await answered;
          });

          test(
            'then what it gave by its answer holds that turn, to the agent\'s words, the store read after Grok let go of it, never "database is locked" (L430).',
            () {
              expect(
                said(given.skip(8).where((line) => line['type'] != 'title')),
                [
                  'turnEnded',
                  'userText: $second',
                  ...secondTurn,
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a reader starting to follow the session as its first turn left it, while Grok runs, held in its first read once it has read the store\'s manifest,',
    () {
      late RunningGrok grok;
      late HeldMeta held;
      late Following following;

      setUp(() async {
        final sessions = await sessionsAt('turn', id);
        grok = RunningGrok(sessions, id);
        addTearDown(grok.end);
        held = await HeldMeta.hold(sessions, id);
        following = Following(
          GrokReader(node: grokNode(), sessions: sessions),
          id,
        );
        await following.untilDone(
          held.waited,
          what: 'the reader waiting on meta.json',
        );
      });

      group('when Grok writes its second turn before that read ends,', () {
        late List<Map<String, Object?>> given;

        setUp(() async {
          await grok.writes('image');
          await held.release('turn', id);
          await following.until(
            () =>
                following.lines.any((line) => line['text'] == 'blue') &&
                following.lines.any((line) => line['title'] == newTitle),
            what: 'the second turn\'s words and the session\'s new title',
          );
          given = following.lines.sublist(8);
        });

        test(
          'then the reader gives that turn\'s lines as they come, after the first\'s eight: the first\'s end, your words, the agent\'s thoughts, the call that read the image and its words.',
          () {
            expect(said(given.where((line) => line['type'] != 'title')), [
              'turnEnded',
              'userText: $second',
              ...secondTurn,
            ]);
          },
        );

        test('then it gives the session\'s new title, once.', () {
          expect(
            said(given.where((line) => line['type'] == 'title')),
            ['title: $newTitle'],
          );
        });
      });
    },
  );

  group(
    'Given the session as its second turn left it, and the server\'s rest lines ending each turn, the first just before your second message, the second a second after its reply,',
    () {
      late DateTime secondEnd;
      late List<Map<String, Object?>> given;
      late TranscriptSummary summary;

      setUpAll(() async {
        final sessions = await sessionsAt('image', id);
        final store = await GrokReader(
          node: grokNode(),
          sessions: sessions,
        ).read(id);
        final secondMessage = DateTime.parse(
          store.where((line) => line['type'] == 'userText').last['at']!
              as String,
        );
        final secondReply = DateTime.parse(
          store.where((line) => line['type'] == 'assistantText').last['at']!
              as String,
        );
        final firstEnd = secondMessage.subtract(
          const Duration(milliseconds: 1),
        );
        secondEnd = secondReply.add(const Duration(seconds: 1));
        final rests = File('$sessions/rests.jsonl');
        await rests.writeAsString(
          [
            for (final (turn, at) in [(1, firstEnd), (2, secondEnd)])
              '${jsonEncode({
                'grok': 'turn',
                'id': 'grok:$id:turn:$turn',
                'turn': turn,
                'sent': turn,
                'at': at.toUtc().toIso8601String(),
              })}\n',
          ].join(),
        );
        final following = Following(
          GrokReader(node: grokNode(), sessions: sessions),
          id,
          restLines: rests.path,
        );
        await following.until(
          () => following.lines.any((line) => line['id'] == 'grok:$id:turn:2'),
          what: 'its second turn\'s end',
        );
        given = [...following.lines];
        final transcript = File('$sessions/transcript.jsonl');
        await transcript.writeAsString(
          [for (final line in given) '${jsonEncode(line)}\n'].join(),
        );
        summary = await summarize([
          TranscriptFile(key: id, path: transcript.path),
        ], const GrokAdapter());
      });

      test(
        'when a reader follows it with those lines, catching both up in one read, '
        'then each turn\'s end comes after its turn\'s lines, before the next message, the store\'s own ends left out.',
        () {
          expect(said(given).skip(7), [
            'assistantText: 0',
            'grok turn: grok:$id:turn:1',
            'userText: $second',
            ...secondTurn,
            'grok turn: grok:$id:turn:2',
          ]);
        },
      );

      test(
        'when a reader follows it with those lines, catching both up in one read, '
        'then the chat knows Grok answered you at the second turn\'s end, its last turn ended then.',
        () {
          expect(
            (summary.lastTurnEndedAt, summary.answeredAt),
            (secondEnd, secondEnd),
          );
        },
      );
    },
  );

  group(
    'Given a reader following the session as its first turn left it, with the server\'s rest lines, none yet, its eight lines given,',
    () {
      late Following following;
      late File rests;

      setUp(() async {
        final sessions = await sessionsAt('turn', id);
        rests = File('$sessions/rests.jsonl');
        await rests.create();
        following = Following(
          GrokReader(node: grokNode(), sessions: sessions),
          id,
          restLines: rests.path,
        );
        await following.until(
          () => following.lines.length == 8,
          what: 'its eight lines',
        );
      });

      group('when the server writes its turn\'s end at its rest, 10:00,', () {
        setUp(() async {
          await rests.writeAsString(
            '${jsonEncode({'grok': 'turn', 'id': 'grok:$id:turn:1', 'turn': 1, 'sent': 1, 'at': '2026-12-17T10:00:00.000Z'})}\n',
          );
          await following.until(
            () => following.lines.length == 9,
            what: 'its turn\'s end',
          );
        });

        test('then the reader gives that end after the turn\'s own lines.', () {
          expect(said(following.lines).skip(7), [
            'assistantText: 0',
            'grok turn: grok:$id:turn:1',
          ]);
        });
      });
    },
  );

  group(
    'Given a reader following the session as its second turn left it, that turn\'s reply given, whose store has lost its first turn since,',
    () {
      late RunningGrok grok;
      late Following following;

      setUp(() async {
        final sessions = await sessionsAt('image', id);
        grok = RunningGrok(sessions, id);
        addTearDown(grok.end);
        following = Following(
          GrokReader(node: grokNode(), sessions: sessions),
          id,
        );
        await following.until(
          () => following.lines.any((line) => line['text'] == 'blue'),
          what: 'its second turn\'s reply',
        );
        grok.losesTurn(0);
        await following.caughtUp();
      });

      test(
        'when Grok answers your third message, "Now the docs.", with "Done.", '
        'then the reader gives that turn\'s lines alone, reading no turn before the last (S880).',
        () async {
          final before = following.lines.length;

          grok.takes(
            'Now the docs.',
            id: 'c0ffee00-0000-4000-8000-000000000003',
            sent: DateTime.utc(2026, 12, 17, 6, 10),
            reply: 'Done.',
          );
          final given = await following.caughtUp();

          expect(said(given.sublist(before)), [
            'turnEnded',
            'userText: Now the docs.',
            'assistantText: Done.',
          ]);
        },
      );
    },
  );

  group(
    'Given a reader following the session as its second turn left it, that turn\'s reply given,',
    () {
      late RunningGrok grok;
      late Following following;

      setUp(() async {
        final sessions = await sessionsAt('image', id);
        grok = RunningGrok(sessions, id);
        addTearDown(grok.end);
        following = Following(
          GrokReader(node: grokNode(), sessions: sessions),
          id,
        );
        await following.until(
          () => following.lines.any((line) => line['text'] == 'blue'),
          what: 'its second turn\'s reply',
        );
      });

      test(
        'when you take Grok back to its first turn, and it answers "Now the docs." with "Done.", '
        'then the reader gives that turn\'s lines, after all it gave (S880).',
        () async {
          final before = following.lines.length;

          grok.goesBackTo(1);
          await following.caughtUp();
          grok.takes(
            'Now the docs.',
            id: 'c0ffee00-0000-4000-8000-000000000003',
            sent: DateTime.utc(2026, 12, 17, 6, 10),
            reply: 'Done.',
          );
          final given = await following.caughtUp();

          expect(said(given.sublist(before)), [
            'userText: Now the docs.',
            'assistantText: Done.',
          ]);
        },
      );
    },
  );

  group(
    'Given a reader following the session as its second turn left it, that turn\'s reply given, on an SDK that gives the answer to "Now the docs." only from a store that lists a blob no turn names,',
    () {
      late RunningGrok grok;
      late Following following;

      setUp(() async {
        final sessions = await sessionsAt('image', id);
        grok = RunningGrok(sessions, id);
        addTearDown(grok.end);
        final apart = grok.holdsApart('named by none');
        following = Following(
          GrokReader(
            node: grokNode(),
            sessions: sessions,
            start: await sdkNeeding(apart, of: 'Now the docs.'),
          ),
          id,
        );
        await following.until(
          () => following.lines.any((line) => line['text'] == 'blue'),
          what: 'its second turn\'s reply',
        );
      });

      test(
        'when Grok answers "Now the docs." with "Done.", and the reader is asked to catch up, '
        'then what it gave by its answer holds "Done.", read from the whole store (S880).',
        () async {
          final before = (await following.caughtUp()).length;

          grok.takes(
            'Now the docs.',
            id: 'c0ffee00-0000-4000-8000-000000000003',
            sent: DateTime.utc(2026, 12, 17, 6, 10),
            reply: 'Done.',
          );
          final given = await following.caughtUp();

          expect(said(given.sublist(before)), [
            'turnEnded',
            'userText: Now the docs.',
            'assistantText: Done.',
          ]);
        },
      );
    },
  );

  group(
    'Given a reader started on the session as its second turn left it, on an SDK that throws on a store that doesn\'t list a blob no turn names,',
    () {
      late RunningGrok grok;
      late Following following;

      setUp(() async {
        final sessions = await sessionsAt('image', id);
        grok = RunningGrok(sessions, id);
        addTearDown(grok.end);
        final apart = grok.holdsApart('named by none');
        following = Following(
          GrokReader(
            node: grokNode(),
            sessions: sessions,
            start: await sdkRefusingWithout(apart),
          ),
          id,
        );
      });

      test(
        'when it is asked to catch up, '
        'then what it gave by its answer holds all that Grok said, to its second turn\'s reply, "blue" (S880).',
        () async {
          final given = await following.caughtUp();

          expect(
            [
              for (final line in given)
                if (line['type'] == 'assistantText') line['text'],
            ],
            [
              'I\'ll list the workspace and count the entries.',
              '0',
              'blue',
            ],
          );
        },
      );

      test(
        'when it caught up, Grok answers "Now the docs." with "Done.", and it is asked to catch up again, '
        'then what it gave by that answer holds "Done.", read from the whole store (S880).',
        () async {
          final before = (await following.caughtUp()).length;

          grok.takes(
            'Now the docs.',
            id: 'c0ffee00-0000-4000-8000-000000000003',
            sent: DateTime.utc(2026, 12, 17, 6, 10),
            reply: 'Done.',
          );
          final given = await following.caughtUp();

          expect(said(given.sublist(before)), [
            'turnEnded',
            'userText: Now the docs.',
            'assistantText: Done.',
          ]);
        },
      );
    },
  );

  group(
    'Given a reader following S453\'s probe session (history/background) from its first turn, where Grok\'s notices name calls of turns before theirs,',
    () {
      const probe = '4e1ea49c-4373-483e-bef7-ff6a089c8101';
      late String sessions;
      late bool Function() grows;
      late Following following;

      setUp(() async {
        sessions = await sessionsAt('background', probe);
        final grok = RunningGrok(sessions, probe);
        addTearDown(grok.end);
        grows = grok.growsFrom(1);
        following = Following(
          GrokReader(node: grokNode(), sessions: sessions),
          probe,
        );
        await following.caughtUp();
      });

      test(
        'when Grok goes on through its nine turns more, read after each, '
        'then the reader\'s last line of each id is the one a read of the whole session gives (S880).',
        () async {
          var whole = false;
          while (!whole) {
            whole = grows();
            await following.caughtUp();
          }
          final read = await GrokReader(
            node: grokNode(),
            sessions: sessions,
          ).read(probe);

          expect(
            {for (final line in following.lines) line['id']: line},
            {for (final line in read) line['id']: line},
          );
        },
      );
    },
  );

  test(
    'Given a Grok home with two runtimes, each with its Node, the second unpacked after the first, '
    'when Grok\'s Node is looked for, '
    'then it is the second\'s.',
    () async {
      final home = await Directory.systemTemp.createTemp('grok-home.');
      addTearDown(() => home.delete(recursive: true));
      for (final (runtime, at) in [
        ('a1', DateTime.utc(2026, 12, 3)),
        ('b2', DateTime.utc(2026, 12, 4)),
      ]) {
        final node = File('${home.path}/runtime/$runtime/node/bin/node');
        await node.create(recursive: true);
        await node.writeAsString('#!/bin/sh\n');
        await Process.run('chmod', ['755', node.path]);
        await Process.run('touch', [
          '-d',
          '@${at.millisecondsSinceEpoch ~/ 1000}',
          '${home.path}/runtime/$runtime',
        ]);
      }

      expect(
        GrokReader.nodeOf(home.path),
        '${home.path}/runtime/b2/node/bin/node',
      );
    },
  );

  test(
    'Given a reader whose Node starts only once let, '
    'when its following is cancelled as soon as it\'s listened to, and its Node then starts, '
    'then that Node has ended once the cancel ends.',
    () async {
      installGrokSdk();
      final starting = Completer<Process>();
      final reader = GrokReader(
        node: 'node',
        sessions: await sessionsAt('turn', id),
        start: (_, _) => starting.future,
      );
      // Stands for the reader's Node: one that runs until it's ended.
      final node = await Process.start('sleep', ['300']);
      addTearDown(() => node.kill(ProcessSignal.sigkill));
      var ended = false;
      unawaited(node.exitCode.then((_) => ended = true));

      final cancelled = reader.follow(id).lines.listen((_) {}).cancel();
      starting.complete(node);
      await cancelled;

      expect(ended, isTrue);
    },
  );
}
