import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/still_bars.dart';

import '../shell/agent_card_test.dart'
    show
        agentAvatar,
        agentValue,
        inCard,
        openAgents,
        openRoles,
        pick,
        ringOf,
        roleMenu,
        roleValueOf,
        rolesOf,
        rowsOf;
import '../shell/chat_role_test.dart' show yourRoles;
import '../shell/new_chat_roles_test.dart' show HeldRoles;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/picker_fixtures.dart';
import '../shell/new_chat_runs_on_test.dart'
    show chooseRole, inNewCard, tapInCard;
import 'compaction_test.dart' show openOnPhone;

// The agent's card on the phone (design page 12, the phone; design page
// 28, pick; A140): a tap on the app bar's avatar opens a running chat's as
// a sheet, and a new chat's stands in its chat area at the sheet's sizes
// (picker.md, *A new chat*; A262), its rows as tall as a thumb wants.

/// Taps the app bar's avatar, and waits for its sheet to have risen.
Future<void> openSheet(WidgetTester tester) async {
  await tester.tap(agentAvatar);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  group(
    "Given Design pages on the phone at rest, kestrel's coordinator, with your roles coordinator, implementer and reviewer yet to come,",
    () {
      late HeldRoles backend;

      setUp(
        () => backend = HeldRoles(
          chats: [PickerPage.designPages, ...PickerPage.others],
          threads: {PickerPage.designPages.id: PickerPage.thread},
          roleFiles: yourRoles,
        ),
      );

      testWidgets(
        "when the app bar's avatar is tapped, "
        'then its sheet\'s Role row reads Coordinator, above its Agent row (A345).',
        (tester) async {
          await openOnPhone(
            tester,
            backend,
            now: PickerPage.now,
            row: 'Design pages · kestrel',
          );

          await openSheet(tester);

          expect(
            (
              role: roleValueOf(tester),
              above:
                  tester.getRect(inCard(find.text('Role'))).bottom <
                  tester.getRect(inCard(find.text('Agent'))).top,
            ),
            (role: 'Coordinator', above: true),
          );
        },
      );

      testWidgets(
        "when the app bar's avatar is tapped, its role tapped, and the roles come, "
        "then within motion.md's limit they stand in the bars' place, No role, Coordinator checked, Implementer and Reviewer (A345).",
        (tester) async {
          await openOnPhone(
            tester,
            backend,
            now: PickerPage.now,
            row: 'Design pages · kestrel',
          );
          await openSheet(tester);
          await openRoles(tester);

          backend.letThrough();
          await deliver(tester);
          final moved = await settle(tester);

          expect(
            (
              within: moved <= motionLimit,
              items: rolesOf(tester),
              bars: find
                  .descendant(of: roleMenu, matching: find.byType(StillBars))
                  .evaluate()
                  .length,
            ),
            (
              within: true,
              items: 'No role, Coordinator ✓, Implementer, Reviewer',
              bars: 0,
            ),
          );
        },
      );
    },
  );

  group(
    "Given Design pages on the phone at rest, kestrel's coordinator on Claude running Opus · max,",
    () {
      testWidgets(
        "when the app bar's avatar is tapped, "
        "then its card rises as a sheet with Claude's models and efforts, Opus and max marked.",
        (tester) async {
          await openOnPhone(
            tester,
            PickerPage.backend(PickerPage.designPages),
            now: PickerPage.now,
            row: 'Design pages · kestrel',
          );

          await openSheet(tester);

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

      testWidgets(
        "when the app bar's avatar is tapped, "
        'then the sheet says a tap picks from its next turn and becomes your Claude default, other chats keeping theirs (other-agents/p9 C).',
        (tester) async {
          await openOnPhone(
            tester,
            PickerPage.backend(PickerPage.designPages),
            now: PickerPage.now,
            row: 'Design pages · kestrel',
          );

          await openSheet(tester);

          expect(
            inCard(
              find.text(
                'A tap picks from its next turn, and becomes your Claude '
                'default. Other chats keep theirs.',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when the app bar's avatar is tapped, "
        "then its card's rows read Role, Agent, Model and Effort from the top.",
        (tester) async {
          await openOnPhone(
            tester,
            PickerPage.backend(PickerPage.designPages),
            now: PickerPage.now,
            row: 'Design pages · kestrel',
          );

          await openSheet(tester);

          final tops = [
            for (final label in ['Role', 'Agent', 'Model', 'Effort'])
              tester.getRect(inCard(find.text(label))).top,
          ];
          expect(
            tops.indexed.every(
              (each) => each.$1 == 0 || tops[each.$1 - 1] < each.$2,
            ),
            isTrue,
          );
        },
      );

      testWidgets("when the app bar's avatar is tapped and high is tapped, "
          'then the server is asked to run it on Opus · high.', (tester) async {
        final backend = PickerPage.backend(PickerPage.designPages);
        await openOnPhone(
          tester,
          backend,
          now: PickerPage.now,
          row: 'Design pages · kestrel',
        );
        await openSheet(tester);

        await pick(tester, 'high');

        expect(backend.picks, [
          (PickerPage.designPages.id, const RunsOn('Opus', 'high')),
        ]);
      });

      testWidgets("when the app bar's avatar is tapped and high is tapped, "
          'then the sheet stays up, high marked.', (tester) async {
        await openOnPhone(
          tester,
          PickerPage.backend(PickerPage.designPages),
          now: PickerPage.now,
          row: 'Design pages · kestrel',
        );
        await openSheet(tester);

        await pick(tester, 'high');

        expect(rowsOf(tester).last.chosen, 'high');
      });
    },
  );

  testWidgets('Given Design pages on the phone at work on Opus · max, '
      'when high is tapped in its sheet, '
      "then the app bar's avatar wears the ring.", (tester) async {
    await openOnPhone(
      tester,
      PickerPage.backend(PickerPage.working),
      now: PickerPage.now,
      row: 'Design pages · kestrel',
    );
    await openSheet(tester);

    await pick(tester, 'high');

    expect(ringOf(tester), 1);
  });

  testWidgets(
    "Given Home on the phone, its server's coordinator on Claude running Opus · max, "
    'when New chat is chosen, '
    "then its card stands in its chat area, its Agent row above Claude's four models and five efforts.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      await chooseNewChat(tester);
      await settle(tester);

      expect(
        [
          agentValue.evaluate().length,
          for (final row in rowsOf(tester)) row.values.length,
        ],
        [1, 4, 5],
      );
      expect(
        tester.getRect(inNewCard('Agent')).top,
        lessThan(tester.getRect(inNewCard('Model')).top),
      );
    },
  );

  testWidgets(
    "Given Home on the phone, its server's coordinator on Claude running Opus · max, "
    'when New chat is chosen, '
    "then its card's rows read Role, Agent, Model and Effort from the top.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      await chooseNewChat(tester);
      await settle(tester);

      final tops = [
        for (final label in ['Role', 'Agent', 'Model', 'Effort'])
          tester.getRect(inNewCard(label)).top,
      ];
      expect(
        tops.indexed.every(
          (each) => each.$1 == 0 || tops[each.$1 - 1] < each.$2,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    "Given Home on the phone, its server's coordinator on Claude running Opus · max, "
    'when New chat is chosen, '
    "then its card's Agent row is named in line with its Model row.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      await chooseNewChat(tester);
      await settle(tester);

      expect(
        tester.getRect(inNewCard('Agent')).left,
        tester.getRect(inNewCard('Model')).left,
      );
    },
  );

  testWidgets(
    "Given a new chat in no role on the phone, its server's Claude on Opus · high by itself, "
    'when Sonnet is tapped in its card and its first message is sent, '
    'then its agent starts on Sonnet · high, as its card shows it.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await chooseNewChat(tester);
      await settle(tester);

      await tapInCard(tester, 'Sonnet');
      final shown = [for (final row in rowsOf(tester)) row.chosen];
      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await settle(tester);

      expect(
        [shown, backend.launchedOn],
        [
          ['Sonnet', 'high'],
          [('Sonnet', 'high')],
        ],
      );
    },
  );

  testWidgets(
    "Given a new chat chosen as its coordinator on the phone, its server's coordinator on Claude running Opus · max, "
    'when Codex is tapped in its agents, '
    'then midway its card stands between its height on Claude and its height on Codex.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await chooseNewChat(tester);
      await settle(tester);
      await chooseRole(tester, 'Coordinator');
      await settle(tester);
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

  testWidgets(
    'Given Design pages on the phone at rest, in a project named Pebble Synchronization Performance and Compatibility Improvements for Desktop and Mobile, '
    "when the app bar's avatar is tapped, "
    "then its sheet's title keeps its role and project in one line inside the sheet.",
    (tester) async {
      const project =
          'Pebble Synchronization Performance and Compatibility '
          'Improvements for Desktop and Mobile';
      await openOnPhone(
        tester,
        PickerPage.backend(PickerPage.designPages.copyWith(project: project)),
        now: PickerPage.now,
        row: 'Design pages · $project',
      );

      await openSheet(tester);

      final title = find.byType(SheetTitle);
      final role = tester.getRect(
        find.descendant(of: title, matching: find.text('coordinator')),
      );
      final at = tester.getRect(
        find.descendant(of: title, matching: find.text('in $project')),
      );
      final sheet = tester.getRect(find.byType(MenuPanel));
      expect(
        (
          inside: at.right <= sheet.right,
          inLine: (at.center.dy - role.center.dy).abs() < 1,
          after: at.left > role.right,
        ),
        (inside: true, inLine: true, after: true),
      );
    },
  );
}
