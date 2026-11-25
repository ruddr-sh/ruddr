import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/dart_here.dart';
import '../languages/support/fake_languages.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A review's file's symbols at each end, as a tree, the places of the
/// symbol at the cursor, read or written, the parts of its code its
/// language's server lacks, said once with its code (S198; review.md,
/// Round 4, The code; other-agents.md, Ten parts), and the review's
/// symbols by name, Go to's. The file's language sled, served by the
/// tests' fake server; Go to's Dart, by Dart's own server, `dart
/// language-server` as `dart` on PATH runs it, skipped where Dart isn't
/// installed.
void main() {
  final noDartHere = noDart();

  withServerpod('A review\'s symbols', (sessionBuilder, _) {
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

    /// The review of the branch "stop" of a new repository, holding [main]
    /// on main and [stop] on stop, read in [languages], a device following
    /// it: its world, its page's id and the events the device was told.
    Future<({DecisionWorld world, int pageId, List<ReviewEvent> told})>
    reviewOf(
      Languages languages, {
      required Map<String, String> main,
      required Map<String, String> stop,
    }) async {
      final world = await DecisionWorld.start(
        sessionBuilder,
        languages: languages,
      );
      final repository = await gitRepository(name: 'sled');
      await commitChanges(
        repository,
        'chore: Lay the sled out',
        branch: 'main',
        at: '2026-11-25T08:00:00Z',
        files: main,
      );
      await commitChanges(
        repository,
        'feat: Stop the sled',
        branch: 'stop',
        at: '2026-11-25T09:00:00Z',
        files: stop,
      );
      final coordinator = await world.coordinatorInRepository(repository);
      final pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
      final told = await world.reviewViewing(pageId);
      return (world: world, pageId: pageId, told: told);
    }

    /// The review of the branch "stop" of a new repository, whose commit
    /// adds stop, from line 8 to 10, to lib/sled.sled [sledOnMain], read in
    /// [language], a device following it, as [reviewOf] gives it.
    Future<({DecisionWorld world, int pageId, List<ReviewEvent> told})>
    stopReviewed(Language language) => reviewOf(
      Languages([language]),
      main: {'lib/sled.sled': sledOnMain},
      stop: {
        'lib/sled.sled':
            '${sledOnMain}fn stop() {\n'
            '  return 0\n'
            '}\n',
      },
    );

    /// Until a device of review [pageId] of [world] that was [told] its
    /// events hears a base exported, after a hover at lib/sled.sled's base
    /// on line 2 exports it.
    Future<void> baseExported(
      DecisionWorld world,
      int pageId,
      List<ReviewEvent> told,
    ) async {
      await world.reviews.hover(
        pageId,
        'lib/sled.sled',
        ReviewSide.base,
        2,
        9,
      );
      await until(
        () => told.any(
          (event) =>
              event.kind == ReviewEventKind.state &&
              (event.state!.resolvedBases ?? const []).isNotEmpty,
        ),
        within: const Duration(seconds: 30),
      );
    }

    /// A scratch folder, removed after the test or group.
    Future<String> scratch() async {
      final folder = await Directory.systemTemp.createTemp('sled.');
      addTearDown(() => folder.delete(recursive: true));
      return folder.path;
    }

    /// [symbols] as the tests read them: each one's name, and its first
    /// line and its last.
    List<(String, int, int)>? spansOf(List<ReviewSymbol>? symbols) =>
        symbols == null
        ? null
        : [
            for (final symbol in symbols)
              (symbol.name, symbol.line, symbol.endLine),
          ];

    group(
      'Given the review of the branch "stop", whose commit adds stop to lib/sled.sled, its language\'s server marking no places, a device following it,',
      () {
        late DecisionWorld world;
        late int pageId;
        late List<ReviewEvent> told;

        setUp(() async {
          final log = '${await scratch()}/server.log';
          (:world, :pageId, :told) = await stopReviewed(sledLanguage(log));
        });

        test(
          'when the device shows lib/sled.sled, '
          'then its code holds its symbols at the head, brake, slow and stop, none at its base, not read yet, and lacks places alone.',
          () async {
            final code = await world.reviews.code(pageId, 'lib/sled.sled');

            expect(
              [
                spansOf(code?.newSymbols),
                spansOf(code?.oldSymbols),
                code?.lacks,
              ],
              [
                [('brake', 1, 3), ('slow', 4, 7), ('stop', 8, 10)],
                null,
                [ReviewCodePart.places],
              ],
            );
          },
        );

        test(
          'when a hover at the base exports it, and the device shows lib/sled.sled, '
          'then its code holds its symbols at the base too, brake and slow.',
          () async {
            await baseExported(world, pageId, told);
            final code = await world.reviews.code(pageId, 'lib/sled.sled');

            expect(
              [code?.baseResolved, spansOf(code?.oldSymbols)],
              [
                true,
                [('brake', 1, 3), ('slow', 4, 7)],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "stop", whose commit adds stop to lib/sled.sled, its language\'s server failing to give a document\'s symbols,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          final log = '${await scratch()}/server.log';
          (:world, :pageId, told: _) = await stopReviewed(
            sledLanguage(log, failSymbols: true),
          );
        });

        test(
          'when the device shows lib/sled.sled, '
          'then its code holds the tokens of the lines its change shows at the head, fn and stop on stop\'s first line among them, with no symbols.',
          () async {
            final code = await world.reviews.code(pageId, 'lib/sled.sled');

            expect(
              [
                [
                  for (final token in code?.newTokens ?? <ReviewToken>[])
                    if (token.line == 8)
                      (token.line, token.start, token.length),
                ],
                code?.newSymbols,
              ],
              [
                [(8, 0, 2), (8, 3, 4)],
                isEmpty,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "stop", whose commit changes lib/sled.sled, web/sled.ts and tool/sled.py, TypeScript\'s server a command that can\'t start, Python\'s not on this machine, its base exported by a hover on lib/sled.sled,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          final folder = await scratch();
          final List<ReviewEvent> told;
          (:world, :pageId, :told) = await reviewOf(
            Languages([
              sledLanguage('$folder/server.log'),
              Languages.typescript.copyWith(
                command: ['$folder/no-typescript-server'],
              ),
            ]),
            main: {
              'lib/sled.sled': sledOnMain,
              'web/sled.ts': 'export const speed = 1;\n',
              'tool/sled.py': 'speed = 1\n',
            },
            stop: {
              'lib/sled.sled': '${sledOnMain}fn stop() {\n}\n',
              'web/sled.ts': 'export const speed = 2;\n',
              'tool/sled.py': 'speed = 2\n',
            },
          );
          await baseExported(world, pageId, told);
        });

        test(
          'when the device shows web/sled.ts, '
          'then its code lacks symbols and places, its base read as exported, so the app keeps it.',
          () async {
            final code = await world.reviews.code(pageId, 'web/sled.ts');

            expect(
              [code?.lacks, code?.baseResolved],
              [
                [ReviewCodePart.symbols, ReviewCodePart.places],
                true,
              ],
            );
          },
        );

        test(
          'when the device shows tool/sled.py, '
          'then its code lacks symbols and places, its base read as exported, so the app keeps it.',
          () async {
            final code = await world.reviews.code(pageId, 'tool/sled.py');

            expect(
              [code?.lacks, code?.baseResolved],
              [
                [ReviewCodePart.symbols, ReviewCodePart.places],
                true,
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "stop" of lib/sled.sled, its language\'s server marking a word\'s places,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          final log = '${await scratch()}/server.log';
          (:world, :pageId, told: _) = await stopReviewed(
            sledLanguage(log, highlights: true),
          );
        });

        test(
          'when the device asks for the places of grip at the head, on line 5, '
          'then they are slow\'s grip, read, its let, written, then its use halved and its return, read.',
          () async {
            final places = await world.reviews.places(
              pageId,
              'lib/sled.sled',
              ReviewSide.head,
              5,
              6,
            );

            expect(
              [
                for (final place in places)
                  (place.line, place.start, place.length, place.use),
              ],
              [
                (4, 8, 4, ReviewSymbolUse.read),
                (5, 6, 4, ReviewSymbolUse.write),
                (5, 13, 4, ReviewSymbolUse.read),
                (6, 9, 4, ReviewSymbolUse.read),
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "stop" of lib/sled.sled, its language\'s server a command that can\'t start,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          final folder = await scratch();
          (:world, :pageId, told: _) = await stopReviewed(
            sledLanguage(
              '$folder/server.log',
            ).copyWith(command: ['$folder/no-sled-server']),
          );
        });

        test(
          'when the device shows lib/sled.sled, '
          'then its code comes with no tokens and no symbols, lacking symbols and places.',
          () async {
            final code = await world.reviews.code(pageId, 'lib/sled.sled');

            expect(
              [code?.newTokens, code?.newSymbols ?? const [], code?.lacks],
              [
                isEmpty,
                isEmpty,
                [ReviewCodePart.symbols, ReviewCodePart.places],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "runner" of the package sleds, whose commit adds the class SledRunner to lib/sled.dart, read by Dart\'s server, its file shown,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          if (noDartHere != null) return;
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: const Languages([Languages.dart]),
          );
          final repository = await gitRepository(name: 'sleds');
          await commitChanges(
            repository,
            'chore: Lay the sleds out',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {
              '.gitignore': '.dart_tool/\n',
              'pubspec.yaml':
                  'name: sleds\n'
                  'environment:\n'
                  '  sdk: ^3.0.0\n',
              'lib/sled.dart':
                  '/// A sled.\n'
                  'class Sled {\n'
                  '  double speed = 0;\n'
                  '}\n',
            },
          );
          await commitChanges(
            repository,
            'feat: Run the sleds',
            branch: 'runner',
            at: '2026-11-25T09:00:00Z',
            files: {
              'lib/sled.dart':
                  '/// A sled.\n'
                  'class Sled {\n'
                  '  double speed = 0;\n'
                  '}\n'
                  '\n'
                  '/// Who runs sleds.\n'
                  'class SledRunner {\n'
                  '  final sled = Sled();\n'
                  '}\n',
            },
          );
          final config = File('$repository/.dart_tool/package_config.json');
          await config.parent.create();
          await config.writeAsString(
            '{"configVersion": 2, "packages": [{"name": "sleds", '
            '"rootUri": "../", "packageUri": "lib/", "languageVersion": "3.0"}]}\n',
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          await world.reviewViewing(pageId);
          await world.reviews.code(pageId, 'lib/sled.dart');
        });

        test(
          'when the device looks for the symbols named "Runner", '
          'then it finds the class SledRunner alone, at the head, declared in lib/sled.dart from its doc comment\'s line, none of the SDK\'s.',
          () async {
            final found = await world.reviews.symbolsNamed(pageId, 'Runner');

            expect(
              [
                for (final symbol in found)
                  (
                    symbol.name,
                    symbol.kind,
                    symbol.place.path,
                    symbol.place.side,
                    symbol.place.line,
                  ),
              ],
              [('SledRunner', 5, 'lib/sled.dart', ReviewSide.head, 6)],
            );
          },
          skip: noDartHere,
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
