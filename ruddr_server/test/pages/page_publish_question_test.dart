import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart' as app;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt, claudeReply;
import '../chats/support/model_world.dart';
import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../support/sessions.dart';

/// "The model: a dropdown or tabs?": A, recommended, drawn at #a-dropdown,
/// B at #b-tabs, and C, "Not now", with nothing to draw.
const picker =
    '# The model: a dropdown or tabs?\n'
    '## A. A dropdown in every card {rec} {#a-dropdown}\n'
    '## B. Tabs up to five {#b-tabs}\n'
    '## C. Not now';

/// "Which views?": numbered, any of which can be chosen, 1 drawn at
/// #v-tabs and 2 at #v-stack.
const views =
    '# Which views?\n'
    '## 1. Tabs {#v-tabs}\n'
    '## 2. Stack {#v-stack}';

/// Page "picker" as its version [text] draws it, declaring the states its
/// questions name (S254): its section k in the state picker, a in
/// dropdown, b in tabs, and v in tabs and stack.
String pickerPage(String text) =>
    '<section id="k" data-states="picker"><p>$text</p></section>'
    '<section id="a" data-states="dropdown"></section>'
    '<section id="b" data-states="tabs"></section>'
    '<section id="v" data-states="tabs stack"></section>';

/// A page published with its decision (S181; decisions.md, A page is
/// published with its decision): `ruddr page publish --decision` publishes
/// the page's next version and opens its question in one write, so that
/// nothing reads the page as settled between them, or does neither, saying
/// why, a write that fails between them included; and each option names
/// the page's state it's drawn in, its address, which the app decodes off
/// the wire, a question opened alone's too.
void main() {
  withServerpod(
    'A page published with its question',
    (sessionBuilder, endpoints) {
      /// The options of [view]'s version as the app decodes them, its
      /// JSON on the wire read by the app's client: as (id, address).
      List<(String, String?)> addressesIn(DecisionViewEvent view) {
        final decoded = app.DecisionViewEvent.fromJson(
          jsonDecode(jsonEncode(view.toJson())) as Map<String, dynamic>,
        );
        return [
          for (final block in decoded.version!.blocks.skip(2))
            (block.id, block.address),
        ];
      }

      /// What [publish] threw: its refusal's message; null for none.
      Future<String?> refusalOf(Future<String> publish) =>
          publish.then<String?>(
            (_) => null,
            onError: (Object error) => (error as AgentException).message,
          );

      group(
        'Given chat "app" holding page "picker" at v1, with no question on it, its model watched by a device,',
        () {
          late ModelWorld world;
          late Teammate chat;
          late String repository;
          late int pageId;
          late ModelStream stream;

          setUpAll(() async {
            world = await ModelWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            chat = await world.chatWith(
              'app',
              [
                claudePrompt(
                  'p1',
                  'Draw the picker.',
                  DateTime.utc(2026, 11, 24, 9),
                ),
                claudeReply(
                  'r1',
                  'Drawn.',
                  DateTime.utc(2026, 11, 24, 9, 1),
                  tokens: 1000,
                ),
              ],
              last: 'Drawn.',
              repository: repository,
            );
            await writeIn(repository, 'picker/index.html', pickerPage('v1'));
            await world.world.pages.open(
              chat.token,
              file: '$repository/picker/index.html',
              topic: 'picker',
            );
            pageId = (await world.world.pageRowsOf(chat)).single.id!;
            stream = world.watch();
            await stream.modelOf(chat.chatId);
          });

          group(
            'when its agent publishes v2 with "The model: a dropdown or tabs?" at "#k-picker",',
            () {
              late String line;
              late Decision question;
              late List<ChatPageState> told;
              late DecisionViewEvent view;

              setUpAll(() async {
                await writeIn(
                  repository,
                  'picker/index.html',
                  pickerPage('v2'),
                );
                line = await world.world.pages.publish(
                  chat.token,
                  topic: 'picker',
                  decision: picker,
                  pageAt: '#k-picker',
                );
                question = (await world.world.rowsOf(chat)).single;
                List<ChatPageState> pagesOfV2() => [
                  for (final event in stream.after(chat.chatId))
                    if (event.page case final page?
                        when page.page.id == pageId &&
                            page.version?.version == 2)
                      page,
                ];
                await stream.until(
                  (_) => pagesOfV2().isNotEmpty,
                  what: 'picker at v2 told',
                );
                told = pagesOfV2();
                view = (await world.world.viewing(question.id!)).first;
              });

              test('then it prints v2, with p1 opened.', () {
                expect(line, 'picker · v2 · opened p1');
              });

              test(
                'then each state of v2 its model told holds p1, from the first.',
                () {
                  expect(
                    [for (final page in told) page.questions],
                    [
                      for (final _ in told) [question.id],
                    ],
                  );
                },
              );

              test('then p1 waits for you, pinned at "#k-picker".', () {
                expect(
                  (question.code, question.state, question.pageAt),
                  ('p1', DecisionState.waiting, '#k-picker'),
                );
              });

              test(
                'then the app decodes its options at their states off the wire, and C, with nothing to draw, at none.',
                () {
                  expect(addressesIn(view), [
                    ('A', '#a-dropdown'),
                    ('B', '#b-tabs'),
                    ('C', null),
                  ]);
                },
              );
            },
          );
        },
      );

      group('Given chat "app" holding page "picker" at v1, with no question,', () {
        late DecisionWorld world;
        late Teammate chat;
        late String repository;

        /// The page's latest version and how many questions the project
        /// has: what a refused publish leaves.
        Future<(int, int)> standing() async => (
          (await world.pageRowsOf(chat)).single.latestVersion,
          (await world.rowsOf(chat)).length,
        );

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          repository = await gitRepository(name: 'app');
          chat = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'picker/index.html', pickerPage('v1'));
          await world.pages.open(
            chat.token,
            file: '$repository/picker/index.html',
            topic: 'picker',
          );
          await writeIn(repository, 'picker/index.html', pickerPage('v2'));
        });

        test(
          'when its agent publishes v2 with a question whose options run A then C, '
          'then it is refused, saying why, and the page stays at v1 with no question.',
          () async {
            final refusal = await refusalOf(
              world.pages.publish(
                chat.token,
                topic: 'picker',
                decision: '# The model?\n## A. A dropdown\n## C. Tabs',
                pageAt: '#k-picker',
              ),
            );

            expect(
              (refusal, await standing()),
              (
                'option "C" where "B" goes: options are lettered A, B, C… in '
                    'order, or numbered with --several',
                (1, 0),
              ),
            );
          },
        );

        test(
          'when its agent publishes v2 with "The model: a dropdown or tabs?" and no pin, '
          'then it is refused, as a page\'s question is pinned, and the page stays at v1 with no question.',
          () async {
            final refusal = await refusalOf(
              world.pages.publish(
                chat.token,
                topic: 'picker',
                decision: picker,
              ),
            );

            expect(
              (refusal, await standing()),
              (
                'a page\'s question is pinned to the state that draws it: give '
                    '--at, --on or --from',
                (1, 0),
              ),
            );
          },
        );

        test(
          'when its agent publishes v2 with "The model: a dropdown or tabs?" from n9, no note of the page\'s, '
          'then it is refused, naming n9, and the page stays at v1 with no question.',
          () async {
            final refusal = await refusalOf(
              world.pages.publish(
                chat.token,
                topic: 'picker',
                decision: picker,
                fromNote: 'n9',
              ),
            );

            expect(
              (refusal, await standing()),
              (
                'picker has no note n9',
                (1, 0),
              ),
            );
          },
        );

        test(
          'and its thread can\'t be written, '
          'when its agent publishes v2 with "The model: a dropdown or tabs?" at "#k-picker", '
          'then the publish fails, and the page stays at v1 with no question, stored or standing.',
          () async {
            final pageId = (await world.pageRowsOf(chat)).single.id!;
            await Directory(
              '${world.pageFolderOf(chat, 'picker')}/thread.jsonl.part',
            ).create();

            final failure = await world.pages
                .publish(
                  chat.token,
                  topic: 'picker',
                  decision: picker,
                  pageAt: '#k-picker',
                )
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              (
                failure is FileSystemException,
                await standing(),
                (await world.pages.standing(pageId))!.questions.length,
              ),
              (true, (1, 0), 0),
            );
          },
        );

        test(
          'when its agent opens "The model: a dropdown or tabs?" alone at "#k-picker", '
          'then the app decodes its options at their states off the wire, and C at none.',
          () async {
            await world.decisions.open(
              chat.token,
              topic: 'picker',
              kind: DecisionKind.one,
              waits: true,
              markdown: picker,
              pageAt: '#k-picker',
            );
            final question = (await world.rowsOf(chat)).single;
            final view = (await world.viewing(question.id!)).first;

            expect(addressesIn(view), [
              ('A', '#a-dropdown'),
              ('B', '#b-tabs'),
              ('C', null),
            ]);
          },
        );

        test(
          'when its agent publishes v2 over the pages endpoint with "Which views?", of several choices, on "#model", '
          'then it prints v2 with p1 opened, which waits for you, of several choices, on "#model".',
          () async {
            final line = await endpoints.pages.publishWithDecision(
              asAgent(sessionBuilder),
              chat.token,
              'picker',
              const [],
              views,
              several: true,
              pageOn: '#model',
            );
            final question = (await world.rowsOf(chat)).single;

            expect(
              (line, question.state, question.kind, question.pageOn),
              (
                'picker · v2 · opened p1',
                DecisionState.waiting,
                DecisionKind.several,
                '#model',
              ),
            );
          },
        );
      });

      group('Given chat "app", holding no page and no question,', () {
        late DecisionWorld world;
        late Teammate chat;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          chat = await world.coordinatorOf('app');
        });

        test(
          'when its agent opens "Which view?" on its own, its option A headed "Tabs {rec} {#tabs}", '
          'then the app decodes A titled "Tabs", recommended, at #tabs.',
          () async {
            await world.decisions.open(
              chat.token,
              topic: 'picker',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which view?\n## A. Tabs {rec} {#tabs}\n## B. Stack',
            );
            final question = (await world.rowsOf(chat)).single;
            final view = (await world.viewing(question.id!)).first;
            final decoded = app.DecisionViewEvent.fromJson(
              jsonDecode(jsonEncode(view.toJson())) as Map<String, dynamic>,
            );

            expect(
              [
                for (final block in decoded.version!.blocks.skip(2))
                  (block.title, block.recommended, block.address),
              ],
              [('Tabs', true, '#tabs'), ('Stack', false, null)],
            );
          },
        );

        test(
          'when its agent opens "Which view?" on its own, its option A headed "Tabs {#tabs} {#list}", '
          'then it is refused, as an option names one state, and no question opens.',
          () async {
            final refusal = await world.decisions
                .open(
                  chat.token,
                  topic: 'picker',
                  kind: DecisionKind.one,
                  waits: true,
                  markdown: '# Which view?\n## A. Tabs {#tabs} {#list}',
                )
                .then<String?>(
                  (_) => null,
                  onError: (Object error) => (error as AgentException).message,
                );

            expect(
              (refusal, (await world.rowsOf(chat)).length),
              (
                'option "A" names 2 states, #tabs and #list: an option names '
                    'the one it\'s drawn in, as {#a-optb}',
                0,
              ),
            );
          },
        );
      });

      group(
        'Given chat "app"\'s page "picker" published at v2 with "The model: a dropdown or tabs?" at "#k-picker",',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late Decision question;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final repository = await gitRepository(name: 'app');
            chat = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'picker/index.html', pickerPage('v1'));
            await world.pages.open(
              chat.token,
              file: '$repository/picker/index.html',
              topic: 'picker',
            );
            await writeIn(repository, 'picker/index.html', pickerPage('v2'));
            await world.pages.publish(
              chat.token,
              topic: 'picker',
              decision: picker,
              pageAt: '#k-picker',
            );
            question = (await world.rowsOf(chat)).single;
          });

          test(
            'when its agent patches B to name #b-list, '
            'then the app decodes B at #b-list, A still at #a-dropdown.',
            () async {
              await world.decisions.patch(
                chat.token,
                'picker/p1',
                'B',
                '## B. Tabs up to five {#b-list}',
              );
              final view = (await world.viewing(question.id!)).first;

              expect(addressesIn(view), [
                ('A', '#a-dropdown'),
                ('B', '#b-list'),
                ('C', null),
              ]);
            },
          );

          test(
            'when its agent patches B to name both #b-list and #b-grid, '
            'then it is refused, as an option names one state, and p1 stays at v1.',
            () async {
              final refusal = await world.decisions
                  .patch(
                    chat.token,
                    'picker/p1',
                    'B',
                    '## B. Tabs up to five {#b-list} {#b-grid}',
                  )
                  .then<String?>(
                    (_) => null,
                    onError: (Object error) =>
                        (error as AgentException).message,
                  );

              expect(
                (refusal, (await world.rowsOf(chat)).single.latestVersion),
                (
                  'option "B" names 2 states, #b-list and #b-grid: an option '
                      'names the one it\'s drawn in, as {#a-optb}',
                  1,
                ),
              );
            },
          );

          test(
            'when the server starts again, '
            'then the app decodes its options at their states off the wire, and C at none.',
            () async {
              await world.restart();
              final view = (await world.viewing(question.id!)).first;

              expect(addressesIn(view), [
                ('A', '#a-dropdown'),
                ('B', '#b-tabs'),
                ('C', null),
              ]);
            },
          );
        },
      );

      group(
        'Given chat "app" holding page "picker" at v1, with your note n1 "Draw both views.",',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late String repository;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            chat = await world.coordinatorInRepository(repository);
            await writeIn(repository, 'picker/index.html', pickerPage('v1'));
            await world.pages.open(
              chat.token,
              file: '$repository/picker/index.html',
              topic: 'picker',
            );
            await world.pages.note(
              (await world.pageRowsOf(chat)).single.id!,
              version: 1,
              path: '#views',
              element: 'Views',
              text: 'Draw both views.',
            );
          });

          group(
            'when its agent publishes v2 with "Which views?", of several choices, from n1 alone,',
            () {
              late String line;
              late Decision question;
              late DecisionViewEvent view;

              setUpAll(() async {
                await writeIn(
                  repository,
                  'picker/index.html',
                  pickerPage('v2'),
                );
                line = await world.pages.publish(
                  chat.token,
                  topic: 'picker',
                  decision: views,
                  several: true,
                  fromNote: 'n1',
                );
                question = (await world.rowsOf(chat)).single;
                view = (await world.viewing(question.id!)).first;
              });

              test('then it prints v2, with p1 opened.', () {
                expect(line, 'picker · v2 · opened p1');
              });

              test(
                'then p1 waits for you, of several choices, from n1 and pinned to nothing else.',
                () {
                  expect(
                    (
                      question.state,
                      question.kind,
                      question.fromNote,
                      question.pageAt,
                      question.pageOn,
                    ),
                    (
                      DecisionState.waiting,
                      DecisionKind.several,
                      'n1',
                      null,
                      null,
                    ),
                  );
                },
              );

              test(
                'then the app decodes its options 1 and 2 at their states off the wire.',
                () {
                  expect(addressesIn(view), [
                    ('1', '#v-tabs'),
                    ('2', '#v-stack'),
                  ]);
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
