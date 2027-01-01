// Its server's build takes minutes on a busy PC.
@Timeout(Duration(minutes: 10))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import 'chats/support/link_lines.dart' show claudeToolUse;
import 'hc/support/fake_core.dart';
import 'hc/support/waits.dart';
import 'reviews/support/review_repos.dart' show commitChanges;
import 'server_start_test.dart' show StartedServer;
import 'support/answering_disk.dart';
import 'support/scratch_files.dart';
import 'support/server_process.dart' show compiledServer;
import 'team/support/team_support.dart';
import 'transcripts/support/fixtures.dart' show appendLines;
import 'transcripts/support/packed.dart' show packsAway;

/// How long a server that's asked to end may take, whatever it does (S983):
/// while it does, you have no Ruddr.
const _gone = Duration(seconds: 10);

/// The server these tests ask to end.
const _entrypoint = 'test/fixtures/with_a_project.dart';

void main() {
  late AnsweringDisk disk;
  late FakeHcCore core;
  late String harbor;
  late String record;

  // Built first, apart from the time a test has.
  setUpAll(() => compiledServer(target: _entrypoint));

  setUp(() async {
    disk = await AnsweringDisk.make();
    core = await FakeHcCore.start();
    addTearDown(core.stop);
    harbor = await gitRepository(name: 'harbor');
    record = '${await newScratch('server-stop')}/claude.jsonl';
  });

  group(
    'Given a server with a chat of 6,000 messages, whose transcript its disk takes minutes to read,',
    () {
      late StartedServer server;
      late Client app;
      late int project;

      setUp(() async {
        final first = await _withAChat(harbor, record, disk: disk, core: core);
        addTearDown(first.stop);
        project = await _projectOf(first);
        await _writeMessages(record, count: 6000);
        disk.readsSlowly(record, each: const Duration(milliseconds: 500));
        server = await first.restarted();
        addTearDown(server.stop);
        app = await _pairedWith(server);
      });

      test(
        'when it\'s asked to end while it keeps what was said in the chat, '
        'then it\'s gone within 10 seconds, by itself.',
        () async {
          await until(
            () => Directory('${server.folder}/words').existsSync(),
            what: 'the words to be kept',
          );

          final ended = await server.endsWithin(_gone);

          expect(ended, 0, reason: server.output);
        },
      );

      test(
        'when it\'s asked to end while an app waits for the chat, '
        'then it\'s gone within 10 seconds, by itself.',
        () async {
          await _follows(
            app.chats.watchModels(null, cards: true, holds: const []),
          );

          final ended = await server.endsWithin(_gone);

          expect(ended, 0, reason: server.output);
        },
      );

      test(
        'when it\'s asked to end while you look for words in the chat, '
        'then it\'s gone within 10 seconds, by itself.',
        () async {
          await _follows(app.chat.find(1, 'no such words'));

          final ended = await server.endsWithin(_gone);

          expect(ended, 0, reason: server.output);
        },
      );

      test(
        'when it\'s asked to end while it finds the chat that wrote a file, '
        'then it\'s gone within 10 seconds, by itself.',
        () async {
          await _asks(
            app,
            app.files.writer(project, harbor, 'lib/harbor.dart'),
          );

          final ended = await server.endsWithin(_gone);

          expect(ended, 0, reason: server.output);
        },
      );

      test(
        'when it\'s asked to end while it looks back for a message, '
        'then it\'s gone within 10 seconds, by itself.',
        () async {
          await _asks(app, app.chat.message(1, 'no-such-message'));

          final ended = await server.endsWithin(_gone);

          expect(ended, 0, reason: server.output);
        },
      );

      test(
        'when it\'s asked to end while it lists the chat\'s links, '
        'then it\'s gone within 10 seconds, by itself.',
        () async {
          await _asks(app, app.chat.links(1));

          final ended = await server.endsWithin(_gone);

          expect(ended, 0, reason: server.output);
        },
      );
    },
  );

  test(
    'Given a server held by one piece of work that doesn\'t end, '
    'when it\'s asked to end, '
    'then it\'s gone within 10 seconds, by itself.',
    () async {
      final server = await _withAChat(
        harbor,
        record,
        disk: disk,
        core: core,
        environment: {'HELD_BY': 'work'},
      );
      addTearDown(server.stop);
      await _isHeld(server);

      final ended = await server.endsWithin(_gone);

      expect(ended, 0, reason: server.output);
    },
  );

  test(
    'Given a server whose log nobody reads, with a megabyte of it yet to be written, '
    'when it\'s asked to end, '
    'then it\'s gone within 10 seconds, by itself.',
    () async {
      final server = await _withAChat(
        harbor,
        record,
        disk: disk,
        core: core,
        environment: {'HELD_BY': 'its log'},
      );
      addTearDown(server.stop);
      server.leavesItsLogUnread();
      await _isHeld(server);

      final ended = await server.endsWithin(_gone);

      expect(ended, 0, reason: server.output);
    },
  );

  test(
    'Given a server whose git answers nothing for minutes, '
    'when it\'s asked to end while a call waits for that git, '
    'then it\'s gone within 10 seconds, by itself.',
    () async {
      final held = '${await newScratch('held-git')}/held';
      final server = await _withAChat(
        harbor,
        record,
        disk: disk,
        core: core,
        environment: {'HELD_GIT': held},
        programs: {'git': await _heldGit()},
      );
      addTearDown(server.stop);
      final project = await _projectOf(server);
      final app = await _pairedWith(server);
      await File(held).create();
      addTearDown(() => File(held).delete());
      await _asks(app, app.files.worktrees(project));
      await until(File('$held.asked').existsSync, what: 'git to be asked');

      final ended = await server.endsWithin(_gone);

      expect(ended, 0, reason: server.output);
    },
  );

  test(
    'Given a server with the review of a chat\'s work, which holds a file of 1,000,000 lines that its disk takes minutes to read, '
    'when it\'s asked to end while it finds that file\'s lines for you, '
    'then it lets go of that read, and is gone within 10 seconds, by itself.',
    () async {
      final tides = [
        for (var line = 1; line <= 1000000; line++) 'tide $line comes in\n',
      ].join();
      await commitChanges(
        harbor,
        'feat: tides',
        branch: 'tides',
        at: '2026-12-29T09:00:00Z',
        files: {'tides.txt': tides},
      );
      // Where the server leaves a long file's text, to read it there.
      final scratch = await newScratch('left-texts');
      final server = await _withAChat(
        harbor,
        record,
        disk: disk,
        core: core,
        environment: {'CHAT_REVIEW': 'yes', 'TMPDIR': scratch},
      );
      addTearDown(server.stop);
      await _projectOf(server);
      final review = int.parse(
        File('${server.folder}/review').readAsStringSync(),
      );
      final app = await _pairedWith(server);
      disk.readsSlowly('/text', each: const Duration(milliseconds: 500));
      final asked = app.reviews.lines(
        review,
        'tides.txt',
        ReviewSide.head,
        1,
        10,
      );
      await _asks(app, asked);
      await until(
        () => Directory(scratch)
            .listSync(recursive: true)
            .whereType<File>()
            .any((file) => file.lengthSync() == tides.length),
        what: 'the file\'s text left on the disk',
      );
      await app.agents.descriptors();

      final ended = await server.endsWithin(_gone);

      expect(
        (ended, server.output.contains('its stop waits no longer for')),
        (0, false),
        reason: server.output,
      );
    },
  );

  test(
    'Given a server with 40 sessions Codex ran on 20 December and packed away in its home, and one of the 21st, and a disk that takes 2 seconds for each read of one, '
    'when it\'s asked to end while it reads where they ran, '
    'then it opens none of the others, and is gone within 10 seconds, its stop done.',
    () async {
      final first = await _withAChat(harbor, record, disk: disk, core: core);
      addTearDown(first.stop);
      // Its usage is read from the newest, as it starts.
      for (final (day, count) in [(20, 40), (21, 1)]) {
        for (var n = 0; n < count; n++) {
          final session = '100400$day-0000-4a1a-8a1a-0000000000${10 + n}';
          final rollout =
              '${first.home}/.codex/sessions/2026/12/$day/'
              'rollout-2026-12-${day}T09-00-00-$session.jsonl';
          await File(rollout).create(recursive: true);
          await appendLines(rollout, [
            jsonEncode({
              'type': 'session_meta',
              'payload': {'id': session, 'cwd': harbor},
            }),
          ]);
          await packsAway(rollout);
        }
      }
      disk.readsSlowly('.jsonl.zst', each: const Duration(seconds: 2));
      final server = await first.restarted();
      addTearDown(server.stop);
      Set<String> reading() => {
        for (final path in server.opened)
          if (path.contains('/2026/12/20/')) path,
      };
      await until(
        () => reading().isNotEmpty,
        what: 'it to read where they ran',
      );

      var gone = false;
      final ending = server.endsWithin(_gone).whenComplete(() => gone = true);
      await server.untilSaid('its reads under way end here');
      final underWay = reading();
      final others = <String>{};
      await until(
        () {
          others.addAll(reading().difference(underWay));
          return gone;
        },
        what: 'it to be gone, or to have had its time',
        within: _gone * 2,
      );
      final ended = await ending;

      expect(
        (ended, server.output.contains('SERVERPOD shutdown completed')),
        (0, true),
        reason: server.output,
      );
      expect(others, isEmpty);
    },
  );

  test(
    'Given a server whose stop has a step that never ends, and a chat whose agent has just edited lib/harbor.dart, '
    'when you ask who wrote that file, and the server is asked to end with that edit not kept yet, and starts again, '
    'then it kept that edit before its time ran out, and names that chat.',
    () async {
      final first = await _withAChat(
        harbor,
        record,
        disk: disk,
        core: core,
        environment: {'HELD_BY': 'its stop'},
      );
      addTearDown(first.stop);
      final project = await _projectOf(first);
      // Started again, it has the chat among those it read as it started.
      final server = await first.restarted();
      addTearDown(server.stop);
      final token = await server.appToken;
      final app = await _pairedWith(server, token: token);
      await appendLines(record, [
        claudeToolUse('toolu_1', 'Edit', {
          'file_path': '$harbor/lib/harbor.dart',
          'old_string': 'a',
          'new_string': 'b',
        }, DateTime.now()),
      ]);
      final writer = await app.files.writer(project, harbor, 'lib/harbor.dart');
      if (writer == null) throw StateError('no chat wrote it');
      final work = File('${server.folder}/work/$writer.json');
      bool isKept() =>
          work.existsSync() &&
          work.readAsStringSync().contains('$harbor/lib/harbor.dart');
      final keptBefore = isKept();

      final ended = await server.endsWithin(_gone);
      final kept = isKept();
      final again = await server.restarted();
      addTearDown(again.stop);
      final appAgain = await _pairedWith(again, token: token);
      final named = await appAgain.files.writer(
        project,
        harbor,
        'lib/harbor.dart',
      );

      expect(
        (keptBefore, ended, kept, named),
        (false, 0, true, writer),
        reason: server.output,
      );
    },
  );

  test(
    'Given a server with a call under way that waits for git, '
    'when it\'s asked to end, and git answers a second later, '
    'then so does that call, before the server is gone.',
    () async {
      final held = '${await newScratch('held-git')}/held';
      final server = await _withAChat(
        harbor,
        record,
        disk: disk,
        core: core,
        environment: {'HELD_GIT': held},
        programs: {'git': await _heldGit()},
      );
      addTearDown(server.stop);
      final project = await _projectOf(server);
      final app = await _pairedWith(server);
      await File(held).create();
      final asked = app.files.worktrees(project);
      await _asks(app, asked);
      await until(File('$held.asked').existsSync, what: 'git to be asked');

      final ending = server.endsWithin(_gone);
      await server.untilSaid('SERVERPOD initiating shutdown');
      await File(held).delete();
      final answered = await asked;
      final ended = await ending;

      expect((answered.length, ended), (1, 0), reason: server.output);
    },
  );
}

