import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart';

import '../shell/agent_card_test.dart'
    show agentAvatar, inCard, pick, ringOf, rowsOf;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/picker_fixtures.dart';
import '../shell/new_chat_runs_on_test.dart' show chooseRole, inNewCard;
import 'compaction_test.dart' show openOnPhone;

// The agent's card on the phone (design page 12, the phone): a tap on the
// app bar's avatar opens it as a sheet, its rows as tall as a thumb wants.

/// Taps the app bar's avatar, and waits for its sheet to have risen.
Future<void> openSheet(WidgetTester tester) async {
  await tester.tap(agentAvatar);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  group(
    "Given Design pages on the phone at rest, herdr's coordinator on Claude running Opus · max,",
    () {
      testWidgets(
        "when the app bar's avatar is tapped, "
        "then its card rises as a sheet with Claude's models and efforts, Opus and max marked.",
        (tester) async {
          await openOnPhone(
            tester,
            PickerPage.backend(PickerPage.designPages),
            now: PickerPage.now,
            row: 'Design pages · herdr',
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
        'then the sheet says a tap picks from its next turn, other chats keeping theirs.',
        (tester) async {
          await openOnPhone(
            tester,
            PickerPage.backend(PickerPage.designPages),
            now: PickerPage.now,
            row: 'Design pages · herdr',
          );

          await openSheet(tester);

          expect(
            inCard(
              find.text(
                'A tap picks from its next turn. Other chats keep theirs.',
              ),
            ),
            findsOneWidget,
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
          row: 'Design pages · herdr',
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
          row: 'Design pages · herdr',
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
      row: 'Design pages · herdr',
    );
    await openSheet(tester);

    await pick(tester, 'high');

    expect(ringOf(tester), 1);
  });

  testWidgets(
    "Given a new chat on the phone, its server's coordinator on Claude running Opus · max, "
    'when its third chip is tapped, '
    "then its card rises as a sheet, Runs on above Claude's models and efforts.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await chooseNewChat(tester);
      await settle(tester);

      await tester.tap(runsOnChip);
      await settle(tester);

      expect(
        [
          find.byType(Tabs<AgentKind>).evaluate().length,
          for (final row in rowsOf(tester)) row.values.length,
        ],
        [1, 4, 5],
      );
    },
  );

  testWidgets(
    "Given a new chat on the phone, its server's coordinator on Claude running Opus · max, "
    'when its third chip is tapped, '
    "then its sheet's Runs on starts in line with its MODEL.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await chooseNewChat(tester);
      await settle(tester);

      await tester.tap(runsOnChip);
      await settle(tester);

      expect(
        tester.getRect(inNewCard('Runs on')).left,
        tester.getRect(inNewCard('MODEL')).left,
      );
    },
  );

  testWidgets(
    "Given a new chat chosen as its coordinator, its sheet risen on the phone, its server's coordinator on Claude running Opus · max, "
    'when Codex is tapped in it, '
    "then midway the sheet's top stands between where it stood on Claude and where it comes to on Codex.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await chooseNewChat(tester);
      await settle(tester);
      await chooseRole(tester, 'No role', 'Coordinator');
      await settle(tester);
      await openRunsOn(tester);
      final card = find.byType(NewChatCard);
      final onClaude = tester.getRect(card).top;

      await tester.tap(inNewCard('Codex'));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getRect(card).top;
      await tester.pump(motionLimit);
      final onCodex = tester.getRect(card).top;

      expect(midway, inExclusiveRange(onCodex, onClaude));
    },
  );
}
