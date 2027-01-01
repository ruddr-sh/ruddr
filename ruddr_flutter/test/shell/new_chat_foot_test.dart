import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart' show RunsOnFoot;

import '../support/app.dart' show newChatCard;
import '../support/motion.dart';
import '../support/new_chat_card.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import 'agent_card_test.dart' show chooseAgent;
import 'new_chat_runs_on_test.dart'
    show chooseRole, inNewCard, openNewChat, tapInCard;

// What stands under the rows of a new chat's card (picker.md, *A new chat*;
// A820; the owner, 2026-12-31: "remove the last line that re states the role,
// model and effort that are clearly selected"): nothing on the desktop nor the
// phone, and Start alone in Ask an agent's sheet; but on Grok, whose start keeps
// the model or the effort it names as your default, that it becomes yours
// (other-agents/p9 C).

/// Opens Ask an agent's New chat from PR #5602's row on the desktop.
Future<void> _askOnDesktop(WidgetTester tester) async {
  await startOnHarbor(tester, NewChatOn.onAll(HarborAsk.backend()));
  await askFromRow(tester, 5602);
  await clickInSheet(tester, 'New chat');
}

/// Opens Ask an agent's New chat from PR #5602's row on the phone.
Future<void> _askOnPhone(WidgetTester tester) async {
  await startOnHarborPhone(tester, NewChatOn.onAll(HarborAsk.backend()));
  await pressRowLong(tester, 5602);
  await tapInRowMenu(tester, 'Ask an agent');
  await clickInSheet(tester, 'New chat');
}

