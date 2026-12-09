import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show roleOf;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:flutter/material.dart' show Tooltip;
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
        rowsOf;
import 'compaction_test.dart' show restOn;
import 'new_chat_test.dart' show pumpUntilFound;

// A new chat's avatar opens its card, as a running chat's does (picker.md,
// *A new chat*; design page 28, pick; A140): its Agent row, a dropdown of
// the agents, above its Role, Model and Effort rows, which the role's
// model and effort mark, else its agent's own; resting on the avatar says
// what it will run on. With the first message the avatar opens the
// agent's own card from then on.

/// What the new chat's card reads as [text].
Finder inNewCard(String text) =>
    find.descendant(of: find.byType(NewChatCard), matching: find.text(text));

/// What the tip on the new chat's avatar says while the pointer rests on
/// it; none while it doesn't show.
String? tipOf(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.descendant(of: newChatDoor, matching: find.byType(Tooltip)),
      matching: find.byType(Text),
    ),
  ))
    ?(text.data ?? text.textSpan?.toPlainText()),
].firstOrNull;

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
/// Coordinator from its card's roles, in place of the No role it starts in,
/// closing its card after.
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

/// Opens the new chat's card, chooses [role] from its roles, and closes
/// the card.
Future<void> chooseRole(WidgetTester tester, String role) async {
  await openRunsOn(tester);
  await openRoles(tester);
  await tester.tap(find.descendant(of: roleMenu, matching: find.text(role)));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  group(
    "Given a new chat opened from Search as its coordinator, its server's coordinator on Claude running Opus · max, on the desktop,",
    () {
      testWidgets('when it opens and the pointer rests on its avatar, '
          'then its tip says coordinator · Claude · Opus · max.', (
        tester,
      ) async {
        await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));

        await restOn(tester, newChatDoor);

        expect(tipOf(tester), 'coordinator · Claude · Opus · max');
      });

      testWidgets(
        'when you open its card, '
        'then its Agent row reads Claude, above its Role, Model and Effort rows.',
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );

          await openRunsOn(tester);

          final labels = [
            for (final label in ['Agent', 'Role', 'Model', 'Effort'])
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

      testWidgets('when you open its card, '
          'then its rows are named at their start, in line with one another.', (
        tester,
      ) async {
        await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));

        await openRunsOn(tester);

        expect({
          for (final label in ['Agent', 'Role', 'Model', 'Effort'])
            tester.getRect(inNewCard(label)).left,
        }, hasLength(1));
      });

      testWidgets(
        'when you open its card, '
        "then its rows are Claude's models and efforts, Opus and max marked.",
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );

          await openRunsOn(tester);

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

      testWidgets('when you open its card, '
          "then its foot says they are the role's, from your first message.", (
        tester,
      ) async {
        await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));

        await openRunsOn(tester);

        expect(
          inNewCard("The role's: Opus · max. From your first message."),
          findsOneWidget,
        );
      });

      testWidgets('when you open its card, '
          'then it starts growing from its avatar.', (tester) async {
        await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));

        await tester.tap(newChatDoor);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          grownOf(tester, find.byType(NewChatCard)),
          inExclusiveRange(0, 1),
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
          await openRunsOn(tester);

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
          await openRunsOn(tester);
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
        await openRunsOn(tester);
        await openAgents(tester);

        await tester.tap(find.widgetWithText(MenuItem, 'Codex'));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
      });

      testWidgets(
        'when you choose Codex in its card and the pointer rests on its avatar, '
        'then its tip says coordinator · Codex · terra · high.',
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );
          await openRunsOn(tester);

          await chooseAgent(tester, 'Codex');

          await restOn(tester, newChatDoor);

          expect(tipOf(tester), 'coordinator · Codex · terra · high');
        },
      );

      testWidgets(
        'when you choose Codex in its card, '
        "then its foot says the role names no Codex model, so it starts on Codex's own.",
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );
          await openRunsOn(tester);

          await chooseAgent(tester, 'Codex');

          expect(
            inNewCard(
              "The role names no Codex model, so it starts on Codex's own. "
              'Each model at its latest only. From your first message.',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when you pick Sonnet in its card and the pointer rests on its avatar, '
        'then its tip says coordinator · Claude · Sonnet · max.',
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );
          await openRunsOn(tester);

          await tapInCard(tester, 'Sonnet');

          await restOn(tester, newChatDoor);

          expect(tipOf(tester), 'coordinator · Claude · Sonnet · max');
        },
      );

      testWidgets(
        'when you pick Sonnet and choose Codex after it and the pointer rests on its avatar, '
        "then its tip says coordinator · Codex · terra · high, Codex's own.",
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );
          await openRunsOn(tester);

          await tapInCard(tester, 'Sonnet');
          await chooseAgent(tester, 'Codex');

          await restOn(tester, newChatDoor);

          expect(tipOf(tester), 'coordinator · Codex · terra · high');
        },
      );

      testWidgets(
        'when you pick Sonnet and choose Implementer after it, whose file names no model and the pointer rests on its avatar, '
        "then its tip says implementer · Claude · Opus · high, Claude's own.",
        (tester) async {
          await openCoordinatorChat(
            tester,
            FakeBackend(chats: ChatState.atRest),
          );
          await openRunsOn(tester);
          await tapInCard(tester, 'Sonnet');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(motionLimit);

          await chooseRole(tester, 'Implementer');

          await restOn(tester, newChatDoor);

          expect(tipOf(tester), 'implementer · Claude · Opus · high');
        },
      );

      testWidgets(
        'when you pick Sonnet and send its first message, '
        'then its coordinator is started on Sonnet alone, at the effort its role names.',
        (tester) async {
          final backend = FakeBackend(chats: ChatState.atRest);
          await openCoordinatorChat(tester, backend);
          await openRunsOn(tester);
          await tapInCard(tester, 'Sonnet');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();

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
            [newChatDoor.evaluate().length, agentAvatar.evaluate().length],
            [0, 1],
          );
        },
      );
    },
  );

  testWidgets(
    "Given a new chat opened from Search as its coordinator, its server's coordinator on Claude running Opus · max, on the desktop, under reduced motion, "
    'when you open its card, '
    'then one frame shows it whole.',
    (tester) async {
      setReducedMotion(tester);
      await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));

      await tester.tap(newChatDoor);
      await tester.pump();
      await tester.pump();

      final card = find.byType(NewChatCard);
      expect(tester.getRect(card).height, tester.getSize(card).height);
    },
  );

  testWidgets(
    "Given a new chat opened from Search as its coordinator, its server's coordinator on Claude running Opus · max, on the desktop, under reduced motion, its card open, "
    'when you choose Codex in its card, '
    'then the next frame shows the card at its height on Codex.',
    (tester) async {
      setReducedMotion(tester);
      await openCoordinatorChat(tester, FakeBackend(chats: ChatState.atRest));
      await openRunsOn(tester);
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

    testWidgets('when it opens and the pointer rests on its avatar, '
        "then its tip says Claude · Opus · high, Claude's own.", (
      tester,
    ) async {
      await openNewChat(tester, backend);

      await restOn(tester, newChatDoor);

      expect(tipOf(tester), 'Claude · Opus · high');
    });

    testWidgets('when you open its card, '
        "then its foot says no role: Claude's own.", (tester) async {
      await openNewChat(tester, backend);

      await openRunsOn(tester);

      expect(
        inNewCard("No role: Claude's own. From your first message."),
        findsOneWidget,
      );
    });
  });

  group("Given a new chat, and a server that lists no agent's models yet,", () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(chats: ChatState.atRest)..models = const [],
    );

    testWidgets('when it opens and the pointer rests on its avatar, '
        'then its tip says Claude.', (tester) async {
      await openNewChat(tester, backend);

      await restOn(tester, newChatDoor);

      expect(tipOf(tester), 'Claude');
    });

    testWidgets('when you open its card, '
        'then it holds its Agent and Role rows alone.', (tester) async {
      await openNewChat(tester, backend);

      await openRunsOn(tester);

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

      testWidgets('when it opens and the pointer rests on its avatar, '
          'then its tip says Claude.', (tester) async {
        await openNewChat(tester, backend);

        await restOn(tester, newChatDoor);

        expect(tipOf(tester), 'Claude');
      });

      testWidgets('when you open its card, '
          'then it marks no model and no effort.', (tester) async {
        await openNewChat(tester, backend);

        await openRunsOn(tester);

        expect([for (final row in rowsOf(tester)) row.chosen], [null, null]);
      });

      testWidgets(
        'when you pick Sonnet in its card and the pointer rests on its avatar, '
        'then its tip says Claude · Sonnet.',
        (tester) async {
          await openNewChat(tester, backend);
          await openRunsOn(tester);

          await tapInCard(tester, 'Sonnet');

          await restOn(tester, newChatDoor);

          expect(tipOf(tester), 'Claude · Sonnet');
        },
      );

      testWidgets(
        'when you pick high in its card and the pointer rests on its avatar, '
        'then its tip says Claude · high.',
        (tester) async {
          await openNewChat(tester, backend);
          await openRunsOn(tester);

          await tapInCard(tester, 'high');

          await restOn(tester, newChatDoor);

          expect(tipOf(tester), 'Claude · high');
        },
      );

      testWidgets('when you pick Sonnet and send its first message, '
          'then its agent is started on Sonnet alone, at its own effort.', (
        tester,
      ) async {
        await openNewChat(tester, backend);
        await openRunsOn(tester);
        await tapInCard(tester, 'Sonnet');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();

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

      testWidgets('when it opens and the pointer rests on its avatar, '
          'then its tip says coordinator · Claude · Sonnet.', (tester) async {
        await openCoordinatorChat(tester, backend);

        await restOn(tester, newChatDoor);

        expect(tipOf(tester), 'coordinator · Claude · Sonnet');
      });

      testWidgets('when you open its card, '
          'then it marks Sonnet and no effort.', (tester) async {
        await openCoordinatorChat(tester, backend);

        await openRunsOn(tester);

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['Sonnet', null],
        );
      });

      testWidgets('when you open its card, '
          "then its foot names Sonnet as the role's.", (tester) async {
        await openCoordinatorChat(tester, backend);

        await openRunsOn(tester);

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

      testWidgets('when it opens and the pointer rests on its avatar, '
          'then its tip says coordinator · Claude · max.', (tester) async {
        await openCoordinatorChat(tester, backend);

        await restOn(tester, newChatDoor);

        expect(tipOf(tester), 'coordinator · Claude · max');
      });

      testWidgets('when you open its card, '
          'then it marks max and no model.', (tester) async {
        await openCoordinatorChat(tester, backend);

        await openRunsOn(tester);

        expect([for (final row in rowsOf(tester)) row.chosen], [null, 'max']);
      });

      testWidgets('when you open its card, '
          "then its foot names Claude · max as the role's.", (tester) async {
        await openCoordinatorChat(tester, backend);

        await openRunsOn(tester);

        expect(
          inNewCard("The role's: Claude · max. From your first message."),
          findsOneWidget,
        );
      });
    },
  );
}
