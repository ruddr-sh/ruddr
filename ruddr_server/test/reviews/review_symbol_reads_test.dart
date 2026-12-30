import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/work_records.dart';

/// A review's reads of a symbol's places as the cursor moves and of Go
/// to's symbols as you type, each device's its own (S198; SPEC §12.5): a
/// newer read-ahead drops only its own device's older one, and a search
/// whose folder moves as it reads answers none of that folder's old
/// places. The language sled, served by the tests' fake server, which
/// holds a call while a file `.hold`, which git ignores, stands in its
/// folder.
void main() {
  withServerpod(
    'A review\'s reads of its symbols',
    (sessionBuilder, _) {
      /// lib/sled.sled on main: brake, from line 1 to 3, calls slow, from
      /// line 4 to 7, which takes grip on line 4, lets it halved on line 5
      /// and returns it on line 6.
      const sledOnMain =
          'fn brake(speed) {\n'
          '  return slow(speed)\n'
          '}\n'
          'fn slow(grip) {\n'
          '  let grip = grip / 2\n'
          '  return grip\n'
          '}\n';

      /// The review of the branch "stop" of a new repository, whose commit
      /// adds stop to lib/sled.sled [sledOnMain], read in [language], a
      /// device following it and showing lib/sled.sled, so its server runs:
      /// its world, its page's id and its repository.
      Future<({DecisionWorld world, int pageId, String repository})> stopShown(
        Language language,
      ) async {
        final world = await DecisionWorld.start(
          sessionBuilder,
          languages: Languages([language]),
        );
        final repository = await gitRepository(name: 'sled');
        await commitChanges(
          repository,
          'chore: Lay the sled out',
          branch: 'main',
          at: '2026-11-25T08:00:00Z',
          files: {'.gitignore': '.hold\n', 'lib/sled.sled': sledOnMain},
        );
        await commitChanges(
          repository,
          'feat: Stop the sled',
          branch: 'stop',
          at: '2026-11-25T09:00:00Z',
          files: {
            'lib/sled.sled':
                '${sledOnMain}fn stop() {\n'
                '  return 0\n'
                '}\n',
          },
        );
        final coordinator = await world.coordinatorInRepository(repository);
        final pageId = (await world.reviews.openForChat(
          coordinator.chatId,
        )).id!;
        await world.reviewViewing(pageId);
        await world.reviews.code(pageId, 'lib/sled.sled');
        return (world: world, pageId: pageId, repository: repository);
      }

      /// A scratch folder, removed after the test or group.
      Future<String> scratch() async {
        final folder = await Directory.systemTemp.createTemp('sled.');
        addTearDown(() => folder.delete(recursive: true));
        return folder.path;
      }

      /// Until the fake server writing to [log] holds a call of [method].
      Future<void> heldIn(String log, String method) => until(
        () => serverLines(
          log,
        ).any((line) => line.startsWith('held ') && line.endsWith(' $method')),
        within: const Duration(seconds: 30),
      );

      /// [places] as the tests read them: each one's line, column, length
      /// and use.
      List<(int, int, int, ReviewSymbolUse)> spotsOf(
        List<ReviewSymbolPlace> places,
      ) => [
        for (final place in places)
          (place.line, place.start, place.length, place.use),
      ];

      /// [found] as the tests read them: each one's name, path and line.
      List<(String, String, int)> namesOf(List<ReviewFoundSymbol> found) => [
        for (final symbol in found)
          (symbol.name, symbol.place.path, symbol.place.line),
      ];

      group(
        'Given the review of the branch "stop" of lib/sled.sled, its language\'s server marking a word\'s places, holding them while .hold stands in its folder, the file shown,',
        () {
          late DecisionWorld world;
          late int pageId;
          late String repository;
          late String log;

          setUp(() async {
            log = '${await scratch()}/server.log';
            (:world, :pageId, :repository) = await stopShown(
              sledLanguage(
                log,
                highlights: true,
                held: (method: 'textDocument/documentHighlight', name: '.hold'),
              ),
            );
          });

          test(
            'when the phone reads ahead the places of grip on line 5, and while its server holds them the desk reads ahead those of speed on line 2, '
            'then each device\'s come: slow\'s four places of grip for the phone, and brake\'s two of speed for the desk.',
            () async {
              final hold = File('$repository/.hold');
              await hold.writeAsString('');
              final phone = world.reviews.places(
                pageId,
                'lib/sled.sled',
                ReviewSide.head,
                5,
                6,
                ahead: 'phone',
              );
              await heldIn(log, 'textDocument/documentHighlight');
              final desk = world.reviews.places(
                pageId,
                'lib/sled.sled',
                ReviewSide.head,
                2,
                14,
                ahead: 'desk',
              );
              await hold.delete();
              final answers = await Future.wait([phone, desk]);

              expect(
                [spotsOf(answers[0]), spotsOf(answers[1])],
                [
                  [
                    (4, 8, 4, ReviewSymbolUse.read),
                    (5, 6, 4, ReviewSymbolUse.write),
                    (5, 13, 4, ReviewSymbolUse.read),
                    (6, 9, 4, ReviewSymbolUse.read),
                  ],
                  [
                    (1, 9, 5, ReviewSymbolUse.read),
                    (2, 14, 5, ReviewSymbolUse.read),
                  ],
                ],
              );
            },
          );
        },
      );

      group(
        'Given the review of the branch "stop" of lib/sled.sled, its language\'s server finding symbols by name, holding them while .hold stands in its folder, the file shown,',
        () {
          late DecisionWorld world;
          late int pageId;
          late String repository;
          late String log;

          setUp(() async {
            log = '${await scratch()}/server.log';
            (:world, :pageId, :repository) = await stopShown(
              sledLanguage(
                log,
                symbols: true,
                held: (method: 'workspace/symbol', name: '.hold'),
              ),
            );
          });

          test(
            'when the phone reads ahead the symbols named "brake", and while its server holds them the desk reads ahead those named "slow", '
            'then each device\'s come: brake on line 1 for the phone, and slow on line 4 for the desk.',
            () async {
              final hold = File('$repository/.hold');
              await hold.writeAsString('');
              final phone = world.reviews.symbolsNamed(
                pageId,
                'brake',
                ahead: 'phone',
              );
              await heldIn(log, 'workspace/symbol');
              final desk = world.reviews.symbolsNamed(
                pageId,
                'slow',
                ahead: 'desk',
              );
              await hold.delete();
              final answers = await Future.wait([phone, desk]);

              expect(
                [namesOf(answers[0]), namesOf(answers[1])],
                [
                  [('brake', 'lib/sled.sled', 1)],
                  [('slow', 'lib/sled.sled', 4)],
                ],
              );
            },
          );

          test(
            'when the desk reads ahead the symbols named "brake", and while its server holds them reads ahead those named "slow", '
            'then its first answers none, and its second slow on line 4.',
            () async {
              final hold = File('$repository/.hold');
              await hold.writeAsString('');
              final first = world.reviews.symbolsNamed(
                pageId,
                'brake',
                ahead: 'desk',
              );
              await heldIn(log, 'workspace/symbol');
              final second = world.reviews.symbolsNamed(
                pageId,
                'slow',
                ahead: 'desk',
              );
              await hold.delete();
              final answers = await Future.wait([first, second]);

              expect(
                [namesOf(answers[0]), namesOf(answers[1])],
                [
                  <(String, String, int)>[],
                  [('slow', 'lib/sled.sled', 4)],
                ],
              );
            },
          );
        },
      );

      group(
        'Given the review of the branch "stop" of lib/sled.sled, its language\'s server finding symbols by name, the first it finds with its kind a word, not a number, the file shown,',
        () {
          late DecisionWorld world;
          late int pageId;

          setUp(() async {
            (:world, :pageId, repository: _) = await stopShown(
              sledLanguage(
                '${await scratch()}/server.log',
                symbols: true,
                oddKind: true,
              ),
            );
          });

          test(
            'when the device looks for the symbols named "s", '
            'then it finds both, slow, of no kind, then stop, a function.',
            () async {
              final found = await world.reviews.symbolsNamed(pageId, 's');

              expect(
                [for (final symbol in found) (symbol.name, symbol.kind)],
                [('slow', 0), ('stop', 12)],
              );
            },
          );
        },
      );

      group(
        'Given the review of a coordinator\'s work in "app" on the branch "picker", whose lib/brake.sled declares brake on line 1, '
        'and in the worktree app-sled beside it on the branch "sled", whose lib/brakes.sled declares brakes, its language\'s server finding symbols by name, holding them while .hold stands in its folder, both files shown, a device following it,',
        () {
          late DecisionWorld world;
          late int pageId;
          late String repository;
          late String sled;
          late String log;
          late List<ReviewEvent> told;

          setUp(() async {
            log = '${await scratch()}/server.log';
            world = await DecisionWorld.start(
              sessionBuilder,
              languages: Languages([
                sledLanguage(
                  log,
                  symbols: true,
                  held: (method: 'workspace/symbol', name: '.hold'),
                ),
              ]),
            );
            repository = await gitRepository(name: 'app');
            sled = '${Directory(repository).parent.path}/app-sled';
            await commitChanges(
              repository,
              'chore: Ignore the holds',
              branch: 'main',
              at: '2026-11-25T08:00:00Z',
              files: {'.gitignore': '.hold\n'},
            );
            await commitChanges(
              repository,
              'feat: Brake',
              branch: 'picker',
              at: '2026-11-25T09:00:00Z',
              files: {'lib/brake.sled': 'fn brake() {\n}\n'},
            );
            await gitIn(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'sled',
              sled,
              'main',
            ]);
            await commitChanges(
              sled,
              'feat: Brakes',
              branch: 'sled',
              at: '2026-11-25T09:30:00Z',
              files: {'lib/brakes.sled': 'fn brakes() {\n}\n'},
            );
            final coordinator = await world.coordinatorInRepository(repository);
            DateTime at(int minute) => DateTime.utc(2026, 11, 25, 9, minute);
            await world.recordFor(coordinator, [
              claudeWrite(
                '$repository/lib/brake.sled',
                cwd: repository,
                at: at(0),
              ),
              claudeCommand(
                'git worktree add -b sled ../app-sled main',
                cwd: repository,
                at: at(10),
              ),
              claudeWrite('$sled/lib/brakes.sled', cwd: repository, at: at(20)),
            ], session: 'work-brakes');
            pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
            told = await world.reviewViewing(pageId);
            await world.reviews.code(pageId, 'lib/brake.sled');
            await world.reviews.code(pageId, '../app-sled/lib/brakes.sled');
          });

          test(
            'when the device looks for the symbols named "brake", '
            'then it finds brake in app, then brakes in app-sled, each on line 1.',
            () async {
              final found = await world.reviews.symbolsNamed(pageId, 'brake');

              expect(namesOf(found), [
                ('brake', 'lib/brake.sled', 1),
                ('brakes', '../app-sled/lib/brakes.sled', 1),
              ]);
            },
          );

          test(
            'when the device looks for the symbols named "brake", and while app-sled\'s server holds them a commit in app moves brake down a line, '
            'then it finds none, app having moved as it searched.',
            () async {
              final hold = File('$sled/.hold');
              await hold.writeAsString('');
              final heads = told
                  .where((event) => event.kind == ReviewEventKind.head)
                  .length;
              final searching = world.reviews.symbolsNamed(pageId, 'brake');
              await heldIn(log, 'workspace/symbol');
              await commitChanges(
                repository,
                'feat: Brake later',
                branch: 'picker',
                at: '2026-11-25T10:00:00Z',
                files: {'lib/brake.sled': '\nfn brake() {\n}\n'},
              );
              await until(
                () =>
                    told
                        .where((event) => event.kind == ReviewEventKind.head)
                        .length >
                    heads,
                within: const Duration(seconds: 30),
              );
              await hold.delete();
              final found = await searching;

              expect(namesOf(found), isEmpty);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
