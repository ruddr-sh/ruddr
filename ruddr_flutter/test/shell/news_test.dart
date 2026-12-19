import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'chat_avatar_test.dart' show avatarOf;
import 'team_test.dart' show stoppedReviewer, withMember;

// The chat list's dot for news that needs you, in round 2 of design page 2
// (round2.html, rlist 4 to 7): a decision waiting on you puts it on its
// chat until you open the chat, an answer to a message of yours does too,
// and a mere update, or what goes on without you, has none. While a row
// carries its dot, whatever marks it, its chat's name is bold.

const briefRow = 'Brief · kestrel';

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

/// Starts the phone's Home on [backend] and lets it read the decisions.
Future<void> startPhoneOn(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await readDecisions(tester);
}

/// The list's row of the chat named [name].
Finder chatRowNamed(String name) => find.byWidgetPredicate(
  (widget) => widget is ChatRow && widget.chat.name == name,
);

/// The weight the name on the row of the chat named [name] is drawn at.
FontWeight nameWeightOf(WidgetTester tester, String name) => tester
    .widget<Text>(
      find.descendant(
        of: chatRowNamed(name),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              (widget.textSpan as TextSpan?)?.text?.trim() == name,
        ),
      ),
    )
    .textSpan!
    .style!
    .fontWeight!;

