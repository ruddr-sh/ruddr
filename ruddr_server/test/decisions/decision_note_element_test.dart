import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';
import '../support/sessions.dart';

/// Where Try it opens: options A and B.
const tryIt =
    '# Where does Try it open?\n'
    '## A. An overlay with its own instance {rec}\n'
    '## B. In the App tab';

/// A note on a page's question keeps where you clicked (S64): a click
/// inside the question's element on its page notes on the question, with
/// the element clicked, as a page's note keeps it, and the watch prints it
/// as a page's note's line does. A note from the Decisions view, with no
/// element, prints as before. One on words you selected in that element
/// keeps them, and its line quotes them (S409).
void main() {
  withServerpod(
    'A note on a page\'s question keeps the element you clicked',
    (sessionBuilder, endpoints) {
      group(
        'Given design/p1 "Where does Try it open?", a question on the page on "design" at "#d-anew" on "#flags", waited for, its page taking your notes at once,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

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
              '<section id="d" data-states="anew"><p>Drawn</p></section>',
            );
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            await world.pages.setNotes(
              (await world.pageRowsOf(coordinator)).single.id!,
              PageNotes.atOnce,
            );
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: tryIt,
              pageAt: '#d-anew',
              pageOn: '#flags',
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          group(
            'when the app shows it and you note "What opens when clicking here?" on the question at v1, '
            'clicked on "#flags > div:nth-of-type(2)" showing "Flags 2" at "#d-anew" on the page\'s v1,',
            () {
              late List<DecisionViewEvent> events;
              late String watched;
              late DecisionViewEvent after;

              setUp(() async {
                events = await world.viewing(decisionId);
                await world.decisions.note(
                  decisionId,
                  version: 1,
                  pin: 'q',
                  text: 'What opens when clicking here?',
                  path: '#flags > div:nth-of-type(2)',
                  element: 'Flags 2',
                  address: '#d-anew',
                  pageVersion: 1,
                );
                await until(() => events.length > 1);
                watched = await world.nextWatch(coordinator);
                after = (await world.viewing(decisionId)).first;
              });

              test(
                'then the decision\'s stream gets n1 with that element.',
                () {
                  expect(
                    [
                      for (final event in events.skip(1))
                        (
                          event.kind,
                          event.entry?.id,
                          event.entry?.path,
                          event.entry?.element,
                          event.entry?.address,
                          event.entry?.pageVersion,
                        ),
                    ],
                    [
                      (
                        DecisionViewEventKind.entry,
                        'n1',
                        '#flags > div:nth-of-type(2)',
                        'Flags 2',
                        '#d-anew',
                        1,
                      ),
                    ],
                  );
                },
              );

              test(
                'then the decision\'s snapshot keeps that element on n1.',
                () {
                  expect(
                    [
                      for (final entry in after.thread!)
                        (
                          entry.id,
                          entry.path,
                          entry.element,
                          entry.address,
                          entry.pageVersion,
                        ),
                    ],
                    [
                      (
                        'n1',
                        '#flags > div:nth-of-type(2)',
                        'Flags 2',
                        '#d-anew',
                        1,
                      ),
                    ],
                  );
                },
              );

              test(
                'then its agent is given "design/p1 note n1 on the question, at #flags > div:nth-of-type(2) “Flags 2” in #d-anew · “What opens when clicking here?”".',
                () {
                  expect(
                    watched,
                    'design/p1 note n1 on the question, '
                    'at #flags > div:nth-of-type(2) “Flags 2” in #d-anew · '
                    '“What opens when clicking here?”',
                  );
                },
              );
            },
          );

          group(
            'when you note "What opens when clicking here?" on the question at v1 on the words "2", at 6 of "Flags 2", clicked on "#flags > div:nth-of-type(2)" at "#d-anew" on the page\'s v1,',
            () {
              late String watched;
              late DecisionViewEvent after;

              setUp(() async {
                RuddrServices.decisions = world.decisions;
                addTearDown(() => RuddrServices.decisions = null);
                await endpoints.decisions.note(
                  asOwner(sessionBuilder),
                  decisionId,
                  1,
                  'q',
                  'What opens when clicking here?',
                  path: '#flags > div:nth-of-type(2)',
                  element: 'Flags 2',
                  address: '#d-anew',
                  pageVersion: 1,
                  words: QuotedWords(text: '2', start: 6),
                );
                watched = await world.nextWatch(coordinator);
                after = (await world.viewing(decisionId)).first;
              });

              test(
                'then its agent is given "design/p1 note n1 on the question, at the words “2” in #flags > div:nth-of-type(2) “Flags 2” in #d-anew · “What opens when clicking here?”".',
                () {
                  expect(
                    watched,
                    'design/p1 note n1 on the question, '
                    'at the words “2” in #flags > div:nth-of-type(2) “Flags 2” '
                    'in #d-anew · “What opens when clicking here?”',
                  );
                },
              );

              test(
                'then the decision\'s snapshot keeps those words on n1, at 6.',
                () {
                  expect(
                    [
                      for (final entry in after.thread!)
                        (entry.id, entry.words?.text, entry.words?.start),
                    ],
                    [('n1', '2', 6)],
                  );
                },
              );
            },
          );

          test(
            'when you note "Too small" on the question at v1 with no element, '
            'then it is given "design/p1 note n1 on the question · “Too small”".',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'q',
                text: 'Too small',
              );
              final watched = await world.nextWatch(coordinator);

              expect(
                watched,
                'design/p1 note n1 on the question · “Too small”',
              );
            },
          );

          test(
            'when you note "What opens when clicking here?" on the question at v1, '
            'clicked on "#flags > div:nth-of-type(2)" on the page\'s v2, '
            'then it is refused as not found: design has no v2.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.note(
                  decisionId,
                  version: 1,
                  pin: 'q',
                  text: 'What opens when clicking here?',
                  path: '#flags > div:nth-of-type(2)',
                  element: 'Flags 2',
                  pageVersion: 2,
                ),
              );

              expect(
                refusal,
                agentError(AgentErrorKind.notFound, 'design has no v2'),
              );
            },
          );

          test(
            'when you note "What opens when clicking here?" on the question at v1, '
            'clicked on "#flags > div:nth-of-type(2)" with no page\'s version, '
            'then it is refused as invalid: the element needs the page\'s version you saw.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.note(
                  decisionId,
                  version: 1,
                  pin: 'q',
                  text: 'What opens when clicking here?',
                  path: '#flags > div:nth-of-type(2)',
                  element: 'Flags 2',
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'a note\'s element needs the page\'s version you saw',
                ),
              );
            },
          );

          test(
            'when you note "What opens when clicking here?" on the question at v1, '
            'clicked on a blank path on the page\'s v1, '
            'then it is refused as invalid: the element needs its path.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.note(
                  decisionId,
                  version: 1,
                  pin: 'q',
                  text: 'What opens when clicking here?',
                  path: '  ',
                  element: 'Flags 2',
                  pageVersion: 1,
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'a note\'s element needs its path',
                ),
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does Try it open?" in the project "app", waited for, '
        'with no page on "shell",',
        () {
          late DecisionWorld world;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
            );
            final coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: tryIt,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when you note "What opens when clicking here?" on the question at v1, '
            'clicked on "#flags > div:nth-of-type(2)" on the page\'s v1, '
            'then it is refused as not found: there is no page on shell.',
            () async {
              final refusal = await failureOf(
                () => world.decisions.note(
                  decisionId,
                  version: 1,
                  pin: 'q',
                  text: 'What opens when clicking here?',
                  path: '#flags > div:nth-of-type(2)',
                  element: 'Flags 2',
                  pageVersion: 1,
                ),
              );

              expect(
                refusal,
                agentError(AgentErrorKind.notFound, 'no page on shell'),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
