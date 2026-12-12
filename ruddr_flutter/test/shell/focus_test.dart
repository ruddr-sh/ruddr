import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/attention.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart' show NeedCard;
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/rail.dart' show LensTabs;
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/calls.dart' show containerOf;
import '../support/captures.dart';
import '../support/chat_filter.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';

/// The shell page's chats: Retry fix asking to push, Design pages working,
/// and Triage working too, the rest at rest.
final _working = [
  for (final chat in ChatState.chats)
    chat.id == ChatState.triage.id
        ? chat.copyWith(state: AgentState.working)
        : chat,
];

/// [_working]'s chats with P8 waiting on Design pages, and Observações'
/// two checks going on without you.
FakeBackend _focusBackend() => ObservacoesWaits.backend(
  chats: _working,
  decisions: [
    DecisionsPage.p8,
    DecisionsPage.screenCheck,
    DecisionsPage.releaseCheck,
  ],
);

/// The shell page's chats at rest, but Triage with [triage]'s news and
/// seeing, from the agent's machine.
FakeBackend _triageBackend(Chat triage) => ObservacoesWaits.backend(
  chats: [
    for (final chat in ChatState.atRest) chat.id == triage.id ? triage : chat,
  ],
  decisions: const [],
);

/// Triage at rest, a message for you at 14:20 since you saw it at 14:00.
final _triageWithNews = ChatState.triage.copyWith(
  machineAtWork: false,
  forYouAt: DateTime(2026, 11, 6, 14, 20),
  seenAt: DateTime(2026, 11, 6, 14),
);

/// The chat screen on top on the phone, the one shown.
ChatScreen _shownScreen(WidgetTester tester) =>
    tester.widgetList<ChatScreen>(find.byType(ChatScreen)).last;

/// [pinned], asked in its page's topic, but not pinned on the page.
Decision _unpinned(Decision pinned) => Decision(
  id: pinned.id,
  project: pinned.project,
  topic: pinned.topic,
  code: pinned.code,
  chat: pinned.chat,
  state: pinned.state,
  kind: pinned.kind,
  latestVersion: pinned.latestVersion,
  openedAt: pinned.openedAt,
);

/// What the window holds of [provider] now.
T _read<T>(WidgetTester tester, ProviderListenable<T> provider) =>
    ProviderScope.containerOf(
      tester.element(find.byType(RuddrApp)),
    ).read(provider);

