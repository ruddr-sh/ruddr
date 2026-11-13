import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show roleOf;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'agent_card_test.dart' show agentAvatar, openCard, rowsOf;
import 'new_chat_test.dart' show pumpUntilFound;

// A new chat reads left to right: its project, its role, what it runs on
// (picker.md, A new chat; design page 12, new, newopen and newcodex). The
// third chip shows the role's model and effort, else its agent's own, and
// opens the agent's card with Runs on above the rows; the chip goes with
// the first message, and the avatar is the card's door from then on.

/// What the new chat's card reads as [text].
Finder inNewCard(String text) =>
    find.descendant(of: find.byType(NewChatCard), matching: find.text(text));

/// What the new chat's third chip reads.
String chipOf(WidgetTester tester) =>
    tester.widget<HeaderChip>(runsOnChip).label;

/// Starts the app on [backend] with Search open, and opens a new chat from
/// it.
Future<void> openNewChat(WidgetTester tester, FakeBackend backend) async {
  await pumpApp(tester, backend: backend, seeds: () => 'as56');
  await showChat(tester, ChatState.search.id);
  await tapPlus(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Taps what the new chat's card reads as [text], and lets what it changes
/// come.
Future<void> tapInCard(WidgetTester tester, String text) async {
  await tester.tap(inNewCard(text));
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Opens the new chat's role chip, which reads [label], and chooses [role].
Future<void> chooseRole(WidgetTester tester, String label, String role) async {
  await tester.tap(find.widgetWithText(HeaderChip, label));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.tap(
    find.descendant(of: find.byType(MenuPanel), matching: find.text(role)),
  );
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  group(
    "Given a new chat opened from Search, its server's coordinator on Claude running Opus · max, on the desktop,",
    () {
      testWidgets('when it opens, '
          'then its third chip, after its role chip, reads Opus · max.', (
        tester,
      ) async {
        await openNewChat(tester, FakeBackend(chats: ChatState.atRest));

        expect(
          [
            chipOf(tester),
            tester.getRect(runsOnChip).left >
                tester
                    .getRect(find.widgetWithText(HeaderChip, 'Coordinator'))
                    .right,
          ],
          ['Opus · max', true],
        );
      });

      testWidgets('when you open its third chip, '
          'then its card offers Runs on above the rows, Claude chosen.', (
        tester,
      ) async {
        await openNewChat(tester, FakeBackend(chats: ChatState.atRest));

        await openRunsOn(tester);

        final runsOn = tester.widget<Tabs<AgentKind>>(
          find.byType(Tabs<AgentKind>),
        );
        expect(
          [
            runsOn.chosen,
            tester.getRect(inNewCard('Runs on')).bottom <
                tester.getRect(inNewCard('MODEL')).top,
          ],
          [AgentKind.claude, true],
        );
      });

      testWidgets('when you open its third chip, '
          'then its Runs on starts in line with its MODEL.', (tester) async {
        await openNewChat(tester, FakeBackend(chats: ChatState.atRest));

        await openRunsOn(tester);

        expect(
          tester.getRect(inNewCard('Runs on')).left,
          tester.getRect(inNewCard('MODEL')).left,
        );
      });

      testWidgets(
        'when you open its third chip, '
        "then its rows are Claude's models and efforts, Opus and max marked.",
        (tester) async {
          await openNewChat(tester, FakeBackend(chats: ChatState.atRest));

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

      testWidgets('when you open its third chip, '
          "then its foot says they are the role's, from your first message.", (
        tester,
      ) async {
        await openNewChat(tester, FakeBackend(chats: ChatState.atRest));

        await openRunsOn(tester);

        expect(
          inNewCard("The role's: Opus · max. From your first message."),
          findsOneWidget,
        );
      });

      testWidgets('when you open its third chip, '
          'then its card starts growing from the chip.', (tester) async {
        await openNewChat(tester, FakeBackend(chats: ChatState.atRest));

        await tester.tap(runsOnChip);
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
          await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
          await openRunsOn(tester);

          await tapInCard(tester, 'Codex');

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
          await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
          await openRunsOn(tester);
          final card = find.byType(NewChatCard);
          final onClaude = tester.getSize(card).height;

          await tester.tap(inNewCard('Codex'));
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
        await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
        await openRunsOn(tester);

        await tester.tap(inNewCard('Codex'));
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
      });

      testWidgets('when you choose Codex in its card, '
          'then its third chip reads terra · high.', (tester) async {
        await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
        await openRunsOn(tester);

        await tapInCard(tester, 'Codex');

        expect(chipOf(tester), 'terra · high');
      });

      testWidgets(
        'when you choose Codex in its card, '
        "then its foot says the role names no Codex model, so it starts on Codex's own.",
        (tester) async {
          await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
          await openRunsOn(tester);

          await tapInCard(tester, 'Codex');

          expect(
            inNewCard(
              "The role names no Codex model, so it starts on Codex's own. "
              'Each model at its latest only. From your first message.',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you pick Sonnet in its card, '
          'then its third chip reads Sonnet · max.', (tester) async {
        await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
        await openRunsOn(tester);

        await tapInCard(tester, 'Sonnet');

        expect(chipOf(tester), 'Sonnet · max');
      });

      testWidgets('when you pick Sonnet and choose Codex after it, '
          'then its third chip reads terra · high, Codex\'s own.', (
        tester,
      ) async {
        await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
        await openRunsOn(tester);

        await tapInCard(tester, 'Sonnet');
        await tapInCard(tester, 'Codex');

        expect(chipOf(tester), 'terra · high');
      });

      testWidgets(
        'when you pick Sonnet and choose Implementer after it, whose file names no model, '
        "then its third chip reads Opus · high, Claude's own.",
        (tester) async {
          await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
          await openRunsOn(tester);
          await tapInCard(tester, 'Sonnet');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(motionLimit);

          await chooseRole(tester, 'Coordinator', 'Implementer');

          expect(chipOf(tester), 'Opus · high');
        },
      );

      testWidgets(
        'when you pick Sonnet and send its first message, '
        'then its coordinator is started on Sonnet alone, at the effort its role names.',
        (tester) async {
          final backend = FakeBackend(chats: ChatState.atRest);
          await openNewChat(tester, backend);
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
        await openNewChat(tester, backend);

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await tester.pump();

        expect(backend.launchedOn, [(null, null)]);
      });

      testWidgets('when you send its first message, '
          "then its header's avatar opens its agent's card, on Opus · max.", (
        tester,
      ) async {
        await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await pumpUntilFound(tester, agentAvatar);
        await tester.pump(motionLimit);

        await openCard(tester);

        expect([for (final row in rowsOf(tester)) row.chosen], ['Opus', 'max']);
      });

      testWidgets('when you send its first message, '
          'then its third chip goes.', (tester) async {
        await openNewChat(tester, FakeBackend(chats: ChatState.atRest));

        await sendFromComposer(tester, 'Next: the empty state for Search.');
        await pumpUntilFound(tester, agentAvatar);
        await tester.pump(motionLimit);

        expect(
          [runsOnChip.evaluate().length, agentAvatar.evaluate().length],
          [0, 1],
        );
      });
    },
  );

  testWidgets(
    "Given a new chat opened from Search, its server's coordinator on Claude running Opus · max, on the desktop, under reduced motion, "
    'when you open its third chip, '
    'then one frame shows its card whole.',
    (tester) async {
      setReducedMotion(tester);
      await openNewChat(tester, FakeBackend(chats: ChatState.atRest));

      await tester.tap(runsOnChip);
      await tester.pump();
      await tester.pump();

      final card = find.byType(NewChatCard);
      expect(tester.getRect(card).height, tester.getSize(card).height);
    },
  );

  testWidgets(
    "Given a new chat opened from Search, its server's coordinator on Claude running Opus · max, on the desktop, under reduced motion, its card open, "
    'when you choose Codex in its card, '
    'then the next frame shows the card at its height on Codex.',
    (tester) async {
      setReducedMotion(tester);
      await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
      await openRunsOn(tester);
      final card = find.byType(NewChatCard);
      final onClaude = tester.getSize(card).height;

      await tester.tap(inNewCard('Codex'));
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
        "then its third chip reads Opus · high, Claude's own.", (tester) async {
      await openNewChat(tester, backend);

      expect(chipOf(tester), 'Opus · high');
    });

    testWidgets('when you open its third chip, '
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

    testWidgets('when it opens, '
        'then its third chip reads Claude.', (tester) async {
      await openNewChat(tester, backend);

      expect(chipOf(tester), 'Claude');
    });

    testWidgets('when you open its third chip, '
        'then its card holds Runs on alone.', (tester) async {
      await openNewChat(tester, backend);

      await openRunsOn(tester);

      expect(
        [
          find.byType(Tabs<AgentKind>).evaluate().length,
          find.byType(Tabs<String?>).evaluate().length,
        ],
        [1, 0],
      );
    });
  });

  group(
    "Given a new chat whose coordinator's file names opus at max, as the server's roles name it, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: const [
            Role(
              name: Role.coordinator,
              agent: AgentKind.claude,
              model: 'opus',
              effort: 'max',
            ),
          ],
        ),
      );

      testWidgets('when it opens, '
          'then its third chip reads Opus · max, by its name in the list.', (
        tester,
      ) async {
        await openNewChat(tester, backend);

        expect(chipOf(tester), 'Opus · max');
      });

      testWidgets('when you open its third chip, '
          "then its card marks Opus and max, the role's.", (tester) async {
        await openNewChat(tester, backend);

        await openRunsOn(tester);

        expect([for (final row in rowsOf(tester)) row.chosen], ['Opus', 'max']);
      });
    },
  );

  group(
    "Given a new chat in no role, and a server whose lists name no agent's own model or effort, as S85's don't, on the desktop,",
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
          'then its third chip reads Claude.', (tester) async {
        await openNewChat(tester, backend);

        expect(chipOf(tester), 'Claude');
      });

      testWidgets('when you open its third chip, '
          'then its card marks no model and no effort.', (tester) async {
        await openNewChat(tester, backend);

        await openRunsOn(tester);

        expect([for (final row in rowsOf(tester)) row.chosen], [null, null]);
      });

      testWidgets('when you pick Sonnet in its card, '
          'then its third chip reads Sonnet.', (tester) async {
        await openNewChat(tester, backend);
        await openRunsOn(tester);

        await tapInCard(tester, 'Sonnet');

        expect(chipOf(tester), 'Sonnet');
      });

      testWidgets('when you pick high in its card, '
          'then its third chip reads Claude · high.', (tester) async {
        await openNewChat(tester, backend);
        await openRunsOn(tester);

        await tapInCard(tester, 'high');

        expect(chipOf(tester), 'Claude · high');
      });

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
    "Given a new chat whose coordinator's file names sonnet and no effort, as the server's roles name it, and lists that name no agent's own, on the desktop,",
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
                      model: 'sonnet',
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
          'then its third chip reads Sonnet.', (tester) async {
        await openNewChat(tester, backend);

        expect(chipOf(tester), 'Sonnet');
      });

      testWidgets('when you open its third chip, '
          'then its card marks Sonnet and no effort.', (tester) async {
        await openNewChat(tester, backend);

        await openRunsOn(tester);

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['Sonnet', null],
        );
      });

      testWidgets('when you open its third chip, '
          "then its foot names Sonnet as the role's.", (tester) async {
        await openNewChat(tester, backend);

        await openRunsOn(tester);

        expect(
          inNewCard("The role's: Sonnet. From your first message."),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given a new chat whose coordinator's file names max and no model, as the server's roles name it, and lists that name no agent's own, on the desktop,",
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
          'then its third chip reads Claude · max.', (tester) async {
        await openNewChat(tester, backend);

        expect(chipOf(tester), 'Claude · max');
      });

      testWidgets('when you open its third chip, '
          'then its card marks max and no model.', (tester) async {
        await openNewChat(tester, backend);

        await openRunsOn(tester);

        expect([for (final row in rowsOf(tester)) row.chosen], [null, 'max']);
      });

      testWidgets('when you open its third chip, '
          "then its foot names Claude · max as the role's.", (tester) async {
        await openNewChat(tester, backend);

        await openRunsOn(tester);

        expect(
          inNewCard("The role's: Claude · max. From your first message."),
          findsOneWidget,
        );
      });
    },
  );
}
