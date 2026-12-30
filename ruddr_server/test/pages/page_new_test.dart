import 'dart:io';

import 'package:ruddr_client/page_kit.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart';
import '../support/sessions.dart';

/// `ruddr page new` (S208; pages.md, *Ruddr pages first, in the app's
/// look*, The kit): a page from the kit's template in `.ruddr/pages/` of
/// the agent's repository, which its status doesn't list (S305), its base
/// baked in ahead of the kit's live link; and `ruddr page open`'s line for
/// an HTML page that links no kit.
void main() {
  withServerpod('A page from the kit', (sessionBuilder, endpoints) {
    group(
      'Given a coordinator in the git repository "app", its project\'s, on Nov 26,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            now: () => DateTime(2026, 11, 26, 10),
          );
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
        });

        group('when it starts a page on "lands-today" with page new,', () {
          late String line;
          late String written;
          late String status;

          setUpAll(() async {
            line = await world.pages.create(
              coordinator.token,
              topic: 'lands-today',
            );
            written = await File(
              '$repository/.ruddr/pages/lands-today.html',
            ).readAsString();
            status = await gitIn(repository, [
              'status',
              '--porcelain',
              '--untracked-files=all',
            ]);
          });

          test(
            'then it prints the path of lands-today.html in the repository\'s .ruddr/pages/.',
            () {
              expect(line, '$repository/.ruddr/pages/lands-today.html');
            },
          );

          test('then the repository\'s git status lists nothing new.', () {
            expect(status, '');
          });

          test(
            'then lands-today.html is titled "Lands today" under "app · Nov 26 · v1".',
            () {
              expect(
                [
                  RegExp(r'<title>([^<]*)</title>').firstMatch(written)?[1],
                  RegExp(
                    r'<p class="dp-eyebrow">([^<]*)</p>',
                  ).firstMatch(written)?[1],
                  RegExp(r'<h1>([^<]*)</h1>').firstMatch(written)?[1],
                ],
                ['Lands today', 'app · Nov 26 · v1', 'Lands today'],
              );
            },
          );

          test(
            'then lands-today.html draws with the kit\'s frame, a section with its states as tabs, its stage and its pinned rules, and with its pieces, a table, chips, a callout, code and cards.',
            () {
              final classes = {
                for (final match in RegExp(
                  r'class="([^"]*)"',
                ).allMatches(written))
                  ...match[1]!.split(' '),
              };

              expect(classes, {
                'dp',
                'dp-col',
                'dp-eyebrow',
                'dp-lede',
                'dp-sec',
                'dp-sec-h',
                'dp-size',
                'dp-tabbar',
                'dp-grp',
                'dp-tab',
                'dp-zoom',
                'dp-stage',
                'dp-fit',
                'card',
                'pt',
                'pin',
                'dp-notes',
                'dp-rules',
                'st',
                'tbl',
                'mono',
                'dim',
                'chip',
                'on',
                'callout',
                'code',
                'cards',
              });
            },
          );

          test(
            'then lands-today.html bakes in the kit\'s base, ahead of the kit\'s live link.',
            () {
              final baked = written.indexOf('\n$kitBase</style>');
              final live = written.indexOf(
                '<link rel="stylesheet" href="$kitAddress"',
              );

              expect((baked >= 0, live > baked), (true, true));
            },
          );
        });

        group('and its own .ruddr/pages/triage.html, "<p>Mine</p>",', () {
          setUpAll(() async {
            await writeIn(
              repository,
              '.ruddr/pages/triage.html',
              '<p>Mine</p>',
            );
          });

          group('when it starts a page on "triage" with page new,', () {
            late Object? refusal;
            late String kept;

            setUpAll(() async {
              refusal = await world.pages
                  .create(coordinator.token, topic: 'triage')
                  .then<Object?>((_) => null, onError: (Object error) => error);
              kept = await File(
                '$repository/.ruddr/pages/triage.html',
              ).readAsString();
            });

            test(
              'then it is refused as invalid, naming the file and `ruddr page open`.',
              () {
                expect(
                  (
                    (refusal as AgentException?)?.kind,
                    (refusal as AgentException?)?.message,
                  ),
                  (
                    AgentErrorKind.invalid,
                    '$repository/.ruddr/pages/triage.html is there already: '
                        '`ruddr page open` puts it on your chat',
                  ),
                );
              },
            );

            test('then its own .ruddr/pages/triage.html stays as it was.', () {
              expect(kept, '<p>Mine</p>');
            });
          });
        });

        test(
          'when it starts a page on "Lands" with page new, '
          'then it is refused as invalid, and no file is written.',
          () async {
            final refusal = await world.pages
                .create(coordinator.token, topic: 'Lands')
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              (
                (refusal as AgentException?)?.kind,
                await File('$repository/.ruddr/pages/Lands.html').exists(),
              ),
              (AgentErrorKind.invalid, false),
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in the git repository "app" with .ruddr/pages/lands.html from page new,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await world.pages.create(coordinator.token, topic: 'lands');
        });

        group('when its coordinator opens it on "lands",', () {
          late String line;
          late PageVersion version;

          setUpAll(() async {
            line = await world.pages.open(
              coordinator.token,
              file: '$repository/.ruddr/pages/lands.html',
              topic: 'lands',
            );
            final row = (await world.pageRowsOf(coordinator)).single;
            version = (await world.pageViewing(row.id!)).first.version!;
          });

          test(
            'then it prints "lands · page · v1", with no word of a kit.',
            () {
              expect(line, 'lands · page · v1');
            },
          );

          test(
            'then v1 keeps .ruddr/pages/lands.html alone, with no copy of the kit and nothing missing.',
            () {
              expect(
                [version.files, version.missing],
                [
                  ['.ruddr/pages/lands.html'],
                  [],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a coordinator in the git repository "app" with design/index.html, an HTML page of its own look that links no kit, and notes.md,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'design/index.html',
            '<!doctype html>\n<link rel="stylesheet" href="look.css">\n<h1>Lands</h1>\n',
          );
          await writeIn(repository, 'design/look.css', 'h1 { color: teal; }');
          await writeIn(repository, 'notes.md', '# Notes\n\nWords.\n');
        });

        test(
          'when its coordinator opens design/index.html on "design", '
          'then its line ends saying it links no kit, and that `ruddr page new` starts one with it.',
          () async {
            final line = await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );

            expect(
              line,
              'design · page · v1 · links no kit: '
              '`ruddr page new` starts one with it',
            );
          },
        );

        test(
          'when its coordinator opens notes.md on "notes", '
          'then it prints "notes · page · v1", with no word of a kit.',
          () async {
            final line = await world.pages.open(
              coordinator.token,
              file: '$repository/notes.md',
              topic: 'notes',
            );

            expect(line, 'notes · page · v1');
          },
        );
      },
    );

    group(
      'Given a coordinator in the git repository "app" with dotted.html, which links the kit as /ruddr/./kit.css, styled.html, whose own styled.css imports /ruddr/kit.css, and preview.html, a link to notes.md,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'dotted.html',
            '<!doctype html>\n<link rel="stylesheet" href="/ruddr/./kit.css">\n<h1>Dotted</h1>\n',
          );
          await writeIn(
            repository,
            'styled.html',
            '<!doctype html>\n<link rel="stylesheet" href="styled.css">\n<h1>Styled</h1>\n',
          );
          await writeIn(
            repository,
            'styled.css',
            '@import "/ruddr/kit.css";\nh1 { color: teal; }\n',
          );
          await writeIn(repository, 'notes.md', '# Notes\n\nWords.\n');
          await Link('$repository/preview.html').create('notes.md');
        });

        test(
          'when its coordinator opens dotted.html on "dotted", '
          'then it prints "dotted · page · v1", with no word of a kit.',
          () async {
            final line = await world.pages.open(
              coordinator.token,
              file: '$repository/dotted.html',
              topic: 'dotted',
            );

            expect(line, 'dotted · page · v1');
          },
        );

        test(
          'when its coordinator opens styled.html on "styled", '
          'then it prints "styled · page · v1", with no word of a kit.',
          () async {
            final line = await world.pages.open(
              coordinator.token,
              file: '$repository/styled.html',
              topic: 'styled',
            );

            expect(line, 'styled · page · v1');
          },
        );

        test(
          'when its coordinator opens preview.html on "preview", '
          'then it prints "preview · page · v1", with no word of a kit, as for notes.md.',
          () async {
            final line = await world.pages.open(
              coordinator.token,
              file: '$repository/preview.html',
              topic: 'preview',
            );

            expect(line, 'preview · page · v1');
          },
        );
      },
    );

    test(
      'Given the server, '
      'when the app asks for the kit, '
      'then it is the kit pages link live, its base and its pieces.',
      () async {
        final kit = await endpoints.pages.kit(
          asOwner(sessionBuilder),
          hasLetters: true,
        );

        expect(kit, kitStyle);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
