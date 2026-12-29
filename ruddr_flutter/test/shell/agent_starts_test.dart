import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/shell/attention.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart' show TreeRow;
import 'package:ruddr_flutter/src/shell/rail_choices.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/ask_once.dart' show question;

import '../support/chat_filter.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setPhoneDrawingSize;
import '../support/semantics.dart';
import '../support/starts.dart';
import '../support/stops.dart';
import 'chat_acts_test.dart' show chooseInOpenChat;
import 'chat_list_test.dart' show listedOrder, rowOf;
import 'limit_wait_test.dart' show inStripRow;
import 'list_order_test.dart' show rowTexts;
import 'live_line_test.dart' show lineStop, openOf;
import 'pause_test.dart' show pauseButton;
import 'team_test.dart' show openStrip, stripAvatarOf, withMember;

// An agent that's slow to start says so (A487; S677): from 5 s on, its
// chat's live line says Starting… and how long it has, and its row says so
// and since when, and it counts as at work wherever agents are counted,
// calling nobody. A quick start shows nowhere. One that asks something as it
// starts shows what it asks, one that ends or tells nothing for as long as
// the server gives a start shows its stop, and what tells more of a start,
// as your Start fresh or a switch at a limit, keeps its own words. The
// phone shows it as the desktop does.

/// The avatar on the list's row whose first line reads [line].
Avatar rowAvatarOf(WidgetTester tester, String line) => tester.widget<Avatar>(
  find.descendant(of: rowOf(line), matching: find.byType(Avatar)),
);

/// What stands of a stop in the open chat's thread: the card's words, and
/// the lines a stop that went folded into.
({String? card, String lines}) stopShown(WidgetTester tester) => (
  card: cardOf(tester).offers.isEmpty ? null : cardOf(tester).says,
  lines: [
    for (final line in tester.widgetList<InfoLineRow>(
      find.descendant(
        of: find.byType(AttentionPiece),
        matching: find.byType(InfoLineRow),
      ),
    ))
      line.what,
  ].join(', '),
);

