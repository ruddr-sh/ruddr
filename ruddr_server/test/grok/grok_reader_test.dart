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
  const id = 'da1e7074-c772-4c4f-8f3b-441078d7c7e0';
  const allowId = '0e0c9425-cd0d-46a7-a7d4-f046a3e31fe6';
  const first =
      'Run `ls` with your shell tool, then reply with how many entries it '
      'lists.';
  const image =
      '/tmp/claude-1000/s/671188111030/scratchpad/g317/guardtmp/tmp-run.Td1hA7/'
      'hc.AHGVNG/images/1/20261205T042231.485Z-square.png';
  const second = 'Reply with one word: the main color of this image.\n$image';
  const newTitle = 'Counting Directory Entries and Identifying Image Color';

  test(
    'Given a reader whose SDK isn\'t installed beside it, '
    'when it reads the session, '
    'then it fails, naming the script that installs the SDK.',
    () async {
      final folder = await Directory.systemTemp.createTemp('grok-reader.');
      addTearDown(() => folder.delete(recursive: true));
      final script = '${folder.path}/reader.mjs';
      await File(GrokReader.scriptHere()).copy(script);
      final reader = GrokReader(
        // Never run: the reader fails before it starts.
        node: 'node',
        script: script,
        sessions: await sessionsAt('turn', id),
      );

      final reading = reader.read(id);

      await expectLater(
        reading,
        throwsA(
          isA<GrokReaderException>().having(
            (error) => error.message,
            'message',
            'Cursor\'s SDK isn\'t installed beside Grok\'s reader: '
                'run ruddr_server/tool/grok_sdk.sh',
          ),
        ),
      );
    },
  );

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
        'title: Count Directory Entries with ls',
        'runsOn: gpt-6-luna',
        'userText: $first',
        'toolCall: ls',
        'assistantText: 0 entries.',
      ]);
    },
  );

  test(
    'Given the session as its first turn left it, its store\'s model taking gpt-6-luna with a 272k context, '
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
        [('gpt-6-luna', '272k')],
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
        'title: Counting Directory Entries and Identifying Image Color',
        'runsOn: gpt-6-luna',
        'userText: $first',
        'toolCall: ls',
        'assistantText: 0 entries.',
        'turnEnded',
        'userText: $second',
        'toolCall: $image',
        'assistantText: Blue',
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
    'Given a reader following the session as its first turn left it, while Grok runs, its five lines given,',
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
          () => following.lines.length == 5,
          what: 'its five lines',
        );
      });

      group('when Grok writes its second turn,', () {
        late List<Map<String, Object?>> given;

        setUp(() async {
          await grok.writes('image');
          await following.until(
            () =>
                following.lines.any((line) => line['text'] == 'Blue') &&
                following.lines.any((line) => line['title'] == newTitle),
            what: 'the second turn\'s words and the session\'s new title',
          );
          given = following.lines.sublist(5);
        });

        test(
          'then the reader gives that turn\'s lines alone, as they come: the first turn\'s end, your words, the call that read the image, its result and the agent\'s words.',
          () {
            expect(said(given.where((line) => line['type'] != 'title')), [
              'turnEnded',
              'userText: $second',
              'toolCall: $image',
              'assistantText: Blue',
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
    'Given a reader following the session as its first turn left it, while Grok runs, its five lines given, its Node paused,',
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
          () => following.lines.length == 5,
          what: 'its five lines',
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
                said(given.skip(5).where((line) => line['type'] != 'title')),
                [
                  'turnEnded',
                  'userText: $second',
                  'toolCall: $image',
                  'assistantText: Blue',
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a reader following the session as its first turn left it, while Grok runs, its five lines given, its Node watched,',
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
          () => following.lines.length == 5,
          what: 'its five lines',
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
                said(given.skip(5).where((line) => line['type'] != 'title')),
                [
                  'turnEnded',
                  'userText: $second',
                  'toolCall: $image',
                  'assistantText: Blue',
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
                following.lines.any((line) => line['text'] == 'Blue') &&
                following.lines.any((line) => line['title'] == newTitle),
            what: 'the second turn\'s words and the session\'s new title',
          );
          given = following.lines.sublist(5);
        });

        test(
          'then the reader gives that turn\'s lines as they come, after the first\'s five: the first\'s end, your words, the call that read the image, its result and the agent\'s words.',
          () {
            expect(said(given.where((line) => line['type'] != 'title')), [
              'turnEnded',
              'userText: $second',
              'toolCall: $image',
              'assistantText: Blue',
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
          expect(said(given).skip(4), [
            'assistantText: 0 entries.',
            'grok turn: grok:$id:turn:1',
            'userText: $second',
            'toolCall: $image',
            'assistantText: Blue',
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
    'Given a reader following the session as its first turn left it, with the server\'s rest lines, none yet, its five lines given,',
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
          () => following.lines.length == 5,
          what: 'its five lines',
        );
      });

      group('when the server writes its turn\'s end at its rest, 10:00,', () {
        setUp(() async {
          await rests.writeAsString(
            '${jsonEncode({'grok': 'turn', 'id': 'grok:$id:turn:1', 'turn': 1, 'sent': 1, 'at': '2026-12-05T10:00:00.000Z'})}\n',
          );
          await following.until(
            () => following.lines.length == 6,
            what: 'its turn\'s end',
          );
        });

        test('then the reader gives that end after the turn\'s own lines.', () {
          expect(said(following.lines).skip(4), [
            'assistantText: 0 entries.',
            'grok turn: grok:$id:turn:1',
          ]);
        });
      });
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
