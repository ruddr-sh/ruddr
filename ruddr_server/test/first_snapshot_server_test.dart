import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart' show HcFrame;
import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:test/test.dart';

import 'hc/support/fake_core.dart';
import 'hc/support/waits.dart';
import 'reviews/support/review_repos.dart';
import 'server_start_test.dart' show StartedServer;
import 'support/executables.dart' show writeExecutable;
import 'support/scratch_files.dart';
import 'support/tools_here.dart';
import 'team/support/team_support.dart';

/// The server's start sets off what no first snapshot reads once the list
/// is first ready, and on nothing else (S545; docs/probes/s544-start-ready.md):
/// the reviews' follows and New project's folders go then, so their git
/// holds none of the start's reads up, a recovery from hc's retry among
/// them, whatever hc does before. Bring in's list is read only once it
/// looks (L594). Each runs the compiled server of a project, the
/// review of a chat started in it and a chat whose read the test holds, so
/// that the list is ready only once the test lets that read go, on a fake
/// hc.
void main() {
  /// A program at [path] that writes down each run, its folder and its
  /// arguments, in [log], then runs [then], or prints [prints].
  String writingDown(
    String path, {
    required String log,
    String? then,
    String prints = '',
  }) => writeExecutable(
    path,
    '#!/bin/sh\n'
    'printf \'%s %s\\n\' "\$PWD" "\$*" >> \'$log\'\n'
    '${then == null ? "printf '%s' '$prints'" : "exec '$then' \"\$@\""}\n',
  ).path;

  /// The runs [log] holds, one a line; none for no file.
  List<String> runsIn(String log) => switch (textAt(log)) {
    final text? => text.split('\n').where((line) => line.isNotEmpty).toList(),
    null => const [],
  };

  /// Those of [runs] in or of the folder [folder].
  List<String> runsOf(List<String> runs, String folder) => [
    for (final run in runs)
      if (run.contains(folder)) run,
  ];

  /// The frame answering the subscription hc held, its connection's first
  /// call, as hc_client numbers them from 1: hc's snapshot, its terminals
  /// [core]'s.
  HcFrame snapshotOf(FakeHcCore core) => HcFrame.rpc({
    'jsonrpc': '2.0',
    'id': 1,
    'result': {
      'channel': FakeHcCore.eventChannel,
      'seq': core.seq,
      'terminals': core.terminals,
    },
  });

  /// Writes, in [home]'s Claude folder, a session of Claude's run in
  /// [folder], its one message [message], as Bring in finds it (§8.5).
  Future<void> claudeSessionIn(
    String home, {
    required String folder,
    required String message,
  }) async {
    const session = '5e55e540-c11c-4a1a-8a1a-000000000545';
    final projects = Directory(
      '$home/.claude/projects/${folder.replaceAll(RegExp('[^A-Za-z0-9]'), '-')}',
    );
    await projects.create(recursive: true);
    await File('${projects.path}/$session.jsonl').writeAsString(
      '${jsonEncode({
        'type': 'user',
        'uuid': '$session-u1',
        'timestamp': '2026-12-20T08:00:01.000Z',
        'cwd': folder,
        'sessionId': session,
        'message': {'role': 'user', 'content': message},
      })}\n',
    );
  }

  /// Makes [path] a FIFO, so a read of it waits for a writer. Gives what
  /// lets that read go, once: a writer comes, an empty file takes the
  /// FIFO's place for the reads after, and the writer goes, so the read
  /// ends. The test or group's end lets it go too.
  Future<Future<void> Function()> heldAt(String path) async {
    final made = await Process.run('mkfifo', [path]);
    if (made.exitCode != 0) throw StateError('mkfifo: ${made.stderr}');
    var gone = false;
    Future<void> letGo() async {
      if (gone) return;
      gone = true;
      // Read and write, so it waits for no reader.
      final writer = await File(path).open(mode: FileMode.write);
      await File(path).delete();
      await File(path).writeAsString('');
      await writer.close();
    }

    addTearDown(letGo);
    return letGo;
  }

  /// Starts the server of [repository]'s project, the review of a chat
  /// started there, and a chat whose one transcript is [scratch]'s `held`,
  /// with stand-ins of git and Orca that write down each run in
  /// [scratch]'s `git-runs` and `orca-runs`, on [core]; reads the review
  /// once, runs [before] on it, then stops it, holds that chat's read
  /// ([heldAt]), and starts it again, its runs written down from then on,
  /// hc holding its first snapshot unless [holdsReply] is false. Gives the
  /// server, hc's held connection, if any, an app paired with it, the
  /// review's id, and what lets the held read go.
  Future<
    ({
      StartedServer server,
      FakeHcClient? held,
      Client app,
      int review,
      Future<void> Function() letGo,
    })
  >
  startedAgain(
    String repository, {
    required FakeHcCore core,
    required String scratch,
    bool holdsReply = true,
    Future<void> Function(StartedServer first)? before,
  }) async {
    final transcript = '$scratch/held';
    final first = await StartedServer.start(
      entrypoint: 'test/fixtures/with_a_project.dart',
      environment: {
        'PROJECT_FOLDER': repository,
        'CHAT_REVIEW': 'yes',
        'HELD_TRANSCRIPT': transcript,
        'HC_SOCKET': core.socketPath,
        'RUDDR_SHELL': '/bin/sh',
        'RUDDR_GIT': writingDown(
          '$scratch/git',
          log: '$scratch/git-runs',
          then: toolHere(Tool.git),
        ),
        'RUDDR_ORCA': writingDown(
          '$scratch/orca',
          log: '$scratch/orca-runs',
          prints: '{"worktrees":[]}',
        ),
      },
    );
    addTearDown(first.stop);
    final written = File('${first.folder}/project');
    await until(() => written.existsSync(), what: 'the project');
    final review = int.parse(
      await File('${first.folder}/review').readAsString(),
    );
    final token = await first.appToken;
    // Its card kept as the first server read it.
    final reading = Client('http://127.0.0.1:${first.port}/')
      ..authKeyProvider = PairedKey(token);
    await untilDone(
      reading.reviews
          .get(review, true)
          .firstWhere((event) => event.view != null),
      'the review read',
    );
    reading.close();
    await before?.call(first);
    // Stopped first, so that none of its runs comes after.
    await first.stopProcess();
    for (final runs in ['git-runs', 'orca-runs']) {
      final log = File('$scratch/$runs');
      if (log.existsSync()) await log.delete();
    }
    final letGo = await heldAt(transcript);
    core.holdSubscribeReply = holdsReply;
    final subscribing = core.nextSubscriber();
    final server = await first.restarted();
    addTearDown(server.stop);
    final held = holdsReply
        ? await untilDone(subscribing, 'hc asked for its snapshot')
        : null;
    final app = Client('http://127.0.0.1:${server.port}/')
      ..authKeyProvider = PairedKey(token);
    addTearDown(app.close);
    return (
      server: server,
      held: held,
      app: app,
      review: review,
      letGo: letGo,
    );
  }

  /// The [runs] written down once there is one, [what] it would be, or none
  /// when there is none [within] that long.
  Future<List<String>> runsWithin(
    Duration within,
    List<String> Function() runs, {
    required String what,
  }) async {
    try {
      await until(() => runs().isNotEmpty, within: within, what: what);
    } on TimeoutException {
      // None, as the gate has it.
    }
    return runs();
  }

  /// What [scratch]'s stand-ins wrote down from the server's start till
  /// now, the list held: git's runs in each of [folders], and Orca's. Once
  /// hc gave [server] its snapshot, as it says, it watches them for
  /// [absentFor], so that one set off then is among them.
  Future<List<String>> runsTillReady(
    StartedServer server,
    String scratch, {
    required List<String> folders,
  }) async {
    await server.untilSaid('hc: connected to hc');
    return runsWithin(
      absentFor,
      () => [
        for (final folder in folders)
          ...runsOf(runsIn('$scratch/git-runs'), folder),
        ...runsIn('$scratch/orca-runs'),
      ],
      what: 'a run of git or Orca before the list is ready',
    );
  }

  /// A repository whose branch "sledding" changes README.md from "Sled" to
  /// "Sled, sledding", checked out.
  Future<String> sleddingRepository() async {
    final repository = await gitRepository();
    await commitChanges(
      repository,
      'docs: Name the sled',
      branch: 'main',
      at: '2026-12-20T08:00:00Z',
      files: {'README.md': 'Sled\n'},
    );
    await commitChanges(
      repository,
      'docs: Say the sled sleds',
      branch: 'sledding',
      at: '2026-12-20T09:00:00Z',
      files: {'README.md': 'Sled, sledding\n'},
    );
    return repository;
  }

  group(
    'Given a repository whose branch "sledding" changes README.md from "Sled" to "Sled, sledding", checked out, the server started with a project of it, the review of a chat started there and a chat whose read the test holds, its git and Orca stand-ins that write down each run, '
    'and a session of Claude\'s found in its home, run in a repository "harbor", '
    'and the server started again, hc answering it at once, and a commit made on "sledding" meanwhile,',
    () {
      late String repository;
      late String harbor;
      late String scratch;
      late StartedServer server;
      late Client app;
      late int review;
      late Future<void> Function() letGo;
      late String pushed;

      setUpAll(() async {
        repository = await sleddingRepository();
        harbor = await gitRepository(name: 'harbor');
        scratch = await newScratch('first-snapshot');
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        (:server, held: _, :app, :review, :letGo) = await startedAgain(
          repository,
          core: core,
          scratch: scratch,
          holdsReply: false,
          before: (first) => claudeSessionIn(
            first.home,
            folder: harbor,
            message: 'Moor the boats',
          ),
        );
        pushed = await commitChanges(
          repository,
          'docs: Say where the sled goes',
          branch: 'sledding',
          at: '2026-12-20T10:00:00Z',
          files: {'README.md': 'Sled, sledding downhill\n'},
        );
      });

      group(
        'when the app opens the chat list, the test lets the held read go once hc gave its snapshot, and Bring in looks a while after git ran in harbor,',
        () {
          late List<String> beforeReady;
          late List<String> gitAfter;
          late List<String> orcaAfter;
          late List<String> harborRead;
          late List<FoundRepository> looked;
          late ChatListEvent listed;
          late ReviewView followed;

          setUpAll(() async {
            final listing = app.chats.watchList().first;
            beforeReady = await runsTillReady(
              server,
              scratch,
              folders: [repository, harbor],
            );
            await letGo();
            listed = await untilDone(listing, 'the list\'s snapshot');
            followed = (await untilDone(
              app.reviews
                  .get(review, true)
                  .firstWhere((event) => event.view?.head == pushed),
              'the review at the commit made meanwhile',
            )).view!;
            await until(
              () =>
                  runsIn('$scratch/orca-runs').isNotEmpty &&
                  runsOf(runsIn('$scratch/git-runs'), harbor).isNotEmpty,
              what: 'Orca and harbor\'s git asked',
            );
            // Each list's read asks git which repository harbor is once.
            List<String> reads() => [
              for (final run in runsOf(runsIn('$scratch/git-runs'), harbor))
                if (run.contains('rev-parse')) run,
            ];
            await runsWithin(
              absentFor,
              () => reads().skip(1).toList(),
              what: 'a second read of harbor before Bring in looks',
            );
            gitAfter = runsIn('$scratch/git-runs');
            orcaAfter = runsIn('$scratch/orca-runs');
            harborRead = reads();
            looked = (await untilDone(
              app.agents.watchFound().first,
              'Bring in\'s list',
            )).repositories!;
          });

          test(
            'then neither git in the repository or in harbor, nor Orca, ran before the list was ready.',
            () {
              expect(beforeReady, isEmpty, reason: server.output);
            },
          );

          test('then the list\'s first event is its snapshot.', () {
            expect(listed.kind, ChatListEventKind.snapshot);
          });

          test(
            'then the review\'s card comes to the commit made meanwhile, its head.',
            () {
              expect(followed.head, pushed);
            },
          );

          test(
            'then Orca is asked its worktrees, and git of harbor, where Claude\'s session ran, once the list was ready.',
            () {
              expect(
                [orcaAfter, runsOf(gitAfter, harbor)],
                [
                  contains(endsWith(' worktree list --json --limit 1000')),
                  isNotEmpty,
                ],
              );
            },
          );

          test(
            'then harbor was read once before Bring in looked, for New project\'s folders alone.',
            () {
              expect(harborRead, hasLength(1), reason: server.output);
            },
          );

          test('then the look finds "Moor the boats" in harbor.', () {
            expect(
              [
                for (final repository in looked)
                  for (final agent in repository.agents)
                    (repository.name, agent.title),
              ],
              contains(('harbor', 'Moor the boats')),
            );
          });
        },
      );
    },
    testOn: 'linux',
  );

  group(
    'Given a repository whose branch "sledding" changes README.md from "Sled" to "Sled, sledding", checked out, the server started with a project of it, the review of a chat started there and a chat whose read the test holds, its git and Orca stand-ins that write down each run, '
    'and the server started again, hc holding its first snapshot,',
    () {
      late String repository;
      late String scratch;
      late FakeHcCore core;
      late StartedServer server;
      late FakeHcClient? held;
      late Client app;
      late Future<void> Function() letGo;

      setUpAll(() async {
        repository = await sleddingRepository();
        scratch = await newScratch('first-snapshot-retry');
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        (:server, :held, :app, review: _, :letGo) = await startedAgain(
          repository,
          core: core,
          scratch: scratch,
        );
      });

      group(
        'when the app opens the chat list, hc drops its first connection and gives its snapshot to the next, and the test lets the held read go once hc gave it,',
        () {
          late List<String> beforeReady;
          late ChatListEvent listed;

          setUpAll(() async {
            final listing = app.chats.watchList().first;
            final reconnecting = core.nextSubscriber();
            held!.drop();
            final retry = await untilDone(
              reconnecting,
              'hc asked again for its snapshot',
            );
            core.holdSubscribeReply = false;
            retry.pushFrames([snapshotOf(core)]);
            beforeReady = await runsTillReady(
              server,
              scratch,
              folders: [repository],
            );
            await letGo();
            listed = await untilDone(listing, 'the list\'s snapshot');
          });

          test(
            'then neither git in the repository nor Orca ran before the list was ready.',
            () {
              expect(beforeReady, isEmpty, reason: server.output);
            },
          );

          test('then the list\'s first event is its snapshot.', () {
            expect(listed.kind, ChatListEventKind.snapshot);
          });
        },
      );
    },
    testOn: 'linux',
  );

  group(
    'Given a repository whose branch "sledding" changes README.md from "Sled" to "Sled, sledding", checked out, the server started with a project of it, the review of a chat started there and a chat whose read the test holds, its git and Orca stand-ins that write down each run, '
    'and the server started again, hc holding its first snapshot,',
    () {
      late String repository;
      late String scratch;
      late FakeHcCore core;
      late StartedServer server;
      late Client app;
      late Future<void> Function() letGo;

      setUpAll(() async {
        repository = await sleddingRepository();
        scratch = await newScratch('first-snapshot-late-core');
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        (:server, held: _, :app, review: _, :letGo) = await startedAgain(
          repository,
          core: core,
          scratch: scratch,
        );
      });

      group(
        'when the app opens the chat list, hc\'s core goes with its socket during its first subscription, the server finds none there as it asks again, and the core comes back to give its snapshot, and the test lets the held read go once hc gave it,',
        () {
          late List<String> beforeReady;
          late ChatListEvent listed;

          setUpAll(() async {
            final listing = app.chats.watchList().first;
            await core.down();
            // The gateway's next try found no socket, as hc's core is away.
            await server.untilSaid('no core at ${core.socketPath}');
            final reconnecting = core.nextSubscriber();
            await core.listen();
            final retry = await untilDone(
              reconnecting,
              'hc asked again for its snapshot',
            );
            core.holdSubscribeReply = false;
            retry.pushFrames([snapshotOf(core)]);
            beforeReady = await runsTillReady(
              server,
              scratch,
              folders: [repository],
            );
            await letGo();
            listed = await untilDone(listing, 'the list\'s snapshot');
          });

          test(
            'then neither git in the repository nor Orca ran before the list was ready.',
            () {
              expect(beforeReady, isEmpty, reason: server.output);
            },
          );

          test('then the list\'s first event is its snapshot.', () {
            expect(listed.kind, ChatListEventKind.snapshot);
          });
        },
      );
    },
    testOn: 'linux',
  );
}
