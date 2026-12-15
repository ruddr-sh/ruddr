import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../support/sessions.dart';

/// The element your notes pin to: the Decisions page's rule 7.
const rule7 =
    "Try it opens that option over the window, at the bar's state, screen "
    'and theme, and leaves the App tab as it was.';

/// docs/features/threads.md: its heading and a list whose first item is
/// "A thread starts from a message.".
const threadsMarkdown = '''# A chat's threads

- A thread starts from a message.
- The chat shows its line alone.
''';

/// A note on words you selected on a page keeps them (S409; docs.md, A
/// note on words): their text and where they start in its element's text,
/// on an HTML page as on a Markdown one, through a restart, and its line
/// to its agent quotes them before its element. A note on a whole element
/// reads as before.
void main() {
  withServerpod(
    'A note on a page\'s words',
    (sessionBuilder, endpoints) {
      group(
        'Given the HTML page design/index.html open on "design" as v1 by its coordinator, its notes at once,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await writeIn(
              repository,
              'design/index.html',
              '<section id="d" data-states="card"><ol id="rules">'
                  '${'<li>Another rule</li>' * 6}<li>$rule7</li></ol>'
                  '<p id="repeated">🔖 Fixes and Fixes</p></section>',
            );
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.pages.setNotes(pageId, PageNotes.atOnce);
          });

          group(
            'when you note "Too strong a word?" on the words "over the window", at 25 of rule 7, "#rules > li:nth-of-type(7)" in "#d-card", '
            'and the server starts again,',
            () {
              late String watched;
              late List<PageEntry> thread;

              setUp(() async {
                RuddrServices.decisions = world.decisions;
                addTearDown(() => RuddrServices.decisions = null);
                await endpoints.pages.note(
                  asOwner(sessionBuilder),
                  pageId,
                  1,
                  '#rules > li:nth-of-type(7)',
                  rule7,
                  '#d-card',
                  'Too strong a word?',
                  words: QuotedWords(text: 'over the window', start: 25),
                );
                watched = await world.nextWatch(coordinator);
                await world.restart();
                thread = (await world.pageViewing(pageId)).first.thread!;
              });

              test(
                'then its agent is typed the note on those words, quoted before rule 7.',
                () {
                  expect(
                    watched,
                    'design page note n1 on the words “over the window” in '
                    '#rules > li:nth-of-type(7) “Try it opens that option over '
                    'the window, at the bar\'s stat…” in #d-card · '
                    '“Too strong a word?”',
                  );
                },
              );

              test(
                'then the page\'s thread keeps n1 on those words, at 25 of rule 7.',
                () {
                  expect(
                    [
                      for (final entry in thread)
                        if (entry.kind == PageEntryKind.note)
                          (
                            entry.id,
                            entry.path,
                            entry.words?.text,
                            entry.words?.start,
                          ),
                    ],
                    [
                      (
                        'n1',
                        '#rules > li:nth-of-type(7)',
                        'over the window',
                        25,
                      ),
                    ],
                  );
                },
              );
            },
          );
          test(
            'when you note "Too hard?" on the whole of rule 7, "#rules > li:nth-of-type(7)" in "#d-card", '
            'then its agent\'s line names no words, and n1 keeps none.',
            () async {
              await world.pages.note(
                pageId,
                version: 1,
                path: '#rules > li:nth-of-type(7)',
                element: rule7,
                address: '#d-card',
                text: 'Too hard?',
              );
              final watched = await world.nextWatch(coordinator);
              final thread = (await world.pageViewing(pageId)).first.thread!;

              expect(
                [
                  watched,
                  [
                    for (final entry in thread)
                      if (entry.kind == PageEntryKind.note)
                        (entry.id, entry.words),
                  ],
                ],
                [
                  'design page note n1 on #rules > li:nth-of-type(7) '
                      '“Try it opens that option over the window, at the bar\'s '
                      'stat…” in #d-card · “Too hard?”',
                  [('n1', null)],
                ],
              );
            },
          );

          test(
            'when you note "Which fixes?" on the second "Fixes" in "🔖 Fixes and Fixes", '
            'then the note anchors to that occurrence at UTF-16 offset 13.',
            () async {
              await world.pages.note(
                pageId,
                version: 1,
                path: '#repeated',
                element: '🔖 Fixes and Fixes',
                address: '#d-card',
                text: 'Which fixes?',
                words: QuotedWords(text: 'Fixes', start: 13),
              );
              final thread = (await world.pageViewing(pageId)).first.thread!;

              final note = thread.singleWhere(
                (e) => e.kind == PageEntryKind.note,
              );
              expect((note.words?.text, note.words?.start), ('Fixes', 13));
            },
          );
        },
      );

      group(
        'Given the Markdown page docs/features/threads.md open on "threads" as v1 by its coordinator, its notes at once,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await writeIn(
              repository,
              'docs/features/threads.md',
              threadsMarkdown,
            );
            await world.pages.open(
              coordinator.token,
              file: '$repository/docs/features/threads.md',
              topic: 'threads',
            );
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.pages.setNotes(pageId, PageNotes.atOnce);
          });

          group(
            'when you note "Why from a message?" on the words "from a message", at 16 of its list\'s first item, "main > ul > li:nth-child(1)",',
            () {
              late String watched;
              late List<PageEntry> thread;

              setUpAll(() async {
                await world.pages.note(
                  pageId,
                  version: 1,
                  path: 'main > ul > li:nth-child(1)',
                  element: 'A thread starts from a message.',
                  words: QuotedWords(text: 'from a message', start: 16),
                  text: 'Why from a message?',
                );
                watched = await world.nextWatch(coordinator);
                thread = (await world.pageViewing(pageId)).first.thread!;
              });

              test(
                'then its agent is typed the note on those words, quoted before that item.',
                () {
                  expect(
                    watched,
                    'threads page note n1 on the words “from a message” in '
                    'main > ul > li:nth-child(1) “A thread starts from a '
                    'message.” · “Why from a message?”',
                  );
                },
              );

              test(
                'then the page\'s thread keeps n1 on those words, at 16 of that item.',
                () {
                  expect(
                    [
                      for (final entry in thread)
                        if (entry.kind == PageEntryKind.note)
                          (entry.id, entry.words?.text, entry.words?.start),
                    ],
                    [('n1', 'from a message', 16)],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