void main() {
  readsSemantics();

  group(
    'Given Design pages open on the desktop, its agent starting since 14:31, a start given 5 minutes,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = withDesignPages(
          designPagesStarting(
            since: at(14, 31),
            limit: const Duration(minutes: 5),
          ),
        );
      });

      testWidgets(
        'when its start has lasted 3 s, '
        'then its thread has no line for it, and its row reads its latest message.',
        (tester) async {
          await showOnDesktop(tester, backend);

          await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 3));

          expect(
            (
              line: liveLineReads(tester),
              row: rowTexts(tester, 'Design pages · kestrel').last,
              moves: rowAvatarOf(tester, 'Design pages · kestrel').working,
            ),
            (line: '', row: 'Drawing the Projects view.', moves: false),
          );
        },
      );

      testWidgets(
        'when its start has just lasted 5 s, '
        "then its live line opens in under its thread, and is whole within motion.md's limit.",
        (tester) async {
          await showOnDesktop(tester, backend);

          final open = await _opensAt(tester, DateTime(2026, 11, 6, 14, 31, 5));

          expect(open.midway, inExclusiveRange(0, 1));
          expect(open.end, 1);
        },
      );

      testWidgets('when its start has lasted 40 s, '
          'then its live line says Starting… and 40 s, with no Stop.', (
        tester,
      ) async {
        await showOnDesktop(tester, backend);

        await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

        expect(
          (line: liveLineReads(tester), stops: lineStop.evaluate().length),
          (line: 'Starting… · 40 s', stops: 0),
        );
      });

      testWidgets(
        'when its start has lasted 40 s, '
        'then its row says Starting… and since when, its avatar moving with no dot.',
        (tester) async {
          await showOnDesktop(tester, backend);

          await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

          final avatar = rowAvatarOf(tester, 'Design pages · kestrel');
          expect(
            (
              row: rowTexts(tester, 'Design pages · kestrel').last,
              moves: avatar.working,
              dot: avatar.mark,
            ),
            (row: 'Starting… · since 14:31', moves: true, dot: null),
          );
        },
      );

      testWidgets('when its start has lasted 40 s, '
          'then every row stands where it stood.', (tester) async {
        await showOnDesktop(tester, backend);
        final before = listedOrder(tester);

        await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

        expect(listedOrder(tester), before);
      });

      testWidgets(
        'when it is in after 3 s and 40 s have passed since its launch, '
        'then its thread has no line for its start, and its row reads its latest message.',
        (tester) async {
          await showOnDesktop(tester, backend);
          await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 3));

          await tellDesignPages(tester, backend, designPagesIn);
          await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

          expect(
            (
              line: liveLineReads(tester),
              row: rowTexts(tester, 'Design pages · kestrel').last,
            ),
            (line: '', row: 'Drawing the Projects view.'),
          );
        },
      );

      testWidgets(
        'when it is in after 40 s, '
        'then its live line folds away, and its row reads its latest message.',
        (tester) async {
          await showOnDesktop(tester, backend);
          await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

          await tellDesignPages(tester, backend, designPagesIn);

          expect(
            (
              line: liveLineReads(tester),
              row: rowTexts(tester, 'Design pages · kestrel').last,
            ),
            (line: '', row: 'Drawing the Projects view.'),
          );
        },
      );

      testWidgets(
        'when the server calls it after 5 minutes, '
        'then its card says It wasn\'t ready within 5 min in place of the live line, as its row does.',
        (tester) async {
          await showOnDesktop(tester, backend);
          await comeTo(tester, DateTime(2026, 11, 6, 14, 36));

          await tellDesignPages(
            tester,
            backend,
            designPagesCalled(limit: const Duration(minutes: 5)),
          );

          expect(
            (
              line: liveLineReads(tester),
              card: cardOf(tester).says,
              row: rowTexts(tester, 'Design pages · kestrel').last,
            ),
            (
              line: '',
              card: "It wasn't ready within 5 min",
              row: "Stopped · It wasn't ready within 5 min",
            ),
          );
        },
      );

      testWidgets(
        'when the server calls it after 5 minutes and it is in after 6, '
        'then its card folds into a line that still says It wasn\'t ready within 5 min.',
        (tester) async {
          await showOnDesktop(tester, backend);
          await comeTo(tester, DateTime(2026, 11, 6, 14, 36));
          await tellDesignPages(
            tester,
            backend,
            designPagesCalled(limit: const Duration(minutes: 5)),
          );
          await comeTo(tester, DateTime(2026, 11, 6, 14, 37));

          await tellDesignPages(tester, backend, designPagesIn);

          expect(stopShown(tester), (
            card: null,
            lines: "It wasn't ready within 5 min",
          ));
        },
      );

      testWidgets(
        'when it asks a question of its own after 40 s, '
        "then its card shows the question in place of the live line, blocked at Claude's own dialog.",
        (tester) async {
          await showOnDesktop(tester, backend);
          await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

          await tellDesignPages(
            tester,
            backend,
            _asksAtItsStart(screen: 'Do you trust the files in this folder?'),
          );

          expect(
            (
              line: liveLineReads(tester),
              card: cardOf(tester).says,
              asks: find
                  .descendant(
                    of: find.byType(AttentionPiece),
                    matching: find.textContaining(
                      'Do you trust the files in this folder?',
                    ),
                  )
                  .evaluate()
                  .length,
            ),
            (line: '', card: "Blocked at Claude's own dialog", asks: 1),
          );
        },
      );

      testWidgets('when it asks to run git push origin after 40 s, '
          'then its Allow? stands in place of the live line.', (tester) async {
        await showOnDesktop(tester, backend);
        await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

        await tellDesignPages(
          tester,
          backend,
          designPagesIn.copyWith(
            word: 'blocked',
            approvals: [
              Approval(
                id: 'start-push',
                summary: 'git push origin',
                requestedAt: DateTime(2026, 11, 6, 14, 31, 40),
                tool: 'Bash',
              ),
            ],
          ),
        );

        expect(
          (
            line: liveLineReads(tester),
            asks: find
                .descendant(
                  of: find.byType(AttentionPiece),
                  matching: find.text('git push origin'),
                )
                .evaluate()
                .length,
          ),
          (line: '', asks: 1),
        );
      });

      testWidgets('when its program exits after 40 s, '
          'then its card says Its program exited in place of the live line.', (
        tester,
      ) async {
        await showOnDesktop(tester, backend);
        await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

        await tellDesignPages(
          tester,
          backend,
          designPagesStopped(AgentStop.exited, screen: exitScreen),
        );

        expect(
          (line: liveLineReads(tester), card: cardOf(tester).says),
          (line: '', card: 'Its program exited'),
        );
      });

      testWidgets('when you press Pause once its start has lasted 40 s, '
          'then Pause asks first.', (tester) async {
        await showOnDesktop(tester, backend);
        await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

        await tester.tap(pauseButton);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(question, findsOneWidget);
      });
    },
  );

  testWidgets(
    'Given Focus on the desktop, Design pages at rest out of it, its agent starting since 14:31 on a newer version, '
    'when its start has lasted 40 s, '
    'then Focus lists it.',
    (tester) async {
      final kept = KeptRailChoices();
      await kept.write(const RailChoices(lens: ChatsLens.focus));
      await showDesktopKept(
        tester,
        withDesignPages(
          designPagesStarting(
            since: at(14, 31),
            limit: const Duration(minutes: 5),
          ),
        ),
        kept,
      );
      final before = listLines(tester).contains('Design pages · kestrel');

      await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

      expect(
        (
          before: before,
          after: listLines(tester).contains('Design pages · kestrel'),
        ),
        (before: false, after: true),
      );
    },
  );

  group(
    "Given design page 17's Triage open on the desktop, the server holding what you do to a chat,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AgentsPage.backend());

      testWidgets(
        'when you start it fresh and its new agent has been starting for 40 s, '
        'then its thread ends in Starting fresh… alone, as its row reads.',
        (tester) async {
          holdChatActs(backend);
          await showAgentsPage(tester, backend, chat: AgentsPage.triage.id);
          await chooseInOpenChat(tester, 'Start fresh');
          backend.chats = [
            for (final chat in backend.chats)
              chat.id == AgentsPage.triage.id
                  ? chat.copyWith(startingSince: AgentsPage.drawnAt)
                  : chat,
          ];

          await comeTo(
            tester,
            AgentsPage.drawnAt.add(const Duration(seconds: 40)),
          );

          expect(
            (
              thread: inChatArea('Starting fresh…').evaluate().length,
              line: find.byType(LiveLine).evaluate().length,
              row: find
                  .descendant(
                    of: railRowOf('Triage'),
                    matching: find.text('Starting fresh…'),
                  )
                  .evaluate()
                  .length,
            ),
            (thread: 1, line: 0, row: 1),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent switching to Second at a limit, starting there since 14:31, '
    'when its start has lasted 40 s, '
    'then its live line still says where it goes on.',
    (tester) async {
      await showOnDesktop(
        tester,
        withDesignPages(
          designPagesStarting(
            since: at(14, 31),
            limit: const Duration(minutes: 5),
          ).copyWith(
            interruption: Interruption(
              cause: InterruptionCause.usageLimit,
              since: at(14, 30),
              window: UsageWindowKind.fiveHours,
              switchingTo: 'Second',
            ),
          ),
        ),
      );

      await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

      expect(
        liveLineReads(tester),
        'Switching session to Second subscription…',
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its turn cut short by a restart, its agent starting since 14:31 to go on, '
    'when its start has lasted 40 s, '
    'then its live line says Starting… and 40 s, and no more when it goes on.',
    (tester) async {
      await showOnDesktop(
        tester,
        withDesignPages(
          designPagesStarting(
            since: at(14, 31),
            limit: const Duration(minutes: 5),
          ).copyWith(
            interruption: Interruption(
              cause: InterruptionCause.restart,
              since: at(14, 29),
              nextTryAt: at(14, 36),
            ),
          ),
        ),
      );

      await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

      expect(liveLineReads(tester), 'Starting… · 40 s');
    },
  );

  group(
    "Given Search's strip open, its prototyper's agent starting since 14:31 with no terminal yet,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: withMember(
            TeamState.atRest,
            TeamState.member(
              id: 21,
              name: 'prototyper',
              of: ChatState.search,
              kind: AgentKind.claude,
              seed: 'ac8y',
            ).copyWith(startingSince: at(14, 31)),
          ),
        );
      });

      testWidgets('when its start has lasted 3 s, '
          'then its row says nothing of it, its avatar still.', (tester) async {
        await openStrip(tester, ChatState.search.id, backend: backend);

        await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 3));

        expect(_stripReads(tester), (word: false, step: false, moves: false));
      });

      testWidgets('when its start has lasted 40 s, '
          'then its row reads working and Starting…, its avatar moving.', (
        tester,
      ) async {
        await openStrip(tester, ChatState.search.id, backend: backend);

        await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

        expect(_stripReads(tester), (word: true, step: true, moves: true));
      });
    },
  );

  testWidgets(
    "Given Search's strip open, its prototyper's agent resuming after a restart, starting since 14:31, "
    'when its start has lasted 40 s, '
    'then its row reads working and Starting…, its avatar moving.',
    (tester) async {
      await openStrip(
        tester,
        ChatState.search.id,
        backend: FakeBackend(
          chats: withMember(
            TeamState.atRest,
            TeamState.member(
              id: 21,
              name: 'prototyper',
              of: ChatState.search,
              kind: AgentKind.claude,
              seed: 'ac8y',
            ).copyWith(resuming: true, startingSince: at(14, 31)),
          ),
        ),
      );

      await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

      expect(_stripReads(tester), (word: true, step: true, moves: true));
    },
  );

  testWidgets(
    "Given Search's strip open, its prototyper paused at 14:00 and resuming, its agent starting since 14:31, "
    'when its start has lasted 40 s, '
    'then its row reads working and Starting…, its avatar moving.',
    (tester) async {
      await openStrip(
        tester,
        ChatState.search.id,
        backend: FakeBackend(
          chats: withMember(
            TeamState.atRest,
            TeamState.member(
              id: 21,
              name: 'prototyper',
              of: ChatState.search,
              kind: AgentKind.claude,
              seed: 'ac8y',
            ).copyWith(
              pausedAt: at(14, 0),
              resuming: true,
              startingSince: at(14, 31),
            ),
          ),
        ),
      );

      await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

      expect(_stripReads(tester), (word: true, step: true, moves: true));
    },
  );

  testWidgets(
    "Given kestrel's Overview on the desktop, Design pages' agent starting since 14:31, "
    'when its start has lasted 40 s, '
    'then its row reads working, Starting…, and for how long.',
    (tester) async {
      await showOnDesktop(
        tester,
        withDesignPages(
          designPagesStarting(
            since: at(14, 31),
            limit: const Duration(minutes: 5),
          ),
        ),
      );
      await showProject(tester, Projects.kestrel.id);

      await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

      final row = find.byWidgetPredicate(
        (widget) =>
            widget is TreeRow && widget.chat.id == ChatState.designPages.id,
      );
      int says(String words) => find
          .descendant(of: row, matching: find.text(words))
          .evaluate()
          .length;
      expect(
        (word: says('working'), step: says('Starting…'), time: says('1 min')),
        (word: 1, step: 1, time: 1),
      );
    },
  );

  group(
    'Given Design pages open on the phone, its agent starting since 14:31, a start given 5 minutes,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = withDesignPages(
          designPagesStarting(
            since: at(14, 31),
            limit: const Duration(minutes: 5),
          ),
        );
      });

      testWidgets('when its start has lasted 3 s, '
          'then its thread has no line for it.', (tester) async {
        await showOnPhone(tester, backend);

        await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 3));

        expect(liveLineReads(tester), '');
      });

      testWidgets('when its start has lasted 40 s, '
          'then its live line says Starting… and 40 s.', (tester) async {
        await showOnPhone(tester, backend);

        await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

        expect(liveLineReads(tester), 'Starting… · 40 s');
      });

      testWidgets(
        'when the server calls it after 5 minutes and it is in after 6, '
        'then its card folds into a line that says It wasn\'t ready within 5 min.',
        (tester) async {
          await showOnPhone(tester, backend);
          await comeTo(tester, DateTime(2026, 11, 6, 14, 36));
          await tellDesignPages(
            tester,
            backend,
            designPagesCalled(limit: const Duration(minutes: 5)),
          );
          await comeTo(tester, DateTime(2026, 11, 6, 14, 37));

          await tellDesignPages(tester, backend, designPagesIn);

          expect(
            (line: liveLineReads(tester), stop: stopShown(tester)),
            (
              line: '',
              stop: (card: null, lines: "It wasn't ready within 5 min"),
            ),
          );
        },
      );

      testWidgets(
        'when it asks a question of its own after 40 s, '
        "then its card says it is blocked at Claude's own dialog, in place of the live line.",
        (tester) async {
          await showOnPhone(tester, backend);
          await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

          await tellDesignPages(
            tester,
            backend,
            _asksAtItsStart(screen: 'Do you trust the files in this folder?'),
          );

          expect(
            (line: liveLineReads(tester), card: cardOf(tester).says),
            (line: '', card: "Blocked at Claude's own dialog"),
          );
        },
      );

      testWidgets('when its program exits after 40 s, '
          'then its card says Its program exited in place of the live line.', (
        tester,
      ) async {
        await showOnPhone(tester, backend);
        await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

        await tellDesignPages(
          tester,
          backend,
          designPagesStopped(AgentStop.exited, screen: exitScreen),
        );

        expect(
          (line: liveLineReads(tester), card: cardOf(tester).says),
          (line: '', card: 'Its program exited'),
        );
      });
    },
  );

  testWidgets(
    "Given the phone's Home, Design pages' agent starting since 14:31, "
    'when its start has lasted 40 s, '
    'then its row says Starting… and since when.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: withDesignPages(
          designPagesStarting(
            since: at(14, 31),
            limit: const Duration(minutes: 5),
          ),
        ),
      );

      await comeTo(tester, DateTime(2026, 11, 6, 14, 31, 40));

      expect(
        rowTexts(tester, 'Design pages · kestrel').last,
        'Starting… · since 14:31',
      );
    },
  );
}

/// How far the open chat's live line has opened midway through its motion
/// from [time] on, and at motion.md's limit.
Future<({double midway, double end})> _opensAt(
  WidgetTester tester,
  DateTime time,
) async {
  // Up to the frame before the start shows, then the one it shows in.
  await comeTo(tester, time.subtract(const Duration(seconds: 1)));
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
  await tester.pump(Motion.full.short ~/ 2);
  final midway = openOf(tester);
  await tester.pump(motionLimit);
  return (midway: midway, end: openOf(tester));
}

/// Design pages, its agent at a question of its own as it starts, its
/// screen showing [screen], as its row tells it (S677).
Chat _asksAtItsStart({required String screen}) =>
    designPagesStopped(AgentStop.ownDialog, screen: screen);

/// Whether the prototyper's row in the open strip reads working and
/// Starting…, and whether its avatar moves.
({bool word, bool step, bool moves}) _stripReads(WidgetTester tester) => (
  word: inStripRow('prototyper', 'working').evaluate().isNotEmpty,
  step: inStripRow('prototyper', 'Starting…').evaluate().isNotEmpty,
  moves: stripAvatarOf(tester, 'prototyper').working,
);
