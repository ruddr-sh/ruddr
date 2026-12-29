@Tags(['server'])
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/pictures.dart' show pictureNameOf;
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_client/server_lacks.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/note_parts.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart' show AvatarPalettes;

import '../support/images.dart' show gifDot;
import '../support/iroh.dart' show until;
import '../support/local_servers.dart' show reachLoopback;
import '../support/scratch_core.dart';
import '../support/started_server.dart';

/// How long the server gets for what a test waits on.
const _patience = Duration(seconds: 30);

/// Every call and stream the app goes on without, each by its endpoint and
/// its method; or a whole endpoint, as the pictures'.
const _newer = {
  'agents.watchPauseAll', 'changes.list', 'chat.find', //
  'drafts.putUp', 'drafts.set', 'drafts.watch',
  'files.named', 'files.pageFilePart', 'files.watchFile', 'files.writer',
  'issues.seen', 'issues.setDraft', 'issues.watchOpen',
  'machine.keepSubscription',
  'notes.addPicture', 'notes.setTitle', 'notes.setWords', 'notes.takePicture',
  'pages.filePart',
  'pairing.leave', 'pairing.pairPhone', 'pairing.phones', 'pairing.watch',
  'pictureBytes', 'pictures',
  'projects.gitHubWords', 'projects.homeFolders', 'projects.watchNumbers',
  'roles.watch', 'routines.watch', 'routines.watchWith', 'star.watch',
  'unposted.watch',
};

/// What [call] failed with; null for one that went.
Future<Object?> _failureOf(Future<Object?> Function() call) =>
    call().then<Object?>((_) => null, onError: (Object error) => error);

/// What [events] tell until they end, or fail for the first time, the
/// failure last.
Future<List<Object?>> _toldBy(Stream<Object?> events) async {
  final told = <Object?>[];
  final over = Completer<void>();
  final listening = events.listen(
    told.add,
    onError: (Object error) {
      told.add(error);
      if (!over.isCompleted) over.complete();
    },
    onDone: () {
      if (!over.isCompleted) over.complete();
    },
  );
  await over.future.timeout(_patience);
  await listening.cancel();
  return told;
}