/// A server on [disk] and [core], with a project of [harbor]'s, and a chat of
/// it whose transcript is at [record], still empty.
Future<StartedServer> _withAChat(
  String harbor,
  String record, {
  required AnsweringDisk disk,
  required FakeHcCore core,
  Map<String, String> environment = const {},
  Map<String, String> programs = const {},
}) async {
  await File(record).create();
  return StartedServer.start(
    entrypoint: _entrypoint,
    environment: {
      ...disk.environment,
      'PROJECT_FOLDER': harbor,
      'HELD_TRANSCRIPT': record,
      'HC_SOCKET': core.socketPath,
      'RUDDR_SHELL': '/bin/sh',
      ...environment,
    },
    programs: programs,
  );
}

/// A git of its own, which answers nothing while the file `HELD_GIT` names is
/// there, and says beside it that it was asked.
Future<String> _heldGit() async {
  final git = '${await newScratch('stand-in-git')}/git';
  await writeFiles(
    File(git).parent.path,
    {
      'git':
          '#!/bin/sh\n'
          '[ ! -e "\$HELD_GIT" ] || : > "\$HELD_GIT.asked"\n'
          'while [ -e "\$HELD_GIT" ]; do sleep 0.1; done\n'
          'exec /usr/bin/git "\$@"\n',
    },
    runnable: {'git'},
  );
  return git;
}

