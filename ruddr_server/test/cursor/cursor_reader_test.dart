import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/cursor/cursor_adapter.dart';
import 'package:ruddr_server/src/cursor/cursor_reader.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/cursor_kit.dart';
import 'support/hook_run.dart';

/// Cursor's history, read through Cursor's own SDK by the reader beside the
/// server (S186; other-agents.md, What each agent offers), on Cursor's own
/// Node, from what its kit recorded of a probe's conversation: a first
/// turn that ran `ls`, a second that ran `wc -l notes.txt`, then a resume
/// whose turn ran `echo resumed`.
void main() {
  const id = '68a35624-2617-4e47-a035-4206b7f87302';
  const first =
      'Run the shell command ls in this folder, then tell me in one short '
      'sentence how many files it lists.';
  const second =
      'Now run the shell command wc -l notes.txt, then tell me in one short '
      'sentence how many lines it has.';
  const resumed =
      'Run the shell command echo resumed, then tell me in one short '
      'sentence what it printed.';

  test(
    'Given a reader whose SDK isn\'t installed beside it, '
    'when it reads the conversation, '
    'then it fails, naming the script that installs the SDK.',
    () async {
      final folder = await Directory.systemTemp.createTemp('cursor-reader.');
      addTearDown(() => folder.delete(recursive: true));
      final script = '${folder.path}/reader.mjs';
      await File(CursorReader.scriptHere()).copy(script);
      final reader = CursorReader(
        // Never run: the reader fails before it starts.
        node: 'node',
        script: script,
        chats: await chatsAt('turn', id),
      );

      final reading = reader.read(id);

      await expectLater(
        reading,
        throwsA(
          isA<CursorReaderException>().having(
            (error) => error.message,
            'message',
            'Cursor\'s SDK isn\'t installed beside its reader: '
                'run ruddr_server/tool/cursor_sdk.sh',
          ),
        ),
      );
    },
  );

  test(
    'Given the conversation as its first turn left it, '
    'when the reader reads it, '
    'then it reads as that turn, on the model the chat last used: your words, the agent\'s call of ls, its output and the agent\'s words.',
    () async {
      final reader = CursorReader(
        node: cursorNode(),
        chats: await chatsAt('turn', id),
      );

      final lines = await reader.read(id);

      expect(said(lines), [
        'title: List Files Count',
        'runsOn: gpt-5.6-luna',
        'userText: $first',
        'toolCall: ls',
        'toolResult: README.md\nnotes.txt\n',
        'assistantText: The command lists 2 files.',
      ]);
    },
  );

  test(
    'Given the conversation as its resume left it, '
    'when the reader reads it, '
    'then it reads whole: its three turns, in order, each but the last ended.',
    () async {
      final reader = CursorReader(
        node: cursorNode(),
        chats: await chatsAt('resume', id),
      );

      final lines = await reader.read(id);

      expect(said(lines), [
        'title: List Files Count',
        'runsOn: gpt-5.6-luna',
        'userText: $first',
        'toolCall: ls',
        'toolResult: README.md\nnotes.txt\n',
        'assistantText: The command lists 2 files.',
        'turnEnded',
        'userText: $second',
        'toolCall: wc -l notes.txt',
        'toolResult: 2 notes.txt\n',
        'assistantText: `notes.txt` has 2 lines.',
        'turnEnded',
        'userText: $resumed',
        'toolCall: echo resumed',
        'toolResult: resumed\n',
        'assistantText: It printed `resumed`.',
      ]);
    },
  );

  group(
    'Given a reader following the conversation as its first turn left it, while its CLI runs, its six lines given,',
    () {
      late RunningCli cli;
      late Following following;

      setUp(() async {
        final chats = await chatsAt('turn', id);
        cli = RunningCli('$chats/turn', id);
        addTearDown(cli.end);
        following = Following(
          CursorReader(node: cursorNode(), chats: chats),
          id,
        );
        await following.until(
          () => following.lines.length == 6,
          what: 'its six lines',
        );
      });

      group('when the CLI writes its second turn,', () {
        late List<Map<String, Object?>> given;

        setUp(() async {
          await cli.writes('live');
          await following.until(
            () => following.lines.any(
              (line) => line['text'] == '`notes.txt` has 2 lines.',
            ),
            what: 'the second turn\'s words',
          );
          given = following.lines.sublist(6);
        });

        test(
          'then the reader gives that turn\'s lines alone, as it comes: the first\'s end, your words, the call of wc, its output and the agent\'s words.',
          () {
            expect(said(given), [
              'turnEnded',
              'userText: $second',
              'toolCall: wc -l notes.txt',
              'toolResult: 2 notes.txt\n',
              'assistantText: `notes.txt` has 2 lines.',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a reader starting to follow the conversation as its first turn left it, while its CLI runs, held in its first read once it has read the store\'s latest turn,',
    () {
      late String folder;
      late RunningCli cli;
      late HeldMeta held;
      late Following following;

      setUp(() async {
        final chats = await chatsAt('turn', id);
        folder = '$chats/turn';
        cli = RunningCli(folder, id);
        addTearDown(cli.end);
        held = await HeldMeta.hold(folder, id);
        following = Following(
          CursorReader(node: cursorNode(), chats: chats),
          id,
        );
        await following.untilDone(
          held.waited,
          what: 'the reader waiting on meta.json',
        );
      });

      group('when the CLI writes its second turn before that read ends,', () {
        late List<Map<String, Object?>> given;

        setUp(() async {
          await cli.writes('live');
          await held.release('turn', id);
          await following.until(
            () => following.lines.any(
              (line) => line['text'] == '`notes.txt` has 2 lines.',
            ),
            what: 'the second turn\'s words',
          );
          given = following.lines.sublist(6);
        });

        test(
          'then the reader gives that turn\'s lines as it comes, after the first\'s six: the first\'s end, your words, the call of wc, its output and the agent\'s words.',
          () {
            expect(said(given), [
              'turnEnded',
              'userText: $second',
              'toolCall: wc -l notes.txt',
              'toolResult: 2 notes.txt\n',
              'assistantText: `notes.txt` has 2 lines.',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a reader following the conversation as its second turn left it, while its CLI runs, its eleven lines given,',
    () {
      late String folder;
      late RunningCli cli;
      late Following following;

      setUp(() async {
        final chats = await chatsAt('live', id);
        folder = '$chats/live';
        cli = RunningCli(folder, id);
        following = Following(
          CursorReader(node: cursorNode(), chats: chats),
          id,
        );
        await following.until(
          () => following.lines.length == 11,
          what: 'its eleven lines',
        );
      });

      group(
        'when its session ends, its store\'s log written into it, and a resume of it writes its turn,',
        () {
          late List<Map<String, Object?>> given;

          setUp(() async {
            cli.end();
            final resume = RunningCli(folder, id);
            addTearDown(resume.end);
            await resume.writes('resume');
            await following.until(
              () => following.lines.any(
                (line) => line['text'] == 'It printed `resumed`.',
              ),
              what: 'the resumed turn\'s words',
            );
            given = following.lines.sublist(11);
          });

          test(
            'then the reader gives the resumed turn\'s lines alone: the second\'s end, your words, the call of echo, its output and the agent\'s words.',
            () {
              expect(said(given), [
                'turnEnded',
                'userText: $resumed',
                'toolCall: echo resumed',
                'toolResult: resumed\n',
                'assistantText: It printed `resumed`.',
              ]);
            },
          );
        },
      );
    },
  );

  test(
    'Given the conversation as its resume left it, and the chat\'s transcript holding its title already, '
    'when the reader reads it into that transcript, as Cursor\'s launch has it, '
    'then the transcript gains each of its other lines, in order, but its turns\' ends, which its hooks write at each stop.',
    () async {
      final chats = await chatsAt('resume', id);
      final folder = await Directory.systemTemp.createTemp('cursor-into.');
      addTearDown(() => folder.delete(recursive: true));
      final transcript = File('${folder.path}/transcript.jsonl');
      await transcript.writeAsString(
        '${jsonEncode({'type': 'title', 'id': 'title', 'title': 'List Files Count'})}\n',
      );

      final ran = await Process.run(cursorNode(), [
        '--no-warnings',
        CursorReader.scriptHere(),
        id,
        '--chats',
        chats,
        '--into',
        transcript.path,
      ]);

      expect(ran.exitCode, 0, reason: '${ran.stderr}');
      expect(
        said([
          for (final line in transcript.readAsLinesSync())
            (jsonDecode(line) as Map).cast<String, Object?>(),
        ]),
        [
          'title: List Files Count',
          'runsOn: gpt-5.6-luna',
          'userText: $first',
          'toolCall: ls',
          'toolResult: README.md\nnotes.txt\n',
          'assistantText: The command lists 2 files.',
          'userText: $second',
          'toolCall: wc -l notes.txt',
          'toolResult: 2 notes.txt\n',
          'assistantText: `notes.txt` has 2 lines.',
          'userText: $resumed',
          'toolCall: echo resumed',
          'toolResult: resumed\n',
          'assistantText: It printed `resumed`.',
        ],
      );
    },
  );

  test(
    'Given the conversation as its first turn left it, and Cursor\'s stop at 10:00 having told its lines before the reader read the store, '
    'when the reader reads it into the chat\'s transcript with its hooks\' lines, '
    'then the chat knows Cursor answered you at 10:00.',
    () async {
      final hooks = await HookRun.create(cursor: true);
      final transcript = '${hooks.root}/chat.jsonl';
      final hookLines = '${hooks.root}/chat.hooks.jsonl';
      await hooks.run(
        'cursor/on-event.sh',
        arguments: ['stop'],
        environment: {
          'RUDDR_AGENT': '1',
          'RUDDR_AGENT_KIND': 'cursor',
          'RUDDR_CURSOR_HOOK_LINES': hookLines,
          'RUDDR_CURSOR_NODE': hooks.node,
        },
        input: {'generation_id': 'g1', 'model': 'gpt-5.6-luna-low'},
        // 2026-11-27 10:00 UTC.
        now: 1795773600000,
      );

      final ran = await Process.run(cursorNode(), [
        '--no-warnings',
        CursorReader.scriptHere(),
        id,
        '--chats',
        await chatsAt('turn', id),
        '--into',
        transcript,
        '--hook-lines',
        hookLines,
      ]);
      final summary = await summarize([
        TranscriptFile(key: id, path: transcript),
      ], const CursorAdapter());

      expect(ran.exitCode, 0, reason: '${ran.stderr}');
      expect(
        (summary.latestMessage?.text, summary.answeredAt),
        (
          'The command lists 2 files.',
          DateTime.utc(2026, 11, 27, 10),
        ),
      );
    },
  );

  test(
    'Given the conversation with its two turns, and both their stops told in its hooks\' lines, the first just before your second message, the second a second after its reply, '
    'when the reader catches both up into the chat\'s transcript in one read, '
    'then the chat knows Cursor answered you at the second stop.',
    () async {
      final hooks = await HookRun.create(cursor: true);
      final chats = await chatsAt('live', id);
      final store = await CursorReader(
        node: cursorNode(),
        chats: chats,
      ).read(id);
      final secondMessage = DateTime.parse(
        store.where((line) => line['type'] == 'userText').last['at']! as String,
      );
      final secondReply = DateTime.parse(
        store.where((line) => line['type'] == 'assistantText').last['at']!
            as String,
      );
      final firstStop = secondMessage.subtract(const Duration(milliseconds: 1));
      final secondStop = secondReply.add(const Duration(seconds: 1));
      for (final (generation, at) in [('g1', firstStop), ('g2', secondStop)]) {
        await hooks.run(
          'cursor/on-event.sh',
          arguments: ['stop'],
          environment: {
            'RUDDR_AGENT': '1',
            'RUDDR_AGENT_KIND': 'cursor',
            'RUDDR_CURSOR_HOOK_LINES': '${hooks.root}/chat.hooks.jsonl',
            'RUDDR_CURSOR_NODE': hooks.node,
          },
          input: {'generation_id': generation, 'model': 'gpt-5.6-luna-low'},
          now: at.millisecondsSinceEpoch,
        );
      }

      final ran = await Process.run(cursorNode(), [
        '--no-warnings',
        CursorReader.scriptHere(),
        id,
        '--chats',
        chats,
        '--into',
        '${hooks.root}/chat.jsonl',
        '--hook-lines',
        '${hooks.root}/chat.hooks.jsonl',
      ]);
      final summary = await summarize([
        TranscriptFile(key: id, path: '${hooks.root}/chat.jsonl'),
      ], const CursorAdapter());

      expect(ran.exitCode, 0, reason: '${ran.stderr}');
      expect(
        (summary.lastTurnEndedAt, summary.answeredAt),
        (secondStop, secondStop),
      );
    },
  );

  group(
    'Given a reader following the conversation as its first turn left it into the chat\'s transcript, while its agent runs, its six lines given,',
    () {
      late HookRun hooks;
      late Process agent;
      late Process follower;
      late File transcript;

      setUpAll(() async {
        hooks = await HookRun.create(cursor: true);
        transcript = File('${hooks.root}/chat.jsonl');
        await File('${hooks.root}/chat.hooks.jsonl').create();
        agent = await Process.start('sleep', ['300']);
        addTearDown(() => agent.kill(ProcessSignal.sigkill));
        follower = await Process.start(cursorNode(), [
          '--no-warnings',
          CursorReader.scriptHere(),
          id,
          '--chats',
          await chatsAt('turn', id),
          '--follow',
          '--into',
          transcript.path,
          '--hook-lines',
          '${hooks.root}/chat.hooks.jsonl',
          '--while',
          '${agent.pid}',
        ]);
        addTearDown(follower.kill);
        await until(
          () =>
              transcript.existsSync() &&
              transcript.readAsLinesSync().length == 6,
          what: 'its six lines',
        );
      });

      group('when Cursor\'s stop at 10:00 tells its lines,', () {
        setUpAll(() async {
          await hooks.run(
            'cursor/on-event.sh',
            arguments: ['stop'],
            environment: {
              'RUDDR_AGENT': '1',
              'RUDDR_AGENT_KIND': 'cursor',
              'RUDDR_CURSOR_HOOK_LINES': '${hooks.root}/chat.hooks.jsonl',
              'RUDDR_CURSOR_NODE': hooks.node,
            },
            input: {'generation_id': 'g1', 'model': 'gpt-5.6-luna-low'},
            // 2026-11-27 10:00 UTC.
            now: 1795773600000,
          );
          await until(
            () => transcript.readAsStringSync().contains('"turnEnded"'),
            what: 'the turn\'s end',
          );
          agent.kill(ProcessSignal.sigkill);
          await follower.exitCode.timeout(hangAfter);
        });

        test(
          'then the transcript gains what the turn ran on, then its end, after the turn\'s own lines.',
          () {
            expect(
              said([
                for (final line in transcript.readAsLinesSync())
                  (jsonDecode(line) as Map).cast<String, Object?>(),
              ]).skip(5),
              [
                'assistantText: The command lists 2 files.',
                'runsOn: gpt-5.6-luna-low',
                'turnEnded',
              ],
            );
          },
        );
      });
    },
  );

  test(
    'Given a reader whose Node starts only once let, '
    'when its following is cancelled as soon as it\'s listened to, and its Node then starts, '
    'then that Node has ended once the cancel ends.',
    () async {
      final starting = Completer<Process>();
      final reader = CursorReader(
        node: 'node',
        chats: await chatsAt('turn', id),
        start: (_, _) => starting.future,
      );
      // Stands for the reader's Node: one that runs until it's ended.
      final node = await Process.start('sleep', ['300']);
      addTearDown(() => node.kill(ProcessSignal.sigkill));
      var ended = false;
      unawaited(node.exitCode.then((_) => ended = true));

      final cancelled = reader.follow(id).listen((_) {}).cancel();
      starting.complete(node);
      await cancelled;

      expect(ended, isTrue);
    },
  );
}
