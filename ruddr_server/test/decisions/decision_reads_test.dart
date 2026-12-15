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

/// What the inbox's badge counts: options A and B.
const badge =
    "# What does the inbox's badge count?\n"
    'Of your 25 unread notifications, one is new and needs your move.\n'
    "## A. What's new and needs your move {rec}\n"
    '## B. Every unread notification';

/// A check: something for you to do.
const closeRuddr =
    '# Close Ruddr on Windows\n'
    'The new build goes in the moment it closes.';

/// The site's question, in another project.
const siteFont =
    '# Which font does the site set its windows in?\n'
    '## A. Inter\n'
    '## B. The system font';

/// `ruddr decision show`, `list --open` and `find` (decisions.md, The
/// CLI), each in the caller's project, and the app's `decisions.get`.
void main() {
  withServerpod(
    'Reading decisions back',
    (sessionBuilder, endpoints) {
      group(
        'Given, in the project "app", shell/p1 "Where does the live app\'s window go?" waiting, shell/p2 "What does the inbox\'s badge count?" going on with A, and the check round2/c1 "Close Ruddr on Windows"; in "site", shell/p1 "Which font does the site set its windows in?"; and "docs" with none,',
        () {
          late DecisionWorld world;
          late Teammate app;
          late Teammate site;
          late Teammate docs;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            app = await world.coordinatorOf('app');
            site = await world.coordinatorOf('site');
            docs = await world.coordinatorOf('docs');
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
              waits: false,
              goesOnWith: 'A',
              markdown: badge,
            );
            await world.decisions.open(
              app.token,
              topic: 'round2',
              kind: DecisionKind.check,
              waits: false,
              markdown: closeRuddr,
            );
            await world.decisions.open(
              site.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: siteFont,
            );
          });

          test(
            'when the coordinator in "app" lists the open decisions, '
            'then it prints one line each, in the order they were opened: id, state and question.',
            () async {
              final listed = await world.decisions.listOpen(app.token);

              expect(
                listed,
                "shell/p1 · waiting · Where does the live app's window go?\n"
                "shell/p2 · goes on with A · What does the inbox's badge count?\n"
                'round2/c1 · not blocking · Close Ruddr on Windows',
              );
            },
          );

          test(
            'when the coordinator in "docs" lists the open decisions, '
            'then it prints that there are none.',
            () async {
              final listed = await world.decisions.listOpen(docs.token);

              expect(listed, 'no open decisions');
            },
          );

          test(
            'when the coordinator in "app" shows shell/p1, '
            'then it prints its id, its state, whom it waits on and its version, then v1\'s Markdown as sent.',
            () async {
              final shown = await world.decisions.show(app.token, 'shell/p1');

              expect(shown, 'shell/p1 · waiting · on the owner · v1\n$window');
            },
          );

          test(
            'when the coordinator in "app" shows shell/p2 at version 1, '
            'then it prints its id, its state, whom it waits on and its version, then v1\'s Markdown as sent.',
            () async {
              final shown = await world.decisions.show(
                app.token,
                'shell/p2',
                version: 1,
              );

              expect(
                shown,
                'shell/p2 · not blocking, goes on with A · on the owner · v1\n'
                '$badge',
              );
            },
          );

          test(
            'when the coordinator in "site" shows shell/p1, '
            'then it prints its own project\'s.',
            () async {
              final shown = await world.decisions.show(site.token, 'shell/p1');

              expect(
                shown,
                'shell/p1 · waiting · on the owner · v1\n$siteFont',
              );
            },
          );

          test(
            'when the coordinator in "app" shows shell/p1 at version 2, '
            'then it is refused as not found: there is only v1.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.show(app.token, 'shell/p1', version: 2),
              );

              expect(
                refusal,
                agentError(AgentErrorKind.notFound, 'shell/p1 has no v2'),
              );
            },
          );

          test(
            'when the coordinator in "docs" shows shell/p1, '
            'then it is refused as not found in its project.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.show(docs.token, 'shell/p1'),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.notFound,
                  'no decision shell/p1 in your project',
                ),
              );
            },
          );

          test(
            'when the coordinator in "app" shows "shell", '
            'then it is refused as invalid: an id is <topic>/<code>.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.show(app.token, 'shell'),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  '"shell" is no decision\'s id: one is <topic>/<code>, as '
                  'shell/p8',
                ),
              );
            },
          );

          test(
            'when the coordinator in "app" finds "WINDOW", '
            'then it prints its project\'s decisions that hold it, the newest first.',
            () async {
              final found = await world.decisions.find(app.token, 'WINDOW');

              expect(found, 'round2/c1 · shell/p1');
            },
          );

          test(
            'when the coordinator in "app" finds "pop out", in an option\'s text, '
            'then it prints shell/p1.',
            () async {
              final found = await world.decisions.find(app.token, 'pop out');

              expect(found, 'shell/p1');
            },
          );

          test(
            'when the coordinator in "app" finds "every unread", in an option\'s title, '
            'then it prints shell/p2.',
            () async {
              final found = await world.decisions.find(
                app.token,
                'every unread',
              );

              expect(found, 'shell/p2');
            },
          );

          test(
            'when the coordinator in "app" finds "parser", '
            'then it prints that none is found.',
            () async {
              final found = await world.decisions.find(app.token, 'parser');

              expect(found, 'none found');
            },
          );

          test(
            'when the app gets shell/p1 of "app" by its row, '
            'then it has v1\'s blocks: q, ctx, A, the recommendation, and B, and no captures.',
            () async {
              final row = (await world.rowsOf(app)).first;

              final version =
                  (await endpoints.decisions
                          .get(asOwner(sessionBuilder), row.id!, null)
                          .first)
                      .version!;

              expect(
                [
                  version.decisionId,
                  version.version,
                  [
                    for (final block in version.blocks)
                      [block.id, block.title, block.text, block.recommended],
                  ],
                  version.captures,
                ],
                [
                  row.id,
                  1,
                  [
                    [
                      'q',
                      null,
                      "Where does the live app's window go?",
                      false,
                    ],
                    [
                      'ctx',
                      null,
                      "It's a frameless WebView2 with its own title bar and "
                          'size presets.',
                      false,
                    ],
                    [
                      'A',
                      'Docked, with Pop out',
                      'In the side panel, scaled to fit.',
                      true,
                    ],
                    [
                      'B',
                      'Always its own window',
                      'Real size every time, snapped beside the app.',
                      false,
                    ],
                  ],
                  <String>[],
                ],
              );
            },
          );

          test(
            'when the app gets shell/p1 of "app" at version 2, '
            'then it is refused as not found.',
            () async {
              final row = (await world.rowsOf(app)).first;

              final refusal = await failureOf(
                () => endpoints.decisions
                    .get(asOwner(sessionBuilder), row.id!, 2)
                    .first,
              );

              expect(
                refusal,
                agentError(AgentErrorKind.notFound, 'shell/p1 has no v2'),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