/// A phone's app newer than its PC's Ruddr, as a store leaves it for days
/// (A642): the app's own client over Ruddr's server, which lacks the calls a
/// newer one brought, and answers for them as Serverpod does.
void main() {
  late ScratchCore core;

  setUpAll(() async {
    reachLoopback();
    core = await ScratchCore.silent();
    addTearDown(core.stop);
  });

  /// The app over [server], its token [token], opening a dropped stream again
  /// at once.
  ({ClientApi api, ServerBackend backend}) appOver(
    StartedServer server, {
    String? token,
  }) {
    final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'))
      ..pairedToken = token;
    addTearDown(api.close);
    return (
      api: api,
      backend: ServerBackend(
        api,
        wait: (_) => const Duration(milliseconds: 20),
      ),
    );
  }

  /// The token an app is given as it pairs with [server], with none paired.
  Future<String> pairedWith(StartedServer server) async {
    final app = appOver(server);
    return (await app.api.claimPairing(wire.DevicePlatform.linux, null)).token;
  }

  /// Once [backend]'s streams have heard the server [times] more, each opened
  /// and answered on the connection the others are on.
  Future<void> hearsMore(ServerBackend backend, {required int times}) async {
    for (var time = 0; time < times; time++) {
      await backend.watchMachine().first.timeout(_patience);
    }
  }

  group(
    "Given a PC whose Ruddr is older than its phone's, and atlas, a project there with a README.md,",
    () {
      late StartedServer server;
      late ServerBackend backend;
      late String token;
      late Project atlas;

      setUpAll(() async {
        server = await StartedServer.start(core: core, lacks: _newer);
        addTearDown(server.stop);
        token = await pairedWith(server);
        backend = appOver(server, token: token).backend;
        // The rail's chats, which an app watches throughout.
        final rail = backend.watchChats().listen((_) {});
        addTearDown(rail.cancel);
        await backend.watchMachine().first.timeout(_patience);
        final folder = await Directory('${core.home}/atlas').create();
        await File('${folder.path}/README.md').writeAsString('# Atlas\n');
        for (final arguments in [
          ['init', '--quiet'],
          ['add', 'README.md'],
          [
            '-c', 'user.name=Mara', '-c', 'user.email=mara@example.com', //
            'commit', '--quiet', '-m', 'docs: Atlas',
          ],
        ]) {
          final ran = await Process.run(
            'git',
            arguments,
            workingDirectory: folder.path,
          );
          if (ran.exitCode != 0) throw StateError('git: ${ran.stderr}');
        }
        atlas = await backend.makeProject(
          folder.path,
          name: 'atlas',
          colour: AvatarPalettes.ruddr.first,
        );
      });

      /// Note [id] as the PC keeps it, read anew by another app of yours.
      Future<Note> onThePc(String id) async => (await appOver(
        server,
        token: token,
      ).backend.notes(atlas.id)).singleWhere((note) => note.id == id);

      /// README.md of atlas, in its folder.
      FilesAt readme() =>
          (project: atlas.id, worktree: atlas.folder, path: 'README.md');

      test('when you write a new note, its title and then its words, '
          'then the PC has both.', () async {
        const id = '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d01';

        await backend.setNoteTitle(id, atlas.id, 'Retries');
        await backend.setNoteWords(
          id,
          atlas.id,
          const BoxDraft(text: 'Three tries, a minute apart.'),
        );

        final kept = await onThePc(id);
        expect(
          (kept.title, kept.text),
          ('Retries', 'Three tries, a minute apart.'),
        );
      });

      test('when you put a picture in a note, '
          'then the PC has the note with it.', () async {
        const id = '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d02';
        await backend.setNoteTitle(id, atlas.id, 'Dial');

        await backend.addNotePicture(
          id,
          atlas.id,
          'dial',
          YourImage(name: 'dial.gif', bytes: gifDot),
          after: '',
        );

        final kept = await onThePc(id);
        expect(
          (kept.title, pictureNameOf(kept.images.single.id!)),
          ('Dial', 'dial.gif'),
        );
      });

      test('when you take the picture out of a note, '
          'then the PC has the note without it.', () async {
        const id = '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d03';
        final had = await backend.addNotePicture(
          id,
          atlas.id,
          'dial',
          YourImage(name: 'dial.gif', bytes: gifDot),
          after: '',
        );

        await backend.takeNotePicture(id, NoteParts.placementsOf(had).single);

        expect((await onThePc(id)).images, isEmpty);
      });

      test("when a note's title is written three times, "
          'then the PC is asked once for the call it lacks.', () async {
        const id = '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d04';

        for (final title in ['R', 'Re', 'Retry']) {
          await backend.setNoteTitle(id, atlas.id, title);
        }

        expect(server.asksFor('notes.setTitle'), 1);
      });

      test('when a note on README.md is begun, or its changes are saved, '
          'then who answers it is known, the PC asked once.', () async {
        final window = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(backend)],
        );
        addTearDown(window.dispose);
        window.listen(filesWriterProvider(readme()), (_, _) {});

        final answers = await window
            .read(filesWriterProvider(readme()).future)
            .timeout(_patience);

        expect((answers, server.asksFor('files.writer')), (null, 1));
      });

      test('when a subscription with no token is added, '
          "then the PC's own call for one says what it needs.", () async {
        final failed = await _failureOf(
          () => backend.addSubscription(
            name: 'Second',
            token: ' ',
            plan: SubscriptionPlan.max,
          ),
        );

        expect(
          failed,
          isA<Refused>().having(
            (refused) => refused.reason,
            'why',
            'A subscription needs its token.',
          ),
        );
      });

      test('when a chat is searched, '
          'then the app is told that the PC lacks it.', () async {
        final told = await _toldBy(
          backend.findInChat(const ChatId(1), 'context'),
        );

        expect(told, [isA<ServerLacks>()]);
      });

      test(
        "when a project's issues are read, "
        'then the app is told that the PC lacks them, and asks no more.',
        () async {
          final told = <Object?>[];
          final watching = backend
              .watchIssues(atlas.id)
              .listen(told.add, onError: told.add);
          addTearDown(watching.cancel);
          await until(() => told.isNotEmpty, what: 'an answer on the issues');
          await hearsMore(backend, times: 5);

          expect(
            (
              told.map((each) => '$each').toList().join(),
              server.asksFor('issues.watchOpen'),
            ),
            ('ServerLacks: issues.watchOpen', 1),
          );
        },
      );

      test(
        'when what your boxes hold is watched, and read again for a message that waited, '
        'then both are told that the PC lacks it, asked once.',
        () async {
          final told = <Object?>[];
          final watching = backend.watchDrafts().listen(
            told.add,
            onError: told.add,
          );
          addTearDown(watching.cancel);
          await until(() => told.isNotEmpty, what: 'an answer on the drafts');
          final again = await _toldBy(backend.watchDrafts());
          await hearsMore(backend, times: 5);

          expect(
            ([...told, ...again].join(', '), server.asksFor('drafts.watch')),
            ('ServerLacks: drafts.watch, ServerLacks: drafts.watch', 1),
          );
        },
      );

      test("when a project's routines are watched, "
          'then the PC is asked once.', () async {
        final told = <Object?>[];
        final watching = backend
            .watchRoutines(atlas.id)
            .listen(told.add, onError: told.add);
        addTearDown(watching.cancel);
        await until(() => told.isNotEmpty, what: 'an answer on the routines');
        await hearsMore(backend, times: 5);

        expect((told.length, server.asksFor('routines.watch')), (1, 1));
      });

      test('when what waits for Post is watched, '
          'then the PC is asked once.', () async {
        final told = <Object?>[];
        final watching = backend
            .watchUnposted(atlas.id)
            .listen(told.add, onError: told.add);
        addTearDown(watching.cancel);
        await until(() => told.isNotEmpty, what: 'an answer on the unposted');
        await hearsMore(backend, times: 5);

        expect((told.length, server.asksFor('unposted.watch')), (1, 1));
      });

      test('when the words of two texts are asked of, '
          'then neither has an answer, the PC asked once.', () async {
        final named = [
          for (final words in ['tide.dart', 'gateway.dart'])
            await backend.filesNamed(const ChatId(1), [
              (at: DateTime.utc(2026, 12, 28), words: [words]),
            ]),
        ];

        expect(('$named', server.asksFor('files.named')), ('[null, null]', 1));
      });

      test('when your home folders are read for two posts, '
          'then neither has any, the PC asked once.', () async {
        final read = [
          await _failureOf(backend.homeFolders),
          await _failureOf(backend.homeFolders),
        ];

        expect(
          (read.join(', '), server.asksFor('projects.homeFolders')),
          (
            'ServerLacks: projects.homeFolders, ServerLacks: projects.homeFolders',
            1,
          ),
        );
      });

      test(
        "when you read an issue further, twice, "
        "then it goes on with no failure, the PC asked once to keep your place.",
        () async {
          final read = [
            await _failureOf(() => backend.seenIssue(atlas.id, 1, 2)),
            await _failureOf(() => backend.seenIssue(atlas.id, 1, 3)),
          ];

          expect(
            (read.whereType<Object>().length, server.asksFor('issues.seen')),
            (0, 1),
          );
        },
      );

      test('when README.md is open, '
          'then nothing is told of it, and the PC is asked once.', () async {
        final told = <Object?>[];
        final watching = backend
            .watchFile(atlas.id, atlas.folder, 'README.md')
            .listen(told.add, onError: told.add);
        addTearDown(watching.cancel);
        await until(
          () => server.asksFor('files.watchFile') > 0,
          what: 'the ask for README.md',
        );
        await hearsMore(backend, times: 5);

        expect((told.length, server.asksFor('files.watchFile')), (0, 1));
      });

      test("when a part of a file that a page names is read, "
          "then there is none, so the file comes whole.", () async {
        final part = await backend.agentPageFilePart(
          const PageId(1),
          1,
          'clip.mp4',
          (first: 0, last: 3),
        );

        expect(part, isNull);
      });

      test("when a part of a file beside README.md's page is read, "
          "then there is none, so the file comes whole.", () async {
        final part = await backend.filesPageFilePart(
          atlas.id,
          atlas.folder,
          'clip.mp4',
          (first: 0, last: 3),
        );

        expect(part, isNull);
      });

      test('when the phone leaves its PC, '
          'then it says to update Ruddr there to unpair one phone.', () async {
        final failed = await _failureOf(backend.leave);

        expect(
          '$failed',
          'Refused: Update Ruddr on your PC to unpair one phone',
        );
      });

      test(
        'when a phone is to pair by a code, '
        'then the app says to update Ruddr there to pair on your Wi-Fi.',
        () async {
          final told = await _toldBy(backend.pairPhone());

          expect(
            told.join(),
            'Refused: Update Ruddr on your PC to pair on your Wi-Fi',
          );
        },
      );

      test('when the phones paired with it are read, '
          'then none is told, with no failure.', () async {
        final told = await _toldBy(backend.pairedPhones());

        expect(told, isEmpty);
      });

      test("when Pause all's sheet asks when its last agent stops, "
          'then it is told that the PC says none.', () async {
        final told = await _toldBy(backend.watchPauseAll());

        expect(told, [null]);
      });

      test("when a project's numbers are read, "
          'then they are told as none, for its lists to count.', () async {
        final told = await _toldBy(backend.watchProjectNumbers(atlas.id));

        expect(told, [null]);
      });

      test('when the roles are watched, '
          'then it ends, having told nothing.', () async {
        final told = await _toldBy(backend.watchRoles());

        expect(told, isEmpty);
      });

      test('when the routines with a chat are watched, '
          'then they are told as none.', () async {
        final told = await backend
            .watchRoutinesWith(const ChatId(1))
            .first
            .timeout(_patience);

        expect(told, isNull);
      });

      test("when Ruddr's ask for a star is read, "
          'then it is told as none.', () async {
        final told = await _toldBy(backend.watchStarAsk());

        expect(told, [null]);
      });

      test(
        'when an app with a token starts, '
        "then its calls go by it, though the PC can't say it's paired.",
        () async {
          final app = appOver(server).backend;
          addTearDown(app.end);
          await app.startPairing(
            keep: MemoryTokens(token),
            platform: TargetPlatform.linux,
            phone: false,
          );

          final notes = await app.notes(atlas.id).timeout(_patience);

          expect(notes, isA<List<Note>>());
        },
      );

      test('when the app asks what the PC runs, '
          'then it is told that the PC lacks it.', () async {
        final failed = await _failureOf(backend.serverChanges);

        expect('$failed', 'ServerLacks: changes.list');
      });

      test(
        'when a post is read as GitHub gets it, '
        'then the app is told that the PC lacks it, and shows your words.',
        () async {
          final failed = await _failureOf(
            () => backend.gitHubWords(atlas.id, 'See #README.md'),
          );

          expect('$failed', 'ServerLacks: projects.gitHubWords');
        },
      );

      test(
        'when what a box holds is kept, '
        'then the app is told that the PC lacks it, and keeps it itself.',
        () async {
          final failed = await _failureOf(
            () => backend.setBoxDraft(
              const DraftPlace.app('note'),
              const BoxDraft(text: 'Three tries.'),
            ),
          );

          expect('$failed', 'ServerLacks: drafts.set');
        },
      );

      test(
        "when what an issue's reply holds is kept, "
        'then the app is told that the PC lacks it, and keeps it itself.',
        () async {
          final failed = await _failureOf(
            () => backend.setIssueDraft(atlas.id, 1, 'Three tries.'),
          );

          expect('$failed', 'ServerLacks: issues.setDraft');
        },
      );
    },
  );

  group(
    "Given a phone that asked its PC's older Ruddr for what your boxes hold,",
    () {
      late StartedServer server;
      late List<Object?> told;

      setUp(() async {
        server = await StartedServer.start(core: core, lacks: {'drafts.watch'});
        addTearDown(server.stop);
        final backend = appOver(
          server,
          token: await pairedWith(server),
        ).backend;
        // The rail's chats, which an app watches throughout.
        final rail = backend.watchChats().listen((_) {});
        addTearDown(rail.cancel);
        await backend.watchMachine().first.timeout(_patience);
        told = [];
        final watching = backend.watchDrafts().listen(
          told.add,
          onError: told.add,
        );
        addTearDown(watching.cancel);
        await until(() => told.isNotEmpty, what: 'an answer on the drafts');
      });

      test('when the PC is back from its update, '
          'then what they hold is told, with nothing asked of you.', () async {
        await server.update();
        await until(() => told.length > 1, what: 'what the boxes hold');

        expect(told, [
          isA<ServerLacks>(),
          isA<DraftsTold>().having((told) => told.drafts, 'boxes', isEmpty),
        ]);
      });
    },
  );
}