void main() {
  group('Given Observações with two questions waiting on you, P2 from 14:10 and P3 from 14:12, '
      'and two checks its agent goes on without,', () {
    testWidgets('when the desktop lists All, '
        'then Observações stands on one row, gold 2 then ring 2.', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: ObservacoesWaits.backend(),
        clock: drawingClock(),
      );
      await readDecisions(tester);

      expect(
        (
          rows: chatRowOf('Observações').evaluate().length,
          counts: countsOn(tester, 'Observações'),
        ),
        (rows: 1, counts: 'gold 2, ring 2'),
      );
    });

    testWidgets('when the desktop lists Focus, '
        'then Observações stands on one row, gold 2 then ring 2.', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: ObservacoesWaits.backend(),
        clock: drawingClock(),
      );
      await readDecisions(tester);

      await lookThrough(tester, 'Focus');

      expect(
        (
          rows: chatRowOf('Observações').evaluate().length,
          counts: countsOn(tester, 'Observações'),
        ),
        (rows: 1, counts: 'gold 2, ring 2'),
      );
    });

    testWidgets('when the desktop lists All, '
        'then its row reads its latest message, at its news time.', (
      tester,
    ) async {
      await pumpApp(
        tester,
        backend: ObservacoesWaits.backend(),
        clock: drawingClock(),
      );
      await readDecisions(tester);

      expect(rowReads(tester, 'Observações'), (
        line: 'Waiting for your answer.',
        time: '14:07',
      ));
    });

    testWidgets(
      'when the desktop lists Focus, '
      'then its row reads its latest message with how long its newest question, P3, has waited.',
      (tester) async {
        await pumpApp(
          tester,
          backend: ObservacoesWaits.backend(),
          clock: drawingClock(),
        );
        await readDecisions(tester);

        await lookThrough(tester, 'Focus');

        expect(rowReads(tester, 'Observações'), (
          line: 'Waiting for your answer.',
          time: '19 min',
        ));
      },
    );

    testWidgets('when its row is tapped, '
        'then its chat opens alone, no question beside it.', (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: ObservacoesWaits.backend(),
        clock: drawingClock(),
      );
      await readDecisions(tester);

      await tester.tap(chatRowOf('Observações'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (
          chat: _read(tester, openChatIdProvider),
          beside: _read(tester, sidePanelProvider).decisionShown,
        ),
        (chat: ChatState.observacoes.id, beside: null),
      );
    });

    testWidgets('when the pointer rests on its row, '
        "then its card lists Needs you's questions, "
        "then Not blocking's checks, each the newest first.", (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: ObservacoesWaits.backend(),
        clock: drawingClock(),
      );
      await readDecisions(tester);

      await restOnRow(tester, 'Observações');

      expect(cardLines(tester), [
        'Observações',
        '2 need you · 2 not blocking',
        'NEEDS YOU',
        ObservacoesWaits.p3Question,
        '19 min',
        'observacoes/p3 · several',
        ObservacoesWaits.p2Question,
        '21 min',
        'observacoes/p2',
        'NOT BLOCKING',
        'Release Observações screen',
        '23 min',
        'observacoes/c2 · a check',
        'Observações screen',
        '25 min',
        'observacoes/c1 · a check',
      ]);
    });

    testWidgets("when the phone's Home lists Focus, "
        'then Observações stands on one row, gold 2 then ring 2.', (
      tester,
    ) async {
      await showHome(tester, ObservacoesWaits.backend());

      await lookThrough(tester, 'Focus');

      expect(
        (
          rows: chatRowOf('Observações').evaluate().length,
          counts: countsOn(tester, 'Observações'),
        ),
        (rows: 1, counts: 'gold 2, ring 2'),
      );
    });

    testWidgets(
      "when its row is tapped on the phone's Home, "
      'then its chat shows on its thread, its doors row counting its two questions and two checks under its head.',
      (tester) async {
        await showHome(tester, ObservacoesWaits.backend());

        await tester.tap(chatRowOf('Observações'));
        await settle(tester);

        expect(
          (
            screen: _shownScreen(tester).chat.id,
            doors: [
              for (final door in tester.widgetList<ChatDoor>(
                find.descendant(
                  of: find.byType(DoorsRow),
                  matching: find.byType(ChatDoor),
                ),
              ))
                '${door.kind.label} ${door.waiting}',
            ].join(', '),
          ),
          (screen: ChatState.observacoes.id, doors: 'Decisions 4'),
        );
      },
    );
  });

  testWidgets(
    "Given Observações with two questions waiting on you, left with its Decisions list beside it, and Triage open, "
    "when Observações's row is tapped, "
    'then its chat opens with its Decisions list beside it, as you left it.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: ObservacoesWaits.backend(),
        clock: drawingClock(),
      );
      await readDecisions(tester);
      await showChat(tester, ChatState.observacoes.id);
      containerOf(tester)
          .read(sidePanelProvider.notifier)
          .door(ChatState.observacoes.id, PanelKind.decisions);
      await settle(tester);
      await showChat(tester, ChatState.triage.id);

      await tester.tap(chatRowOf('Observações'));
      await settle(tester);

      expect(
        (
          chat: _read(tester, openChatIdProvider),
          list: _read(tester, sidePanelProvider).decisionsShown,
          beside: _read(tester, sidePanelProvider).decisionShown,
        ),
        (
          chat: ChatState.observacoes.id,
          list: ChatState.observacoes.id,
          beside: null,
        ),
      );
    },
  );

  testWidgets(
    "Given Retry fix waiting on an Allow? and nothing else, on the phone, "
    "when its row is tapped on Home, "
    "then its chat shows on its thread with the Allow?'s card at its foot, in view.",
    (tester) async {
      await showHome(
        tester,
        FakeBackend(chats: ChatState.atRest, projects: Projects.all),
      );

      await tester.tap(chatRowOf('Retry fix'));
      await settle(tester);

      final card = find.descendant(
        of: find.byType(AttentionPiece),
        matching: find.text('git push origin fix/sync-retry'),
      );
      expect(
        (
          screen: _shownScreen(tester).chat.id,
          cards: card.evaluate().length,
          inView:
              tester.getRect(card).bottom <=
              tester.getRect(find.byType(ChatScreen).last).bottom,
        ),
        (screen: ChatState.retryFix.id, cards: 1, inView: true),
      );
    },
  );

  testWidgets(
    'Given Retry fix asking to push since 14:00, and its question waiting on you since 14:25, '
    'when the desktop lists Focus, '
    "then its row names what it asks to run, the question's wait, the newest, its time.",
    (tester) async {
      final question = Decision(
        id: const DecisionId(70),
        project: Projects.pebbleSync.id,
        topic: 'retry',
        code: 'p1',
        chat: ChatState.retryFix.id,
        state: DecisionState.waiting,
        kind: DecisionKind.one,
        latestVersion: 1,
        openedAt: DateTime(2026, 11, 6, 14, 25),
      );
      final retryFix = ChatState.retryFix.copyWith(
        approvals: [
          Approval(
            id: 'push',
            summary: 'git push origin fix/sync-retry',
            requestedAt: DateTime(2026, 11, 6, 14),
            tool: 'Bash',
          ),
        ],
      );
      await pumpApp(
        tester,
        backend: ObservacoesWaits.backend(
          chats: [
            for (final chat in ChatState.atRest)
              chat.id == retryFix.id ? retryFix : chat,
          ],
          decisions: [question],
        ),
        clock: drawingClock(),
      );
      await readDecisions(tester);

      await lookThrough(tester, 'Focus');

      expect(rowReads(tester, 'Retry fix'), (
        line: 'Allow? · git push origin fix/sync-retry',
        time: '6 min',
      ));
    },
  );

  testWidgets(
    'Given Retry fix asking to run flutter test since 14:20, and to push since 14:25, '
    'when the desktop lists All, '
    "then its row names the push, the newest of what it asks to run.",
    (tester) async {
      final retryFix = ChatState.retryFix.copyWith(
        approvals: [
          Approval(
            id: 'tests',
            summary: 'flutter test',
            requestedAt: DateTime(2026, 11, 6, 14, 20),
            tool: 'Bash',
          ),
          Approval(
            id: 'push',
            summary: 'git push origin fix/sync-retry',
            requestedAt: DateTime(2026, 11, 6, 14, 25),
            tool: 'Bash',
          ),
        ],
      );
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            for (final chat in ChatState.atRest)
              chat.id == retryFix.id ? retryFix : chat,
          ],
        ),
        clock: drawingClock(),
      );

      expect(
        rowReads(tester, 'Retry fix').line,
        'Allow? · git push origin fix/sync-retry',
      );
    },
  );

  group('Given Retry fix asking to push, Design pages working with P8 waiting, Observações with two checks not blocking, '
      'and Triage working,', () {
    testWidgets(
      'when the desktop lists Focus, '
      'then it lists Needs you, Not blocking, then Working and new, Design pages staying under Needs you as it works.',
      (tester) async {
        await pumpApp(tester, backend: _focusBackend(), clock: drawingClock());
        await readDecisions(tester);

        await lookThrough(tester, 'Focus');

        expect(focusLines(tester), [
          'Needs you',
          'Retry fix',
          'Design pages',
          'Not blocking',
          'Observações',
          'Working and new',
          'Triage',
        ]);
      },
    );

    testWidgets('when the desktop lists Focus, '
        'then Observações reads its latest message, '
        'and how long the newest of its checks has waited.', (tester) async {
      await pumpApp(tester, backend: _focusBackend(), clock: drawingClock());
      await readDecisions(tester);

      await lookThrough(tester, 'Focus');

      expect(rowReads(tester, 'Observações'), (
        line: 'Waiting for your answer.',
        time: '23 min',
      ));
    });

    testWidgets('when the desktop lists All, '
        "then Retry fix's row names what it asks to run.", (tester) async {
      await pumpApp(tester, backend: _focusBackend(), clock: drawingClock());
      await readDecisions(tester);

      expect(
        rowReads(tester, 'Retry fix').line,
        'Allow? · git push origin fix/sync-retry',
      );
    });

    testWidgets('when the desktop shows Chats, '
        'then its lenses read All and Focus, with no count.', (tester) async {
      await pumpApp(tester, backend: _focusBackend(), clock: drawingClock());
      await readDecisions(tester);

      expect(lensWords(tester), ['All', 'Focus']);
    });

    testWidgets("when the phone's Home shows Chats, "
        'then its lenses read All and Focus, with no count.', (tester) async {
      await showHome(tester, _focusBackend());

      expect(lensWords(tester), ['All', 'Focus']);
    });

    testWidgets(
      "when the phone's Home lists Focus, "
      "then its rows read their chats' own lines, Retry fix's Allow?, Design pages' and Observações' latest messages.",
      (tester) async {
        await showHome(tester, _focusBackend());

        await lookThrough(tester, 'Focus');

        expect(
          (
            retryFix: rowReads(tester, 'Retry fix').line,
            designPages: rowReads(tester, 'Design pages').line,
            observacoes: rowReads(tester, 'Observações').line,
          ),
          (
            retryFix: 'Allow? · git push origin fix/sync-retry',
            designPages: 'Drawing the Projects view.',
            observacoes: 'Waiting for your answer.',
          ),
        );
      },
    );

    testWidgets("when the phone's Home lists Focus, "
        'then it lists the same parts, in the same order.', (tester) async {
      await showHome(tester, _focusBackend());

      await lookThrough(tester, 'Focus');

      expect(focusLines(tester), [
        'Needs you',
        'Retry fix',
        'Design pages',
        'Not blocking',
        'Observações',
        'Working and new',
        'Triage',
      ]);
    });
  });

  group(
    'Given Triage at rest with a message you have not seen, under Focus,',
    () {
      late FakeBackend backend;

      setUp(() => backend = _triageBackend(_triageWithNews));

      testWidgets('when the server says you saw it, '
          'then Focus no longer lists it.', (tester) async {
        await pumpApp(tester, backend: backend, clock: drawingClock());
        await readDecisions(tester);
        await lookThrough(tester, 'Focus');

        backend.chats = [
          for (final chat in backend.chats)
            chat.id == _triageWithNews.id
                ? chat.copyWith(seenAt: DateTime(2026, 11, 6, 14, 30))
                : chat,
        ];
        await letRowsGlide(tester);

        expect(focusLines(tester), ['Needs you', 'Retry fix']);
      });

      testWidgets('when you open it, '
          'then its row keeps its place under Working and new.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend, clock: drawingClock());
        await readDecisions(tester);
        await lookThrough(tester, 'Focus');

        await tester.tap(chatRowOf('Triage'));
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(
          (
            seen: backend.seenChats.contains(_triageWithNews.id),
            list: focusLines(tester).join(', '),
          ),
          (seen: true, list: 'Needs you, Retry fix, Working and new, Triage'),
        );
      });

      testWidgets('when you open it, then open Retry fix, '
          'then Triage leaves Focus.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend, clock: drawingClock());
        await readDecisions(tester);
        await lookThrough(tester, 'Focus');

        await tester.tap(chatRowOf('Triage'));
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.tap(chatRowOf('Retry fix'));
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(focusLines(tester), ['Needs you', 'Retry fix']);
      });
    },
  );

  group(
    "Given P9 and P10 waiting on the decisions page, beside P8, in Design pages' chat,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p10, PagesPage.p9],
        );
      });

      testWidgets(
        'when the desktop lists All, '
        "then Design pages' row counts each of the page's questions, gold 3.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          expect(countsOn(tester, 'Design pages'), 'gold 3');
        },
      );

      testWidgets(
        "when the pointer rests on Design pages' row, "
        "then its card stands the page's two questions under the page's line.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await restOnRow(tester, 'Design pages');

          expect(cardLines(tester), [
            'Design pages',
            '3 need you',
            'NEEDS YOU',
            DecisionsPage.p8Question,
            'now',
            'shell/p8',
            'Decisions page',
            '2 questions',
            'Open page',
            PagesPage.p9Question,
            '4 min',
            'decisions-page/p9',
            PagesPage.p10Question,
            '3 min',
            'decisions-page/p10',
          ]);
        },
      );

      testWidgets("when the pointer rests on Design pages' row, "
          "then the card's page line reads the page's name whole.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());

        await restOnRow(tester, 'Design pages');

        expect(
          tester
              .renderObject<RenderParagraph>(
                find.descendant(
                  of: find.byType(NeedCard),
                  matching: find.text('Decisions page'),
                ),
              )
              .didExceedMaxLines,
          isFalse,
        );
      });
    },
  );

  group(
    "Given P9 on the decisions page, and P11 asked in the page's topic but not pinned on it,",
    () {
      late FakeBackend backend;

      setUp(() {
        final p11 = Decision(
          id: const DecisionId(211),
          project: PagesPage.page.project,
          topic: PagesPage.page.topic,
          code: 'p11',
          chat: PagesPage.chat.id,
          state: DecisionState.waiting,
          kind: DecisionKind.one,
          latestVersion: 1,
          openedAt: DateTime(2026, 11, 6, 14, 22),
        );
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9, p11],
        )..tellView(p11.id, PagesPage.p10View);
      });

      testWidgets(
        'when the desktop lists All, '
        "then Design pages' row counts P9 and P11, which the page holds, each, beside P8.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          expect(countsOn(tester, 'Design pages'), 'gold 3');
        },
      );
    },
  );

  testWidgets('Given Observações with P2 waiting since before you last saw it, '
      'when the desktop lists All, '
      'then its row counts it on gold, with no dot.', (tester) async {
    await pumpApp(
      tester,
      backend: ObservacoesWaits.backend(
        chats: [
          for (final chat in ChatState.atRest)
            chat.id == ChatState.observacoes.id
                ? chat.copyWith(
                    machineAtWork: false,
                    forYouAt: DateTime(2026, 11, 6, 14, 10),
                    seenAt: DateTime(2026, 11, 6, 14, 20),
                  )
                : chat,
        ],
        decisions: [ObservacoesWaits.p2],
      ),
      clock: drawingClock(),
    );
    await readDecisions(tester);

    expect(
      (
        counts: countsOn(tester, 'Observações'),
        dot: dotOn(tester, 'Observações'),
      ),
      (counts: 'gold 1', dot: null),
    );
  });

  testWidgets(
    'Given Observações with P2 waiting, and news for you since you last saw it, '
    'when the desktop lists All, '
    'then its row counts P2 on gold, and carries the dot.',
    (tester) async {
      await pumpApp(
        tester,
        backend: ObservacoesWaits.backend(
          chats: [
            for (final chat in ChatState.atRest)
              chat.id == ChatState.observacoes.id
                  ? chat.copyWith(
                      machineAtWork: false,
                      forYouAt: DateTime(2026, 11, 6, 14, 25),
                      seenAt: DateTime(2026, 11, 6, 14, 20),
                    )
                  : chat,
          ],
          decisions: [ObservacoesWaits.p2],
        ),
        clock: drawingClock(),
      );
      await readDecisions(tester);

      expect(
        (
          counts: countsOn(tester, 'Observações'),
          dot: dotOn(tester, 'Observações'),
        ),
        (counts: 'gold 1', dot: AvatarMark.need),
      );
    },
  );

  group('Given Home archived,', () {
    late FakeBackend backend;

    setUp(() {
      backend = ObservacoesWaits.backend(
        chats: [
          for (final chat in ChatState.atRest)
            chat.id == ChatState.home.id
                ? chat.copyWith(archivedAt: DateTime(2026, 11, 6, 9))
                : chat,
        ],
      );
    });

    testWidgets('when the desktop lists All, '
        "then Archived stands at the list's foot.", (tester) async {
      await pumpApp(tester, backend: backend, clock: drawingClock());
      await readDecisions(tester);

      expect(find.byType(ArchivedFoot), findsOneWidget);
    });

    testWidgets('when the desktop lists Focus, '
        'then Archived is not there.', (tester) async {
      await pumpApp(tester, backend: backend, clock: drawingClock());
      await readDecisions(tester);

      await lookThrough(tester, 'Focus');

      expect(find.byType(ArchivedFoot), findsNothing);
    });

    testWidgets("when the phone's Home lists Focus, "
        'then Archived is not there.', (tester) async {
      await showHome(tester, backend);

      await lookThrough(tester, 'Focus');

      expect(find.byType(ArchivedFoot), findsNothing);
    });
  });

  group('Given Focus chosen in a window,', () {
    late KeptRailChoices kept;

    setUp(() => kept = KeptRailChoices());

    testWidgets('when the window starts again, '
        'then Chats shows Focus.', (tester) async {
      await showDesktopKept(tester, _focusBackend(), kept);
      await lookThrough(tester, 'Focus');
      await tester.pumpWidget(const SizedBox());

      await showDesktopKept(tester, _focusBackend(), kept);
      await readDecisions(tester);

      expect(focusLines(tester).first, 'Needs you');
    });
  });

  testWidgets(
    "Given Triage resting with news you haven't seen since 14:15, and Design pages working with news you saw at 14:23, "
    'when the desktop lists Focus, '
    'then Working and new lists Design pages first, its news the newer.',
    (tester) async {
      final older = DateTime(2026, 11, 6, 14, 15);
      final newer = DateTime(2026, 11, 6, 14, 23);
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            ChatState.triage.copyWith(
              machineAtWork: false,
              newsAt: older,
              forYouAt: older,
              seenAt: older.subtract(const Duration(minutes: 1)),
            ),
            ChatState.designPages.copyWith(
              machineAtWork: true,
              newsAt: newer,
              seenAt: newer,
            ),
          ],
          projects: Projects.all,
        ),
      );

      await lookThrough(tester, 'Focus');

      expect(focusLines(tester), ['Working and new', 'Design pages', 'Triage']);
    },
  );

  testWidgets(
    "Given P9 and P10 asked in the decisions page's topic, neither pinned on it, in Design pages' chat, "
    "when the pointer rests on its row and its card's Open page is clicked, "
    'then the decisions page opens beside the chat, at its list.',
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [_unpinned(PagesPage.p9), _unpinned(PagesPage.p10)],
        ),
        FakePageWeb(),
      );

      await restOnRow(tester, 'Design pages');
      await tester.tap(
        find.descendant(
          of: find.byType(NeedCard),
          matching: find.text('Open page'),
        ),
      );
      await settle(tester);

      expect(
        (
          page: _read(tester, sidePanelProvider).pageShown,
          shows: _read(tester, sidePanelProvider).pageShows,
        ),
        (page: PagesPage.page.id, shows: const PageList()),
      );
    },
  );

  testWidgets(
    "Given the decisions page held by Brief, and P9 and P10 asked in its topic in Design pages' chat, neither pinned on it, "
    "when the pointer rests on Design pages' row and its card's Open page is clicked, "
    "then Brief's chat opens, the decisions page in its panel.",
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(
            chat: DecisionsPage.brief.id,
            latestVersion: 2,
            seenVersion: 2,
          ),
          view: PagesPage.v2,
          questions: [_unpinned(PagesPage.p9), _unpinned(PagesPage.p10)],
        ),
        FakePageWeb(),
      );

      await restOnRow(tester, 'Design pages');
      await tester.tap(inRowsCard(find.text('Open page')));
      await settle(tester);

      expect(
        (
          chat: _read(tester, openChatIdProvider),
          page: _read(tester, sidePanelProvider).pageShown,
        ),
        (chat: DecisionsPage.brief.id, page: PagesPage.page.id),
      );
    },
  );

  testWidgets(
    'Given the chats at rest, Triage working, the desktop listing All, '
    'when Triage writes a new line, '
    "then Chats' lenses build nothing.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = FakeBackend(
        chats: [
          for (final chat in ChatState.atRest)
            chat.id == ChatState.triage.id
                ? chat.copyWith(state: AgentState.working)
                : chat,
        ],
        projects: Projects.all,
      );
      await pumpApp(tester, backend: backend);
      await tester.pump();

      final builds = await buildsOf<LensTabs>(() async {
        backend.chats = [
          for (final chat in backend.chats)
            chat.id == ChatState.triage.id
                ? chat.copyWith(latest: 'Batch 4 of 4: 3 issues carded.')
                : chat,
        ];
        await deliver(tester);
      });

      expect(builds, 0);
    },
  );

  group(
    'Given Triage and Design pages at work, as their machines tell it, each with nothing new for you,',
    () {
      late Chat triage;
      late Chat designPages;
      late FakeBackend backend;

      setUp(() {
        triage = ChatState.triage.copyWith(machineAtWork: true);
        designPages = ChatState.designPages.copyWith(machineAtWork: true);
        backend = FakeBackend(
          chats: [triage, designPages],
          projects: Projects.all,
        );
      });

      testWidgets('when the desktop lists Focus, '
          'then Working and new lists them both.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await lookThrough(tester, 'Focus');

        expect(focusLines(tester), [
          'Working and new',
          'Design pages',
          'Triage',
        ]);
      });

      testWidgets('when the desktop lists Focus, '
          "and Design pages' row then says pausing, its turn going on, "
          'then Working and new lists Triage alone.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await lookThrough(tester, 'Focus');

        backend.chats = [triage, designPages.copyWith(pausing: true)];
        await deliver(tester);
        await letRowsGlide(tester);

        expect(focusLines(tester), ['Working and new', 'Triage']);
      });
    },
  );

  testWidgets(
    "Given Search's coordinator and its prototyper at work, its implementer and reviewer at rest, and Triage at work, each with nothing new for you, "
    "when the desktop lists Focus, and Search's row and its prototyper's then say pausing, their turns going on, as Search's pause marks them, "
    'then Working and new lists Triage alone.',
    (tester) async {
      final triage = ChatState.triage.copyWith(machineAtWork: true);
      final search = TeamState.search.copyWith(machineAtWork: true);
      final prototyper = TeamState.prototyper.copyWith(machineAtWork: true);
      final backend = FakeBackend(
        chats: [
          triage,
          search,
          prototyper,
          TeamState.implementer,
          TeamState.reviewer,
        ],
        projects: Projects.all,
      );
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await lookThrough(tester, 'Focus');

      backend.chats = [
        triage,
        search.copyWith(pausing: true),
        prototyper.copyWith(pausing: true),
        TeamState.implementer,
        TeamState.reviewer,
      ];
      await deliver(tester);
      await letRowsGlide(tester);

      expect(focusLines(tester), ['Working and new', 'Triage']);
    },
  );
}
