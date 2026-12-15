import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';
import '../support/sessions.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// What the inbox's badge counts: options A, the recommendation, and B,
/// its context naming shell/p1.
const badge =
    "# What does the inbox's badge count?\n"
    'Of your 25 unread notifications, one is new and needs your move.\n'
    "Its count follows shell/p1's panel.\n"
    "## A. What's new and needs your move {rec}\n"
    '## B. Every unread notification';

/// Which preview the editor opens, its context and options two lines each.
const preview =
    '# Which preview opens?\n'
    'The editor shows one preview at a time.\n'
    'It opens beside the file.\n'
    '## A. The latest version\n'
    'The one the agent wrote last.\n'
    'It refreshes as the agent writes.\n'
    '## B. The version you saw';

/// The site's question, in another project.
const siteFont =
    '# Which font does the site set its windows in?\n'
    '## A. Inter\n'
    '## B. The system font';

/// Whether the scrollbar shows its track: scroll/p1.
const track =
    '# Does the scrollbar show its track?\n## A. The thumb alone\n## B. Its track too';

/// Where a chat's thread stops as a message comes, naming the scroll in its
/// question: chat/p1.
const stop =
    '# Where does the scroll stop as a message comes?\n'
    '## A. At the foot\n'
    '## B. Where you left it';

/// How wide the scrollbar's thumb is: scroll/p2.
const thumb = "# How wide is the scrollbar's thumb?\n## A. 6 px\n## B. 8 px";

/// How your notes reach the agent: review-page/p1.
const notesReach =
    '# How do your notes reach the agent?\n'
    '## A. As one message\n'
    '## B. Each as it comes';

