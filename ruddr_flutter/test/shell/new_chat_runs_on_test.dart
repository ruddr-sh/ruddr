import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show roleOf;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:flutter/widgets.dart' show Text;
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'agent_card_test.dart'
    show
        agentAvatar,
        agentValue,
        chooseAgent,
        openAgents,
        openCard,
        openRoles,
        roleMenu,
        roleValueOf,
        rowsOf;
import 'new_chat_roles_test.dart' show HeldRoles;
import 'new_chat_test.dart' show pumpUntilFound;

// A new chat's card stands in its chat area from the start (picker.md, *A
// new chat*; design page 70, section 1; A262): its Role row, then its
// Agent row, a dropdown of the agents, then its Model and Effort rows,
// which the role's model and effort mark, else its agent's own, until you
// pick others after it (A345). With the first message the avatar opens
// the agent's own card from then on.

/// What the new chat's card reads as [text].
Finder inNewCard(String text) =>
    find.descendant(of: find.byType(NewChatCard), matching: find.text(text));

/// Starts the app on [backend] with Search open, and opens a new chat from
/// it.
Future<void> openNewChat(WidgetTester tester, FakeBackend backend) async {
  await pumpApp(tester, backend: backend, seeds: () => 'as56');
  await showChat(tester, ChatState.search.id);
  await tapPlus(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Opens a new chat from Search, as [openNewChat] does, and chooses
/// Coordinator from its card's roles, in place of the No role it starts in.
Future<void> openCoordinatorChat(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await openNewChat(tester, backend);
  await chooseRole(tester, 'Coordinator');
}

/// Taps what the new chat's card reads as [text], and lets what it changes
/// come.
Future<void> tapInCard(WidgetTester tester, String text) async {
  await tester.tap(inNewCard(text));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Chooses [role] from the new chat's card's roles.
Future<void> chooseRole(WidgetTester tester, String role) async {
  await openRoles(tester);
  await tester.tap(find.descendant(of: roleMenu, matching: find.text(role)));
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  group(
    "Given a new chat opened from Search as its coordinator, its server's coordinator on Claude running Opus · max, on the desktop,",
    () {
      testWidgets(
        'when it opens, '
        'then its Agent row reads Claude, under its Role row and above its Model and Effort rows.',
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );

          final labels = [
            for (final label in ['Role', 'Agent', 'Model', 'Effort'])
              tester.getRect(inNewCard(label)).top,
          ];
          expect(
            tester
                .widgetList<Text>(
                  find.descendant(of: agentValue, matching: find.byType(Text)),
                )
                .map((text) => text.data),
            ['Claude'],
          );
          expect(
            labels.indexed.every(
              (each) => each.$1 == 0 || labels[each.$1 - 1] < each.$2,
            ),
            isTrue,
          );
        },
      );

      testWidgets('when it opens, '
          'then its rows are named at their start, in line with one another.', (
        tester,
      ) async {
        await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));

        expect({
          for (final label in ['Agent', 'Role', 'Model', 'Effort'])
            tester.getRect(inNewCard(label)).left,
        }, hasLength(1));
      });

      testWidgets(
        'when it opens, '
        "then its rows are Claude's models and efforts, Opus and max marked.",
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );

          expect(
            [
              for (final row in rowsOf(tester)) [row.values, row.chosen],
            ],
            [
              [
                ['Haiku', 'Sonnet', 'Opus', 'Fable'],
                'Opus',
              ],
              [
                ['low', 'medium', 'high', 'xhigh', 'max'],
                'max',
              ],
            ],
          );
        },
      );

      testWidgets('when it opens, '
          "then its foot says they are the role's, from your first message.", (
        tester,
      ) async {
        await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));

        expect(
          inNewCard("The role's: Opus · max. From your first message."),
          findsOneWidget,
        );
      });

      testWidgets(
        'when you choose Codex in its card, '
        "then its rows are Codex's models and efforts, terra and high marked.",
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );

          await chooseAgent(tester, 'Codex');

          expect(
            [
              for (final row in rowsOf(tester)) [row.values, row.chosen],
            ],
            [
              [
                ['luna', 'terra', 'sol', 'astra'],
                'terra',
              ],
              [
                ['low', 'medium', 'high', 'xhigh'],
                'high',
              ],
            ],
          );
        },
      );

      testWidgets(
        'when you choose Codex in its card, '
        'then midway its card stands between its height on Claude and its height on Codex.',
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );
          final card = find.byType(NewChatCard);
          final onClaude = tester.getSize(card).height;
          await openAgents(tester);

          await tester.tap(find.widgetWithText(MenuItem, 'Codex'));
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getSize(card).height;
          await tester.pump(motionLimit);
          final onCodex = tester.getSize(card).height;

          expect(midway, inExclusiveRange(onClaude, onCodex));
        },
      );

      testWidgets('when you choose Codex in its card, '
          "then its card's height stops within motion.md's limit.", (
        tester,
      ) async {
        await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));
        await openAgents(tester);

        await tester.tap(find.widgetWithText(MenuItem, 'Codex'));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
      });

      testWidgets(
        'when you choose Codex in its card, '
        "then its foot says the role sets no Codex model, so it uses Codex's default.",
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );

          await chooseAgent(tester, 'Codex');

          expect(
            inNewCard(
              "This role sets no Codex model, so it uses Codex's default. "
              'Only each model\'s latest version is listed. From your first message.',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you pick Sonnet in its card, '
          'then it marks Sonnet and max.', (tester) async {
        await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));

        await tapInCard(tester, 'Sonnet');

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['Sonnet', 'max'],
        );
      });

      testWidgets('when you pick Sonnet and choose Codex after it, '
          "then it marks terra and high, Codex's own.", (tester) async {
        await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));

        await tapInCard(tester, 'Sonnet');
        await chooseAgent(tester, 'Codex');

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['terra', 'high'],
        );
      });

      testWidgets(
        'when you pick Sonnet and choose Implementer after it, whose file names no model, '
        "then it marks Opus and high, Claude's own.",
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );
          await tapInCard(tester, 'Sonnet');

          await chooseRole(tester, 'Implementer');

          expect(
            [for (final row in rowsOf(tester)) row.chosen],
            ['Opus', 'high'],
          );
        },
      );

      testWidgets(
        'when you pick Sonnet and send its first message, '
        'then its coordinator is started on Sonnet alone, at the effort its role names.',
        (tester) async {
          final backend = FakeBackend(chats: ChatState.atRest);
          await openCoordinatorChat(tester, backend);
          await tapInCard(tester, 'Sonnet');

          await sendFromComposer(tester, 'Next: the empty state for Search.');
          await tester.pump();

          expect(backend.launchedOn, [('Sonnet', null)]);
        },
      );

      testWidgets('when you send its first message with nothing picked, '
          'then its coordinator is started on what its role names.', (
        tester,
      ) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await openCoordinatorChat(tester, backend);

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();

        expect(backend.launchedOn, [(null, null)]);
      });

      testWidgets('when you send its first message, '
          "then its header's avatar opens its agent's card, on Opus · max.", (
        tester,
      ) async {
        await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));
        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await pumpUntilFound(tester, agentAvatar);
        await tester.pump(motionLimit);

        await openCard(tester);

        expect([for (final row in rowsOf(tester)) row.chosen], ['Opus', 'max']);
      });

      testWidgets(
        'when you send its first message, '
        "then its avatar gives way to its agent's, the door to its own card.",
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );

          await sendFromComposer(tester, 'Next: the empty state for Search.');
          await pumpUntilFound(tester, agentAvatar);
          await tester.pump(motionLimit);

          expect(
            [newChatFace.evaluate().length, agentAvatar.evaluate().length],
            [0, 1],
          );
        },
      );
    },
  );

  testWidgets(
    "Given a new chat opened from Search as its coordinator, its server's coordinator on Claude running Opus · max, on the desktop, under reduced motion, "
    'when you choose Codex in its card, '
    'then the next frame shows the card at its height on Codex.',
    (tester) async {
      setReducedMotion(tester);
      await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));
      final card = find.byType(NewChatCard);
      final onClaude = tester.getSize(card).height;
      await openAgents(tester);

      await tester.tap(find.widgetWithText(MenuItem, 'Codex'));
      await tester.pump();
      final next = tester.getSize(card).height;
      await tester.pump(motionLimit);
      final onCodex = tester.getSize(card).height;

      expect([next > onClaude, next], [true, onCodex]);
    },
  );

  group('Given a new chat in no role, on the desktop,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: const [Role(name: 'reviewer', agent: AgentKind.codex)],
      ),
    );

    testWidgets('when it opens, '
        "then its foot says no role: Claude's own.", (tester) async {
      await openNewChat(tester, backend);

      expect(
        inNewCard("No role: uses Claude's default. From your first message."),
        findsOneWidget,
      );
    });
  });

  group(
    "Given a new chat in no role, its server's Claude on Opus · high by itself, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: ChatState.atRest));

      testWidgets(
        'when you pick Sonnet in its card and send its first message, '
        'then its agent starts on Sonnet · high, as its card shows it.',
        (tester) async {
          await openNewChat(tester, backend);
          await tapInCard(tester, 'Sonnet');

          final shown = [for (final row in rowsOf(tester)) row.chosen];
          await sendFromComposer(tester, 'Next: the empty state for Search.');
          await tester.pump();

          expect(
            [shown, backend.launchedOn],
            [
              ['Sonnet', 'high'],
              [('Sonnet', 'high')],
            ],
          );
        },
      );

      testWidgets('when you send its first message with nothing picked, '
          "then its agent starts with neither named, on Claude's own.", (
        tester,
      ) async {
        await openNewChat(tester, backend);

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();

        expect(backend.launchedOn, [(null, null)]);
      });
    },
  );

  testWidgets(
    "Given a new chat chosen as its coordinator, whose coordinator's file names Sonnet and no effort, its server's Claude on Opus · high by itself, on the desktop, "
    'when you send its first message with nothing picked, '
    "then its agent starts on its role's model at high, as its card shows it.",
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        roleFiles: const [
          Role(
            name: Role.coordinator,
            agent: AgentKind.claude,
            model: 'Sonnet',
          ),
        ],
      );
      await openCoordinatorChat(tester, backend);

      final shown = [for (final row in rowsOf(tester)) row.chosen];
      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();

      expect(
        [shown, backend.launchedOn],
        [
          ['Sonnet', 'high'],
          [(null, 'high')],
        ],
      );
    },
  );

  group("Given a new chat, and a server that lists no agent's models yet,", () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(chats: ChatState.atRest)..models = const [],
    );

    testWidgets('when it opens, '
        'then it holds its Agent and Role rows alone.', (tester) async {
      await openNewChat(tester, backend);

      expect(
        [
          for (final label in ['Agent', 'Role', 'Model', 'Effort'])
            inNewCard(label).evaluate().length,
        ],
        [1, 1, 0, 0],
      );
    });
  });

  group(
    "Given a new chat opened from Search, on a server whose roles are yet to come, its coordinator's file running it on Claude, Opus · max, on the desktop,",
    () {
      late HeldRoles backend;

      setUp(
        () => backend = HeldRoles(
          chats: ChatState.atRest,
          roleFiles: const [
            Role(
              name: Role.coordinator,
              agent: AgentKind.claude,
              model: 'Opus',
              effort: 'max',
            ),
          ],
        ),
      );

      testWidgets(
        'when you choose Coordinator, pick Sonnet and low after it, and the roles come, '
        'then its rows still mark Sonnet and low, as Claude, its agent, stays (A345).',
        (tester) async {
          await openNewChat(tester, backend);
          await chooseRole(tester, 'Coordinator');
          await tapInCard(tester, 'Sonnet');
          await tapInCard(tester, 'low');

          backend.letThrough();
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(
            [for (final row in rowsOf(tester)) row.chosen],
            ['Sonnet', 'low'],
          );
        },
      );
    },
  );

  group(
    "Given a new chat opened from Search, on a server whose reviewer's file runs it on Codex, sol · xhigh, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: const [
            Role(
              name: 'reviewer',
              agent: AgentKind.codex,
              model: 'sol',
              effort: 'xhigh',
            ),
          ],
        ),
      );

      testWidgets('when you choose Reviewer from its roles, '
          'then its Agent row reads Codex, and its rows mark sol and xhigh.', (
        tester,
      ) async {
        await openNewChat(tester, backend);

        await chooseRole(tester, 'Reviewer');

        expect(
          [
            tester
                .widgetList<Text>(
                  find.descendant(of: agentValue, matching: find.byType(Text)),
                )
                .map((text) => text.data)
                .toList(),
            [for (final row in rowsOf(tester)) row.chosen],
          ],
          [
            ['Codex'],
            ['sol', 'xhigh'],
          ],
        );
      });

      testWidgets(
        'when you choose Reviewer and pick terra and high after it, '
        'then its Role row still reads Reviewer, and its rows mark terra and high.',
        (tester) async {
          await openNewChat(tester, backend);
          await chooseRole(tester, 'Reviewer');

          await tapInCard(tester, 'terra');
          await tapInCard(tester, 'high');

          expect(
            [
              roleValueOf(tester),
              [for (final row in rowsOf(tester)) row.chosen],
            ],
            [
              'Reviewer',
              ['terra', 'high'],
            ],
          );
        },
      );

      testWidgets(
        'when you choose Reviewer, pick terra and high after it, and send its first message, '
        'then its agent starts as its reviewer on Codex, on terra · high.',
        (tester) async {
          await openNewChat(tester, backend);
          await chooseRole(tester, 'Reviewer');
          await tapInCard(tester, 'terra');
          await tapInCard(tester, 'high');

          await sendFromComposer(tester, 'Review the change.');
          await tester.pump();

          expect(
            [
              [for (final launch in backend.launched) (launch.$1, launch.$5)],
              backend.launchedOn,
            ],
            [
              [(AgentKind.codex, 'reviewer')],
              [('terra', 'high')],
            ],
          );
        },
      );
    },
  );

  group(
    "Given a new chat in no role, and a server that knows no agent's own model or effort, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            FakeBackend(
                chats: ChatState.atRest,
                roleFiles: const [
                  Role(name: 'reviewer', agent: AgentKind.codex),
                ],
              )
              ..models = const [
                AgentModels(
                  agent: AgentKind.claude,
                  models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
                  efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
                ),
              ],
      );

      testWidgets('when it opens, '
          'then it marks no model and no effort.', (tester) async {
        await openNewChat(tester, backend);

        expect([for (final row in rowsOf(tester)) row.chosen], [null, null]);
      });

      testWidgets('when you pick Sonnet in its card, '
          'then it marks Sonnet and no effort.', (tester) async {
        await openNewChat(tester, backend);

        await tapInCard(tester, 'Sonnet');

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['Sonnet', null],
        );
      });

      testWidgets('when you pick high in its card, '
          'then it marks high and no model.', (tester) async {
        await openNewChat(tester, backend);

        await tapInCard(tester, 'high');

        expect([for (final row in rowsOf(tester)) row.chosen], [null, 'high']);
      });

      testWidgets('when you pick Sonnet and send its first message, '
          'then its agent is started on Sonnet alone, at its own effort.', (
        tester,
      ) async {
        await openNewChat(tester, backend);
        await tapInCard(tester, 'Sonnet');

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();

        expect(backend.launchedOn, [('Sonnet', null)]);
      });
    },
  );

  group(
    "Given a new chat chosen as its coordinator, whose coordinator's file names Sonnet and no effort, by its name as the server's roles send it, and lists that name no agent's own, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            FakeBackend(
                chats: ChatState.atRest,
                roleFiles: [
                  roleOf(
                    wire.AgentRole(
                      name: Role.coordinator,
                      agent: wire.AgentKind.claude,
                      model: 'Sonnet',
                    ),
                  ),
                ],
              )
              ..models = const [
                AgentModels(
                  agent: AgentKind.claude,
                  models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
                  efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
                ),
              ],
      );

      testWidgets('when it opens, '
          'then it marks Sonnet and no effort.', (tester) async {
        await openCoordinatorChat(tester, backend);

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['Sonnet', null],
        );
      });

      testWidgets('when it opens, '
          "then its foot names Sonnet as the role's.", (tester) async {
        await openCoordinatorChat(tester, backend);

        expect(
          inNewCard("The role's: Sonnet. From your first message."),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given a new chat chosen as its coordinator, whose coordinator's file names max and no model, as the server's roles name it, and lists that name no agent's own, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            FakeBackend(
                chats: ChatState.atRest,
                roleFiles: [
                  roleOf(
                    wire.AgentRole(
                      name: Role.coordinator,
                      agent: wire.AgentKind.claude,
                      effort: 'max',
                    ),
                  ),
                ],
              )
              ..models = const [
                AgentModels(
                  agent: AgentKind.claude,
                  models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
                  efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
                ),
              ],
      );

      testWidgets('when it opens, '
          'then it marks max and no model.', (tester) async {
        await openCoordinatorChat(tester, backend);

        expect([for (final row in rowsOf(tester)) row.chosen], [null, 'max']);
      });

      testWidgets('when it opens, '
          "then its foot names Claude · max as the role's.", (tester) async {
        await openCoordinatorChat(tester, backend);

        expect(
          inNewCard("The role's: Claude · max. From your first message."),
          findsOneWidget,
        );
      });
    },
  );
}