void main() {
  late FakeBackend backend;

  setUp(() => backend = NewChatOn.backend());

  group('Given a new chat on the desktop,', () {
    testWidgets('when it opens in no role, '
        'then nothing stands under its rows (A820).', (tester) async {
      await openNewChat(tester, backend);

      expect(underRows(tester), '');
    });

    testWidgets('when keeper is chosen, whose file names Opus · max, '
        'then nothing stands under its rows (A820).', (tester) async {
      await openNewChat(tester, backend);

      await chooseRole(tester, 'Keeper');

      expect(underRows(tester), '');
    });

    testWidgets('when deckhand is chosen, whose file names no model, '
        'then nothing stands under its rows (A820).', (tester) async {
      await openNewChat(tester, backend);

      await chooseRole(tester, 'Deckhand');

      expect(underRows(tester), '');
    });

    testWidgets('when Sonnet is picked, '
        'then nothing stands under its rows (A820).', (tester) async {
      await openNewChat(tester, backend);

      await tapInCard(tester, 'Sonnet');

      expect(underRows(tester), '');
    });

    testWidgets('when Grok is chosen, '
        'then nothing stands under its rows, as its start names no model.', (
      tester,
    ) async {
      await openNewChat(tester, backend);

      await chooseAgent(tester, 'Grok');

      expect(underRows(tester), '');
    });

    testWidgets('when lookout is chosen, whose file names Grok and no model, '
        'then nothing stands under its rows, as its start names no model.', (
      tester,
    ) async {
      await openNewChat(tester, backend);

      await chooseRole(tester, 'Lookout');

      expect(underRows(tester), '');
    });

    testWidgets('when Grok is chosen and Grok 4.6 picked, '
        'then it says it becomes your Grok default (other-agents/p9 C).', (
      tester,
    ) async {
      await openNewChat(tester, backend);

      await chooseAgent(tester, 'Grok');
      await tapInCard(tester, 'Grok 4.6');

      expect(underRows(tester), 'Becomes your Grok default.');
    });

    testWidgets('when pilot is chosen, whose file names Grok 4.7 · high, '
        'then it says it becomes your Grok default (other-agents/p9 C).', (
      tester,
    ) async {
      await openNewChat(tester, backend);

      await chooseRole(tester, 'Pilot');

      expect(underRows(tester), 'Becomes your Grok default.');
    });

    testWidgets(
      'when Grok is chosen and Grok 4.6 picked, '
      'then the line over what it says runs from one side of the card to the other.',
      (tester) async {
        await openNewChat(tester, backend);

        await chooseAgent(tester, 'Grok');
        await tapInCard(tester, 'Grok 4.6');

        final card = tester.getRect(newChatCard);
        final foot = tester.getRect(find.byType(RunsOnFoot));
        // Nearer each edge than the rows' words are.
        final words = tester.getRect(inNewCard('Role')).left - card.left;
        expect(
          (
            left: foot.left - card.left < words,
            right: card.right - foot.right < words,
          ),
          (left: true, right: true),
        );
      },
    );

    testWidgets('when Grok is chosen and Grok 4.6 picked, '
        'then what it says opens in under its rows, a step each frame.', (
      tester,
    ) async {
      await openNewChat(tester, backend);
      await chooseAgent(tester, 'Grok');
      await tester.tap(find.text('Grok 4.6'));
      await tester.pump();

      final heights = await eachFrame(
        tester,
        motionLimit,
        () => tester.getSize(newChatCard).height,
      );

      expect(heights, stepsEachFrameTo(heights.last));
      expect(heights.last, greaterThan(heights.first));
    });
  });

  group('Given a new chat on the phone,', () {
    testWidgets('when it opens in no role, '
        'then nothing stands under its rows (A820).', (tester) async {
      await openNewChatOnPhone(tester, backend);

      expect(underRows(tester), '');
    });

    testWidgets('when keeper is chosen, whose file names Opus · max, '
        'then nothing stands under its rows (A820).', (tester) async {
      await openNewChatOnPhone(tester, backend);

      await chooseRole(tester, 'Keeper');

      expect(underRows(tester), '');
    });

    testWidgets('when deckhand is chosen, whose file names no model, '
        'then nothing stands under its rows (A820).', (tester) async {
      await openNewChatOnPhone(tester, backend);

      await chooseRole(tester, 'Deckhand');

      expect(underRows(tester), '');
    });

    testWidgets('when Sonnet is picked, '
        'then nothing stands under its rows (A820).', (tester) async {
      await openNewChatOnPhone(tester, backend);

      await tapInCard(tester, 'Sonnet');

      expect(underRows(tester), '');
    });

    testWidgets('when Grok is chosen, '
        'then nothing stands under its rows, as its start names no model.', (
      tester,
    ) async {
      await openNewChatOnPhone(tester, backend);

      await chooseAgent(tester, 'Grok');

      expect(underRows(tester), '');
    });

    testWidgets('when Grok is chosen and Grok 4.6 picked, '
        'then it says it becomes your Grok default (other-agents/p9 C).', (
      tester,
    ) async {
      await openNewChatOnPhone(tester, backend);

      await chooseAgent(tester, 'Grok');
      await tapInCard(tester, 'Grok 4.6');

      expect(underRows(tester), 'Becomes your Grok default.');
    });

    testWidgets('when pilot is chosen, whose file names Grok 4.7 · high, '
        'then it says it becomes your Grok default (other-agents/p9 C).', (
      tester,
    ) async {
      await openNewChatOnPhone(tester, backend);

      await chooseRole(tester, 'Pilot');

      expect(underRows(tester), 'Becomes your Grok default.');
    });
  });

  group("Given Ask an agent's New chat open on the desktop,", () {
    testWidgets('when no role is chosen, '
        'then Start chat stands alone under its rows (A820).', (tester) async {
      await _askOnDesktop(tester);

      expect(underRows(tester), 'Start chat');
    });

    testWidgets('when keeper is chosen, whose file names Opus · max, '
        'then Start keeper stands alone under its rows (A820).', (
      tester,
    ) async {
      await _askOnDesktop(tester);

      await pickRoleInAsk(tester, 'Keeper');

      expect(underRows(tester), 'Start keeper');
    });

    testWidgets('when deckhand is chosen, whose file names no model, '
        'then Start deckhand stands alone under its rows (A820).', (
      tester,
    ) async {
      await _askOnDesktop(tester);

      await pickRoleInAsk(tester, 'Deckhand');

      expect(underRows(tester), 'Start deckhand');
    });

    testWidgets('when Sonnet is picked, '
        'then Start chat stands alone under its rows (A820).', (tester) async {
      await _askOnDesktop(tester);

      await tapInCard(tester, 'Sonnet');

      expect(underRows(tester), 'Start chat');
    });

    testWidgets('when Grok is chosen, '
        'then Start chat stands alone under its rows.', (tester) async {
      await _askOnDesktop(tester);

      await chooseAgent(tester, 'Grok');

      expect(underRows(tester), 'Start chat');
    });

    testWidgets('when Grok is chosen and Grok 4.6 picked, '
        'then it says before Start chat that it becomes your Grok default.', (
      tester,
    ) async {
      await _askOnDesktop(tester);

      await chooseAgent(tester, 'Grok');
      await tapInCard(tester, 'Grok 4.6');

      expect(underRows(tester), 'Becomes your Grok default. | Start chat');
    });

    testWidgets('when pilot is chosen, whose file names Grok 4.7 · high, '
        'then it says before Start pilot that it becomes your Grok default.', (
      tester,
    ) async {
      await _askOnDesktop(tester);

      await pickRoleInAsk(tester, 'Pilot');

      expect(underRows(tester), 'Becomes your Grok default. | Start pilot');
    });

    testWidgets('when Grok is chosen and Grok 4.6 picked, '
        "then Start chat stays where it stood, at the foot's end.", (
      tester,
    ) async {
      await _askOnDesktop(tester);
      await chooseAgent(tester, 'Grok');
      final start = inAskSheet(find.text('Start chat'));
      final stood = tester.getRect(start);

      await tapInCard(tester, 'Grok 4.6');

      expect(tester.getRect(start), stood);
    });
  });

  group("Given Ask an agent's New chat open on the phone,", () {
    testWidgets('when no role is chosen, '
        'then Start chat stands alone under its rows (A820).', (tester) async {
      await _askOnPhone(tester);

      expect(underRows(tester), 'Start chat');
    });

    testWidgets('when keeper is chosen, whose file names Opus · max, '
        'then Start keeper stands alone under its rows (A820).', (
      tester,
    ) async {
      await _askOnPhone(tester);

      await pickRoleInAsk(tester, 'Keeper');

      expect(underRows(tester), 'Start keeper');
    });

    testWidgets('when Sonnet is picked, '
        'then Start chat stands alone under its rows (A820).', (tester) async {
      await _askOnPhone(tester);

      await tapInCard(tester, 'Sonnet');

      expect(underRows(tester), 'Start chat');
    });

    testWidgets('when Grok is chosen and Grok 4.6 picked, '
        'then it says before Start chat that it becomes your Grok default.', (
      tester,
    ) async {
      await _askOnPhone(tester);

      await chooseAgent(tester, 'Grok');
      await tapInCard(tester, 'Grok 4.6');

      expect(underRows(tester), 'Becomes your Grok default. | Start chat');
    });

    testWidgets('when pilot is chosen, whose file names Grok 4.7 · high, '
        'then it says before Start pilot that it becomes your Grok default.', (
      tester,
    ) async {
      await _askOnPhone(tester);

      await pickRoleInAsk(tester, 'Pilot');

      expect(underRows(tester), 'Becomes your Grok default. | Start pilot');
    });
  });
}