/// Find (S46; decisions.md, S46's answers; the decisions page's find
/// state): the app's `decisions.search` and `ruddr decision find` find a
/// decision, its case aside, by its code in every topic, a topic's by its
/// name first (L164), or by the first
/// line that holds the text, in its latest version's question, context and
/// options, then in its thread's notes, answers and replies; the app's in
/// one project or all, each with where it matched and that line.
void main() {
  withServerpod(
    'Finding decisions',
    (sessionBuilder, endpoints) {
      group(
        'Given, in the project "app", shell/p1 "Where does the live app\'s window go?"; '
        'shell/p2 "What does the inbox\'s badge count?", its context naming shell/p1, with your note n1 "Count the mentions as well" and its agent\'s reply "Mentions are counted\\nwith the review requests."; '
        'and editor/p1 "Which preview opens?", its B patched from "The version you saw" to "The version you read", with your answer A "Keep it in sync with the file"; '
        'and, in the project "site", shell/p1 "Which font does the site set its windows in?",',
        () {
          late DecisionWorld world;
          late Teammate app;
          late Map<int, String> names;

          /// [found], each as its decision's project and id, where it
          /// matched, its option and its line.
          List<List<Object?>> named(List<DecisionMatch> found) => [
            for (final match in found)
              [names[match.decisionId], match.where, match.option, match.line],
          ];

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            app = await world.coordinatorOf('app');
            final site = await world.coordinatorOf('site');
            await world.decisions.open(
              app.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            await world.decisions.open(
              app.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: badge,
            );
            await world.decisions.open(
              app.token,
              topic: 'editor',
              kind: DecisionKind.one,
              waits: true,
              markdown: preview,
            );
            await world.decisions.open(
              site.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: siteFont,
            );
            final [_, badgeRow, previewRow] = await world.rowsOf(app);
            await world.decisions.note(
              badgeRow.id!,
              version: 1,
              pin: 'B',
              text: 'Count the mentions as well',
            );
            await world.decisions.reply(
              app.token,
              'shell/p2',
              'n1',
              'Mentions are counted\nwith the review requests.',
            );
            await world.decisions.patch(
              app.token,
              'editor/p1',
              'B',
              '## B. The version you read',
            );
            await world.decisions.answer(
              previewRow.id!,
              version: 2,
              options: ['A'],
              note: 'Keep it in sync with the file',
            );
            names = {
              for (final row in await world.rowsOf(app))
                row.id!: 'app ${row.topic}/${row.code}',
              for (final row in await world.rowsOf(site))
                row.id!: 'site ${row.topic}/${row.code}',
            };
          });

          test(
            'when the app finds "window" in "app", '
            'then it finds shell/p1 in its question, which comes before B\'s title.',
            () async {
              final found = await world.decisions.search(
                'window',
                projectId: world.projectOf(app),
              );

              expect(named(found), [
                [
                  'app shell/p1',
                  MatchedIn.question,
                  null,
                  "Where does the live app's window go?",
                ],
              ]);
            },
          );

          test(
            'when the app finds "window" in every project, '
            'then it finds the site\'s shell/p1, then the app\'s, the newest opened first.',
            () async {
              final found = await endpoints.decisions.search(
                asOwner(sessionBuilder),
                'window',
              );

              expect(named(found), [
                [
                  'site shell/p1',
                  MatchedIn.question,
                  null,
                  'Which font does the site set its windows in?',
                ],
                [
                  'app shell/p1',
                  MatchedIn.question,
                  null,
                  "Where does the live app's window go?",
                ],
              ]);
            },
          );

          test(
            'when the app finds "FRAMELESS" in "app", '
            'then it finds shell/p1 in its context, on its line.',
            () async {
              final found = await world.decisions.search(
                'FRAMELESS',
                projectId: world.projectOf(app),
              );

              expect(named(found), [
                [
                  'app shell/p1',
                  MatchedIn.context,
                  null,
                  "It's a frameless WebView2 with its own title bar and size "
                      'presets.',
                ],
              ]);
            },
          );

          test(
            'when the app finds "opens beside" in "app", '
            'then it finds editor/p1 in its context, on the second of its lines.',
            () async {
              final found = await world.decisions.search(
                'opens beside',
                projectId: world.projectOf(app),
              );

              expect(named(found), [
                [
                  'app editor/p1',
                  MatchedIn.context,
                  null,
                  'It opens beside the file.',
                ],
              ]);
            },
          );

          test(
            'when the app finds "every unread" in "app", '
            'then it finds shell/p2 in option B, on its title.',
            () async {
              final found = await world.decisions.search(
                'every unread',
                projectId: world.projectOf(app),
              );

              expect(named(found), [
                [
                  'app shell/p2',
                  MatchedIn.option,
                  'B',
                  'Every unread notification',
                ],
              ]);
            },
          );

          test(
            'when the app finds "refreshes" in "app", '
            'then it finds editor/p1 in option A, on the second line of its text.',
            () async {
              final found = await world.decisions.search(
                'refreshes',
                projectId: world.projectOf(app),
              );

              expect(named(found), [
                [
                  'app editor/p1',
                  MatchedIn.option,
                  'A',
                  'It refreshes as the agent writes.',
                ],
              ]);
            },
          );

          test(
            'when the app finds "you saw" in "app", '
            'then it finds nothing: the latest version of editor/p1 reads "you read".',
            () async {
              final found = await world.decisions.search(
                'you saw',
                projectId: world.projectOf(app),
              );

              expect(named(found), <List<Object?>>[]);
            },
          );

          test(
            'when the app finds "MENTIONS" in "app", '
            'then it finds shell/p2 in your note, which comes before the reply.',
            () async {
              final found = await world.decisions.search(
                'MENTIONS',
                projectId: world.projectOf(app),
              );

              expect(named(found), [
                [
                  'app shell/p2',
                  MatchedIn.note,
                  null,
                  'Count the mentions as well',
                ],
              ]);
            },
          );

          test(
            'when the app finds "review requests" in "app", '
            'then it finds shell/p2 in its agent\'s reply, on the second of its lines.',
            () async {
              final found = await world.decisions.search(
                'review requests',
                projectId: world.projectOf(app),
              );

              expect(named(found), [
                [
                  'app shell/p2',
                  MatchedIn.reply,
                  null,
                  'with the review requests.',
                ],
              ]);
            },
          );

          test(
            'when the app finds "in sync" in "app", '
            'then it finds editor/p1 in your answer, on its note.',
            () async {
              final found = await world.decisions.search(
                'in sync',
                projectId: world.projectOf(app),
              );

              expect(named(found), [
                [
                  'app editor/p1',
                  MatchedIn.answer,
                  null,
                  'Keep it in sync with the file',
                ],
              ]);
            },
          );

          test(
            'when the app finds "P1" in "app", '
            'then it finds every topic\'s p1 by its code alone, with no line, the newest opened first: not shell/p2, whose context names it.',
            () async {
              final found = await world.decisions.search(
                'P1',
                projectId: world.projectOf(app),
              );

              expect(named(found), [
                ['app editor/p1', MatchedIn.code, null, null],
                ['app shell/p1', MatchedIn.code, null, null],
              ]);
            },
          );

          test(
            'when the app finds "shell/p1" in "app", '
            'then it finds shell/p1 alone, by its code, with no line: not shell/p2, whose context names it.',
            () async {
              final found = await world.decisions.search(
                'shell/p1',
                projectId: world.projectOf(app),
              );

              expect(named(found), [
                ['app shell/p1', MatchedIn.code, null, null],
              ]);
            },
          );

          test(
            'when the app finds "parser" in every project, '
            'then it finds nothing.',
            () async {
              final found = await world.decisions.search('parser');

              expect(named(found), <List<Object?>>[]);
            },
          );

          test(
            'when the app finds "  " in every project, '
            'then it is refused as invalid: find needs its text.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.search('  '),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'find needs the text to look for',
                ),
              );
            },
          );

          test(
            'when the coordinator in "app" finds "review requests", '
            'then it prints shell/p2: the CLI\'s find reads the thread too.',
            () async {
              final found = await world.decisions.find(
                app.token,
                'review requests',
              );

              expect(found, 'shell/p2');
            },
          );

          test(
            'when the coordinator in "app" finds "p1", '
            'then it prints editor/p1 and shell/p1 alone, by their code: not shell/p2, whose context names it.',
            () async {
              final found = await world.decisions.find(app.token, 'p1');

              expect(found, 'editor/p1 · shell/p1');
            },
          );

          test(
            'when the coordinator in "app" finds "window", '
            'then it prints its own project\'s shell/p1 alone.',
            () async {
              final found = await world.decisions.find(app.token, 'window');

              expect(found, 'shell/p1');
            },
          );
        },
      );

      group(
        'Given, in the project "ui", scroll/p1 "Does the scrollbar show its track?", '
        'chat/p1 "Where does the scroll stop as a message comes?", '
        'scroll/p2 "How wide is the scrollbar\'s thumb?" '
        'and review-page/p1 "How do your notes reach the agent?", opened in that order,',
        () {
          late DecisionWorld world;
          late Teammate ui;
          late Map<int, String> names;

          /// [found], each as its decision's id, where it matched, its
          /// option and its line.
          List<List<Object?>> named(List<DecisionMatch> found) => [
            for (final match in found)
              [names[match.decisionId], match.where, match.option, match.line],
          ];

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            ui = await world.coordinatorOf('ui');
            for (final (topic, markdown) in [
              ('scroll', track),
              ('chat', stop),
              ('scroll', thumb),
              ('review-page', notesReach),
            ]) {
              await world.decisions.open(
                ui.token,
                topic: topic,
                kind: DecisionKind.one,
                waits: true,
                markdown: markdown,
              );
            }
            names = {
              for (final row in await world.rowsOf(ui))
                row.id!: '${row.topic}/${row.code}',
            };
          });

          test(
            'when the app finds "Scroll" in "ui", '
            "then it finds scroll's decisions first, by their codes with no line, the newest opened first, "
            'then chat/p1, whose question holds it.',
            () async {
              final found = await world.decisions.search(
                'Scroll',
                projectId: world.projectOf(ui),
              );

              expect(named(found), [
                ['scroll/p2', MatchedIn.code, null, null],
                ['scroll/p1', MatchedIn.code, null, null],
                [
                  'chat/p1',
                  MatchedIn.question,
                  null,
                  'Where does the scroll stop as a message comes?',
                ],
              ]);
            },
          );

          test(
            'when the app finds "Review page" in "ui", as the app names review-page, '
            'then it finds review-page/p1 by its code, with no line.',
            () async {
              final found = await world.decisions.search(
                'Review page',
                projectId: world.projectOf(ui),
              );

              expect(named(found), [
                ['review-page/p1', MatchedIn.code, null, null],
              ]);
            },
          );

          test(
            'when the app finds "scroll/p2" in "ui", '
            'then it finds scroll/p2 alone, by its code: not its topic\'s other decisions.',
            () async {
              final found = await world.decisions.search(
                'scroll/p2',
                projectId: world.projectOf(ui),
              );

              expect(named(found), [
                ['scroll/p2', MatchedIn.code, null, null],
              ]);
            },
          );

          test(
            'when the coordinator in "ui" finds "scroll", '
            "then it prints scroll's decisions, then chat/p1.",
            () async {
              final found = await world.decisions.find(ui.token, 'scroll');

              expect(found, 'scroll/p2 · scroll/p1 · chat/p1');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