/// Brief as its agent has it once it answered a message of yours at 14:10,
/// you having seen it at 14:00.
final briefAnswered = DecisionsPage.brief.copyWith(
  seenAt: DateTime(2026, 11, 6, 14),
  answeredAt: DateTime(2026, 11, 6, 14, 10),
  latest: 'Yes: three next steps start now.',
  latestAt: DateTime(2026, 11, 6, 14, 10),
);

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

    testWidgets('when the chats show, '
        "then Brief's name is drawn bolder than Triage's, which has no news.", (
      tester,
    ) async {
      await startOn(tester, backend);

      expect(
        nameWeightOf(tester, 'Brief').value,
        greaterThan(nameWeightOf(tester, 'Triage').value),
      );
    });

    testWidgets('when you open Brief, and then Triage, '
        "then Brief's name is drawn lighter than before.", (tester) async {
      await startOn(tester, backend);
      final before = nameWeightOf(tester, 'Brief');

      await showChat(tester, DecisionsPage.brief.id);
      await showChat(tester, ChatState.triage.id);
      await settle(tester);

      expect(nameWeightOf(tester, 'Brief').value, lessThan(before.value));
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

    testWidgets(
      'when you open Brief, and then Triage, '
      'then the server hears Brief shows, that it stopped showing as it goes, and that Triage shows (S520).',
      (tester) async {
        await startOn(tester, backend);

        await showChat(tester, DecisionsPage.brief.id);
        await showChat(tester, ChatState.triage.id);

        expect(backend.seens, [
          (chat: DecisionsPage.brief.id, shows: true),
          (chat: DecisionsPage.brief.id, shows: false),
          (chat: ChatState.triage.id, shows: true),
        ]);
      },
    );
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

    testWidgets('when its agent answers a message of yours at 14:10, '
        "then Brief's name is drawn bolder than before.", (tester) async {
      await startOn(tester, backend);
      final before = nameWeightOf(tester, 'Brief');

      backend.chats = chatsWith(briefAnswered);
      await deliver(tester);
      await settle(tester);

      expect(nameWeightOf(tester, 'Brief').value, greaterThan(before.value));
    });

    testWidgets('when its agent writes on its own at 14:10, '
        "then Brief's name keeps its weight.", (tester) async {
      await startOn(tester, backend);
      final before = nameWeightOf(tester, 'Brief');

      backend.chats = chatsWith(
        DecisionsPage.brief.copyWith(
          seenAt: DateTime(2026, 11, 6, 14),
          latest: 'PROTOTYPES.md is in, with three next steps.',
          latestAt: DateTime(2026, 11, 6, 14, 10),
        ),
      );
      await deliver(tester);
      await settle(tester);

      expect(nameWeightOf(tester, 'Brief'), before);
    });

    testWidgets('when Projects opens on kestrel, '
        'and its agent answers a message of yours at 14:10, '
        "then Brief's name is drawn bolder than before in kestrel's chats.", (
      tester,
    ) async {
      await startOn(tester, backend);
      await showProject(tester, Projects.kestrel.id);
      final before = nameWeightOf(tester, 'Brief');

      backend.chats = chatsWith(briefAnswered);
      await deliver(tester);
      await settle(tester);

      expect(nameWeightOf(tester, 'Brief').value, greaterThan(before.value));
    });

    testWidgets('when the phone shows Home, '
        'and its agent answers a message of yours at 14:10, '
        "then Brief's name is drawn bolder than before.", (tester) async {
      await startPhoneOn(tester, backend);
      final before = nameWeightOf(tester, 'Brief');

      backend.chats = chatsWith(briefAnswered);
      await deliver(tester);
      await settle(tester);

      expect(nameWeightOf(tester, 'Brief').value, greaterThan(before.value));
    });
  });

  testWidgets(
    'Given P3 waiting on you in Brief, which you never opened, on the phone, '
    'when you open Brief from Home and come back, '
    "then Brief's name is drawn lighter than before.",
    (tester) async {
      final backend = DecisionsPage.backend(decisions: [DecisionsPage.p3]);
      await startPhoneOn(tester, backend);
      final before = nameWeightOf(tester, 'Brief');

      await tester.tap(chatRowNamed('Brief'));
      await settle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(ChatScreen),
          matching: findGlyph(Glyphs.back),
        ),
      );
      await settle(tester);

      expect(nameWeightOf(tester, 'Brief').value, lessThan(before.value));
    },
  );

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
    "Given Observações's question and screen check going on without you, Observações never opened, "
    'when the chats show, '
    "then Observações's avatar carries no dot.",
    (tester) async {
      final backend = DecisionsPage.backend(
        decisions: [
          DecisionsPage.observacoesQuestion,
          DecisionsPage.screenCheck,
        ],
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

  testWidgets('Given Retry fix with nothing asked of you, '
      'when its agent asks an Allow?, '
      "then Retry fix's name is drawn bolder than before.", (tester) async {
    final backend = FakeBackend(
      chats: [ChatState.retryFix.copyWith(approvals: const [])],
    );
    await startOn(tester, backend);
    final before = nameWeightOf(tester, 'Retry fix');

    backend.chats = [ChatState.retryFix];
    await deliver(tester);
    await settle(tester);

    expect(nameWeightOf(tester, 'Retry fix').value, greaterThan(before.value));
  });

  testWidgets('Given Retry fix whose agent asks an Allow?, '
      'when it is answered, '
      "then Retry fix's name is drawn lighter than before.", (tester) async {
    final backend = FakeBackend(chats: [ChatState.retryFix]);
    await startOn(tester, backend);
    final before = nameWeightOf(tester, 'Retry fix');

    backend.chats = [ChatState.retryFix.copyWith(approvals: const [])];
    await deliver(tester);
    await settle(tester);

    expect(nameWeightOf(tester, 'Retry fix').value, lessThan(before.value));
  });

  testWidgets('Given Search at rest, '
      'when its agent stops, '
      "then Search's name is drawn bolder than before.", (tester) async {
    final backend = FakeBackend(chats: [ChatState.search]);
    await startOn(tester, backend);
    final before = nameWeightOf(tester, 'Search');

    backend.chats = [ChatState.search.copyWith(state: AgentState.stopped)];
    await deliver(tester);
    await settle(tester);

    expect(nameWeightOf(tester, 'Search').value, greaterThan(before.value));
  });

  testWidgets(
    'Given Search with its reviewer stopped on an error, its stop not yet forwarded to you, '
    'when the stop is forwarded to you, '
    "then Search's name is drawn bolder than before.",
    (tester) async {
      final backend = FakeBackend(
        chats: withMember(TeamState.atRest, stoppedReviewer),
      );
      await startOn(tester, backend);
      final before = nameWeightOf(tester, 'Search');

      backend.chats = withMember(
        TeamState.atRest,
        stoppedReviewer.copyWith(stopForward: ForwardState.notRunning),
      );
      await deliver(tester);
      await settle(tester);

      expect(nameWeightOf(tester, 'Search').value, greaterThan(before.value));
    },
  );

  group(
    "Given Brief seen at 14:00, its machine's last event for you at 13:50, nothing waiting on you,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = DecisionsPage.backend(decisions: const [])
              ..chats = chatsWith(
                DecisionsPage.brief.copyWith(
                  seenAt: DateTime(2026, 11, 6, 14),
                  newsAt: DateTime(2026, 11, 6, 13, 50),
                  forYouAt: DateTime(2026, 11, 6, 13, 50),
                ),
              ),
      );

      testWidgets("when its machine's event for you comes at 14:10, "
          "then Brief's avatar carries the dot of what needs you.", (
        tester,
      ) async {
        await startOn(tester, backend);

        backend.chats = chatsWith(
          DecisionsPage.brief.copyWith(
            seenAt: DateTime(2026, 11, 6, 14),
            newsAt: DateTime(2026, 11, 6, 14, 10),
            forYouAt: DateTime(2026, 11, 6, 14, 10),
          ),
        );
        await deliver(tester);
        await settle(tester);

        expect(avatarOf(tester, briefRow).mark, AvatarMark.need);
      });

      testWidgets(
        'when a message of yours from another device moves its news to 14:10, '
        "then Brief's avatar carries no dot.",
        (tester) async {
          await startOn(tester, backend);

          backend.chats = chatsWith(
            DecisionsPage.brief.copyWith(
              seenAt: DateTime(2026, 11, 6, 14),
              newsAt: DateTime(2026, 11, 6, 14, 10),
              forYouAt: DateTime(2026, 11, 6, 13, 50),
            ),
          );
          await deliver(tester);
          await settle(tester);

          expect(avatarOf(tester, briefRow).mark, isNull);
        },
      );

      testWidgets(
        "when its agent's answer to you at 14:10 comes with no event for you from its machine, "
        "then Brief's avatar carries no dot, the app keeping no reading of its own.",
        (tester) async {
          await startOn(tester, backend);

          backend.chats = chatsWith(
            DecisionsPage.brief.copyWith(
              seenAt: DateTime(2026, 11, 6, 14),
              answeredAt: DateTime(2026, 11, 6, 14, 10),
              forYouAt: DateTime(2026, 11, 6, 13, 50),
            ),
          );
          await deliver(tester);
          await settle(tester);

          expect(avatarOf(tester, briefRow).mark, isNull);
        },
      );
    },
  );

  testWidgets(
    'Given Brief seen at 14:00, its machine telling it at rest, with no event for you yet, '
    "when its agent's answer to you comes at 14:10, "
    "then Brief's avatar carries no dot, the app keeping no reading of its own.",
    (tester) async {
      final backend = DecisionsPage.backend(decisions: const [])
        ..chats = chatsWith(
          DecisionsPage.brief.copyWith(
            seenAt: DateTime(2026, 11, 6, 14),
            machineAtWork: false,
          ),
        );
      await startOn(tester, backend);

      backend.chats = chatsWith(
        DecisionsPage.brief.copyWith(
          seenAt: DateTime(2026, 11, 6, 14),
          machineAtWork: false,
          answeredAt: DateTime(2026, 11, 6, 14, 10),
        ),
      );
      await deliver(tester);
      await settle(tester);

      expect(avatarOf(tester, briefRow).mark, isNull);
    },
  );

  testWidgets(
    "Given Brief seen at 14:00, its machine's event for you at 14:10, "
    'when you open Brief, and then Triage, '
    "then Brief's avatar carries no dot.",
    (tester) async {
      final backend = DecisionsPage.backend(decisions: const [])
        ..chats = chatsWith(
          DecisionsPage.brief.copyWith(
            seenAt: DateTime(2026, 11, 6, 14),
            newsAt: DateTime(2026, 11, 6, 14, 10),
            forYouAt: DateTime(2026, 11, 6, 14, 10),
          ),
        );
      await startOn(tester, backend);

      await showChat(tester, DecisionsPage.brief.id);
      await showChat(tester, ChatState.triage.id);
      await settle(tester);

      expect(avatarOf(tester, briefRow).mark, isNull);
    },
  );

  testWidgets(
    "Given Brief stopped on an error, seen at 14:00, its machine's event for you, its stop, at 14:10, "
    'when you open Brief, and then Triage, '
    "then Brief's avatar carries its stop's dot.",
    (tester) async {
      final backend = DecisionsPage.backend(decisions: const [])
        ..chats = chatsWith(
          DecisionsPage.brief.copyWith(
            state: AgentState.stopped,
            stop: AgentStop.error,
            seenAt: DateTime(2026, 11, 6, 14),
            newsAt: DateTime(2026, 11, 6, 14, 10),
            forYouAt: DateTime(2026, 11, 6, 14, 10),
          ),
        );
      await startOn(tester, backend);

      await showChat(tester, DecisionsPage.brief.id);
      await showChat(tester, ChatState.triage.id);
      await settle(tester);

      expect(avatarOf(tester, briefRow).mark, AvatarMark.stop);
    },
  );
}
