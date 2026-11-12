import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'chat_avatar_test.dart' show avatarOf;

// The chat list's dot for news that needs you, in round 2 of design page 2
// (round2.html, rlist 4 to 7): a decision waiting on you puts it on its
// chat until you open the chat, an answer to a message of yours does too,
// and a mere update, or what goes on without you, has none.

const briefRow = 'Brief · herdr';

/// The card state's chats with Brief as [brief] has it.
List<Chat> chatsWith(Chat brief) => [
  for (final chat in DecisionsPage.chats) chat.id == brief.id ? brief : chat,
];

/// Starts the desktop on [backend] and lets it read the decisions.
Future<void> startOn(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await readDecisions(tester);
}

void main() {
  group('Given P3 waiting on you in Brief, which you never opened,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend(decisions: [DecisionsPage.p3]));

    testWidgets('when the chats show, '
        "then Brief's avatar carries the dot of what needs you.", (
      tester,
    ) async {
      await startOn(tester, backend);

      expect(avatarOf(tester, briefRow).mark, AvatarMark.need);
    });

    testWidgets('when you open Brief, and then Triage, '
        "then Brief's avatar carries no dot.", (tester) async {
      await startOn(tester, backend);

      await showChat(tester, DecisionsPage.brief.id);
      await showChat(tester, ChatState.triage.id);
      await settle(tester);

      expect(avatarOf(tester, briefRow).mark, isNull);
    });

    testWidgets('when you open Brief, '
        'then the server hears you see Brief.', (tester) async {
      await startOn(tester, backend);

      await showChat(tester, DecisionsPage.brief.id);

      expect(backend.seenChats, [DecisionsPage.brief.id]);
    });

    testWidgets('when you open Brief, and then Triage, '
        'then the server hears you saw Brief as it goes, and see Triage.', (
      tester,
    ) async {
      await startOn(tester, backend);

      await showChat(tester, DecisionsPage.brief.id);
      await showChat(tester, ChatState.triage.id);

      expect(backend.seenChats, [
        DecisionsPage.brief.id,
        DecisionsPage.brief.id,
        ChatState.triage.id,
      ]);
    });
  });

  testWidgets(
    'Given P3 waiting on you in Brief since 10:24, Brief seen at 14:00, '
    'when the chats show, '
    "then Brief's avatar carries no dot, as Needs you holds P3.",
    (tester) async {
      final backend = DecisionsPage.backend(decisions: [DecisionsPage.p3])
        ..chats = chatsWith(
          DecisionsPage.brief.copyWith(seenAt: DateTime(2026, 11, 6, 14)),
        );

      await startOn(tester, backend);

      expect(avatarOf(tester, briefRow).mark, isNull);
    },
  );

  group('Given nothing waiting on you in Brief, seen at 14:00,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(decisions: const [])
        ..chats = chatsWith(
          DecisionsPage.brief.copyWith(seenAt: DateTime(2026, 11, 6, 14)),
        ),
    );

    testWidgets('when its agent answers a message of yours at 14:10, '
        "then Brief's avatar carries the dot of what needs you.", (
      tester,
    ) async {
      await startOn(tester, backend);

      backend.chats = chatsWith(
        DecisionsPage.brief.copyWith(
          seenAt: DateTime(2026, 11, 6, 14),
          answeredAt: DateTime(2026, 11, 6, 14, 10),
          latest: 'Yes: three next steps start now.',
          latestAt: DateTime(2026, 11, 6, 14, 10),
        ),
      );
      await deliver(tester);
      await settle(tester);

      expect(avatarOf(tester, briefRow).mark, AvatarMark.need);
    });

    testWidgets('when its agent writes on its own at 14:10, '
        "then Brief's avatar carries no dot.", (tester) async {
      await startOn(tester, backend);

      backend.chats = chatsWith(
        DecisionsPage.brief.copyWith(
          seenAt: DateTime(2026, 11, 6, 14),
          latest: 'PROTOTYPES.md is in, with three next steps.',
          latestAt: DateTime(2026, 11, 6, 14, 10),
        ),
      );
      await deliver(tester);
      await settle(tester);

      expect(avatarOf(tester, briefRow).mark, isNull);
    });
  });

  testWidgets('Given Brief open, nothing waiting on you there, '
      'when its agent opens P3, '
      "then Brief's avatar carries no dot, as you see it.", (tester) async {
    final backend = DecisionsPage.backend(decisions: const []);
    await startOn(tester, backend);
    await showChat(tester, DecisionsPage.brief.id);

    backend.decisions = [DecisionsPage.p3];
    await readDecisions(tester);
    await settle(tester);

    expect(avatarOf(tester, briefRow).mark, isNull);
  });

  testWidgets(
    "Given Observações's sort order and list check going on without you, Observações never opened, "
    'when the chats show, '
    "then Observações's avatar carries no dot.",
    (tester) async {
      final backend = DecisionsPage.backend(
        decisions: [DecisionsPage.sortOrder, DecisionsPage.listCheck],
      );

      await startOn(tester, backend);

      expect(avatarOf(tester, 'Observações · field_notebook').mark, isNull);
    },
  );

  group(
    "Given Search's implementer, a member of Search's team, waiting on your decision P1 since 14:20, its chat never opened,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [
            TeamState.teamOf(ChatState.search, [TeamState.implementer]),
            TeamState.implementer,
            ChatState.triage,
          ],
          decisions: [
            Decision(
              id: const DecisionId(60),
              project: Projects.larch.id,
              topic: 'search',
              code: 'p1',
              chat: TeamState.implementer.id,
              state: DecisionState.waiting,
              kind: DecisionKind.one,
              latestVersion: 1,
              openedAt: DateTime(2026, 11, 6, 14, 20),
            ),
          ],
          decisionViews: {
            const DecisionId(60): const DecisionView(
              version: 1,
              blocks: [
                DecisionBlock(id: 'q', text: 'Which empty state goes in?'),
              ],
            ),
          },
        ),
      );

      testWidgets('when the chats show, '
          "then Search's avatar carries the dot of what needs you.", (
        tester,
      ) async {
        await startOn(tester, backend);

        expect(avatarOf(tester, 'Search · Larch').mark, AvatarMark.need);
      });

      testWidgets("when you open the implementer's chat, and then Triage, "
          "then Search's avatar carries no dot.", (tester) async {
        await startOn(tester, backend);

        await showChat(tester, TeamState.implementer.id);
        await showChat(tester, ChatState.triage.id);
        await settle(tester);

        expect(avatarOf(tester, 'Search · Larch').mark, isNull);
      });
    },
  );
}