/// Has [server] be held, as its `HELD_BY` says, done once it is.
Future<void> _isHeld(StartedServer server) async {
  await _projectOf(server);
  await File('${server.folder}/hold').create();
  await until(File('${server.folder}/held').existsSync, what: 'it to be held');
}

/// [server]'s project, once it's made.
Future<int> _projectOf(StartedServer server) async {
  final made = File('${server.folder}/project');
  await until(made.existsSync, what: 'the project');
  return int.parse(made.readAsStringSync());
}

/// An app paired with [server], as the one of [token] is, or, without one,
/// one that pairs with it now.
Future<Client> _pairedWith(StartedServer server, {String? token}) async {
  final app = Client('http://127.0.0.1:${server.port}/')
    ..authKeyProvider = PairedKey(token ?? await server.appToken);
  addTearDown(app.close);
  return app;
}

/// Writes [count] messages in the Claude transcript at [path], yours and its
/// agent's by turns, 10 KB each, two minutes apart up to now.
Future<void> _writeMessages(String path, {required int count}) async {
  final words = 'The tide turns at the harbor. ' * 340;
  final from = DateTime.now().subtract(Duration(minutes: 2 * count));
  final lines = File(path).openWrite();
  for (var at = 0; at < count; at++) {
    final yours = at.isEven;
    lines.writeln(
      jsonEncode({
        'type': yours ? 'user' : 'assistant',
        'uuid': 'message-$at',
        'timestamp': from
            .add(Duration(minutes: 2 * at))
            .toUtc()
            .toIso8601String(),
        'message': {
          'role': yours ? 'user' : 'assistant',
          if (!yours) 'id': 'answer-$at',
          'content': yours
              ? words
              : [
                  {'type': 'text', 'text': words},
                ],
        },
      }),
    );
  }
  await lines.close();
}

/// Asks [app]'s server for [answer], done once that call is under way there,
/// as the server has answered another since. Throws where it ended by then.
Future<void> _asks(Client app, Future<Object?> answer) async {
  var ended = false;
  unawaited(
    answer.then<void>(
      (_) => ended = true,
      onError: (Object _) => ended = true,
    ),
  );
  await app.agents.descriptors();
  if (ended) throw StateError('the call ended before the server was to');
}

/// Follows [stream], done once its first word is in.
Future<void> _follows(Stream<Object?> stream) async {
  final first = Completer<void>();
  final follows = stream.listen(
    (_) {
      if (!first.isCompleted) first.complete();
    },
    onError: (Object _) {},
  );
  addTearDown(follows.cancel);
  await untilDone(first.future, 'the stream\'s first word');
}
