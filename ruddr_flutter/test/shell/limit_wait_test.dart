import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/pause_all.dart' show PausingRow;
import 'package:ruddr_flutter/src/shell/team.dart' show TeamButton;
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart' show machineFoot;
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import 'team_test.dart' show openStrip, stripAvatarOf, stripRowOf, withMember;

// A usage limit's wait reads the same everywhere (S219, A165; the limits
// page's `#desk` and `#wait`; subscriptions.md, *The switch, at the
// limit*): a chat a limit holds says what it waits for and when it goes on
// in its team's strip, its row in Chats and Interrupted, under one gray
// dot, never hc's "error" nor a stop at its own dialog; Interrupted holds
// the coordinator too, with no Resume all now while only limits hold
// them; and Ruddr's resume is the first line of the run it starts. The
// page's rows were drawn at 14:31 on Friday, 6 November 2026.

/// A time on the page's day, Friday 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// [chat] held by a usage limit, as the server's row reads it (S219): at
/// rest, hc's word for it [word], its interruption [held].
Chat heldBy(Chat chat, Interruption held, {required String word}) =>
    chat.copyWith(state: AgentState.idle, word: word, interruption: held);

/// [chats] with [chat] in place of the chat of its id.
List<Chat> withChat(List<Chat> chats, Chat chat) => [
  for (final each in chats) each.id == chat.id ? chat : each,
];

/// [text] in the strip's row of the member named [name].
Finder inStripRow(String name, String text) => find.descendant(
  of: stripRowOf(name),
  matching: find.text(text, findRichText: true),
);

/// [text] on a chat's row in the list.
Finder rowSays(String text) => find.descendant(
  of: find.byType(ChatRow),
  matching: find.text(text, findRichText: true),
);

/// The dot on the avatar of the list's row of the chat named [name].
AvatarMark? rowDotOf(WidgetTester tester, String name) => tester
    .widget<Avatar>(
      find.descendant(
        of: find.ancestor(
          of: find.text(name, findRichText: true),
          matching: find.byType(ChatRow),
        ),
        matching: find.byType(Avatar),
      ),
    )
    .mark;

/// The dots on the avatars of the open panel's rows, in order.
List<AvatarMark?> panelMarks(WidgetTester tester) => [
  for (final avatar in tester.widgetList<Avatar>(
    find.descendant(of: pausingSheet, matching: find.byType(Avatar)),
  ))
    avatar.mark,
];

/// The button of the open panel that reads [label].
Finder panelButton(String label) => find.descendant(
  of: pausingSheet,
  matching: find.byWidgetPredicate(
    (widget) => widget is Button && widget.label == label,
  ),
);

/// [text] in the open panel.
Finder inPanel(String text) =>
    find.descendant(of: pausingSheet, matching: find.text(text));

/// The Resume now of [chat]'s row in the open panel.
Finder resumeNowOf(ChatId chat) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is PausingRow && widget.chat.id == chat,
  ),
  matching: find.bySemanticsLabel('Resume now: it tries at once'),
);

void main() {
  readsSemantics();

  group(
    "Given Search's prototyper held by Claude's usage limit on Second, waiting for its 5 hours, which reset at 16:00, hc's word for it error,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: withMember(
            TeamState.atRest,
            heldBy(
              TeamState.prototyper,
              Interruption(
                cause: InterruptionCause.usageLimit,
                since: at(14, 20),
                nextTryAt: at(16, 1),
                window: UsageWindowKind.fiveHours,
                waitsFor: LimitWait.itsReset,
                waitsOn: 'Second',
                waitsUntil: at(16, 0),
              ),
              word: 'error',
            ),
          ),
        );
      });

      testWidgets(
        'when its strip opens, '
        "then the prototyper's row reads waits · 16:01 and Waits for Second's 5 hours, never error.",
        (tester) async {
          await openStrip(tester, TeamState.search.id, backend: backend);

          expect(
            [
              inStripRow('prototyper', 'waits · 16:01'),
              inStripRow('prototyper', "Waits for Second's 5 hours"),
              inStripRow('prototyper', 'error'),
            ].map((finder) => finder.evaluate().length),
            [1, 1, 0],
          );
        },
      );

      testWidgets('when its strip opens, '
          "then the prototyper's avatar wears the gray dot.", (tester) async {
        await openStrip(tester, TeamState.search.id, backend: backend);

        expect(
          stripAvatarOf(tester, 'prototyper').mark,
          AvatarMark.interrupted,
        );
      });
    },
  );

  group(
    "Given Search's prototyper held by Claude's usage limit on Second until 16:00, and its implementer at rest, waiting for the decision,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: withMember(
            TeamState.atRest,
            heldBy(
              TeamState.prototyper,
              Interruption(
                cause: InterruptionCause.usageLimit,
                since: at(14, 20),
                nextTryAt: at(16, 1),
                window: UsageWindowKind.fiveHours,
                waitsFor: LimitWait.itsReset,
                waitsOn: 'Second',
                waitsUntil: at(16, 0),
              ),
              word: 'error',
            ),
          ),
        );
      });

      testWidgets('when its strip opens, '
          "then the prototyper's word stands whole.", (tester) async {
        await openStrip(tester, TeamState.search.id, backend: backend);

        expect(
          tester
              .renderObject<RenderParagraph>(
                find.descendant(
                  of: stripRowOf('prototyper'),
                  matching: find.text('waits · 16:01'),
                ),
              )
              .didExceedMaxLines,
          isFalse,
        );
      });

      testWidgets('when its strip opens, '
          "then the two rows' steps start in line.", (tester) async {
        await openStrip(tester, TeamState.search.id, backend: backend);

        expect(
          tester
              .getTopLeft(
                inStripRow('prototyper', "Waits for Second's 5 hours"),
              )
              .dx,
          tester
              .getTopLeft(inStripRow('implementer', 'Waiting for the decision'))
              .dx,
        );
      });
    },
  );

  group(
    "Given Design pages held by Claude's usage limit on Second, waiting for its 5 hours, which reset at 16:00, hc's word for it error, and its agent's answer to you at 14:30,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: withChat(
            ChatState.atRest,
            heldBy(
              ChatState.designPages.copyWith(answeredAt: at(14, 30)),
              Interruption(
                cause: InterruptionCause.usageLimit,
                since: at(14, 20),
                nextTryAt: at(16, 1),
                window: UsageWindowKind.fiveHours,
                waitsFor: LimitWait.itsReset,
                waitsOn: 'Second',
                waitsUntil: at(16, 0),
              ),
              word: 'error',
            ),
          ),
        );
      });

      testWidgets(
        'when the rail shows, '
        "then its row says Waits for Second's 5 hours, and resumes 16:01 in its time's place.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await deliver(tester);

          expect(
            [
              rowSays("Waits for Second's 5 hours"),
              rowSays('resumes 16:01'),
            ].map((finder) => finder.evaluate().length),
            [1, 1],
          );
        },
      );

      testWidgets('when the rail shows, '
          "then its row's avatar wears the gray dot, over its news.", (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);
        await deliver(tester);

        expect(
          rowDotOf(tester, 'Design pages · kestrel'),
          AvatarMark.interrupted,
        );
      });

      testWidgets(
        'when its chat opens, '
        "then its thread's foot is its avatar at rest with the gray dot, and no words.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await deliver(tester);

          await showChat(tester, ChatState.designPages.id);

          expect(
            [
              tester
                  .widget<Avatar>(
                    find.descendant(
                      of: find.byType(LiveLine),
                      matching: find.byType(Avatar),
                    ),
                  )
                  .mark,
              for (final text in tester.widgetList<RichText>(
                find.descendant(
                  of: find.byType(LiveLine),
                  matching: find.byType(RichText),
                ),
              ))
                if (text.text.toPlainText().trim().isNotEmpty)
                  text.text.toPlainText(),
            ],
            [AvatarMark.interrupted],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages held by Claude's usage limit with no subscription that has room, until Sunday at 01:00, "
    'when the rail shows, '
    "then its row says No subscription has usage left, and Sun 01:01 in its time's place.",
    (tester) async {
      final backend = FakeBackend(
        chats: withChat(
          ChatState.atRest,
          heldBy(
            ChatState.designPages,
            Interruption(
              cause: InterruptionCause.usageLimit,
              since: at(14, 20),
              nextTryAt: DateTime(2026, 11, 8, 1, 1),
              window: UsageWindowKind.week,
              waitsFor: LimitWait.room,
              waitsUntil: DateTime(2026, 11, 8, 1, 0),
            ),
            word: 'error',
          ),
        ),
      );

      await pumpApp(tester, backend: backend);
      await deliver(tester);

      expect(
        [
          rowSays('No subscription has usage left'),
          rowSays('Sun 01:01'),
        ].map((finder) => finder.evaluate().length),
        [1, 1],
      );
    },
  );

  group(
    "Given Search, a coordinator, and its prototyper, each held by Claude's usage limit on Second, waiting for its 5 hours, which reset at 16:00, Search with its agent's answer to you at 14:30,",
    () {
      late FakeBackend backend;

      setUp(() {
        Interruption secondsFiveHours() => Interruption(
          cause: InterruptionCause.usageLimit,
          since: at(14, 20),
          nextTryAt: at(16, 1),
          window: UsageWindowKind.fiveHours,
          waitsFor: LimitWait.itsReset,
          waitsOn: 'Second',
          waitsUntil: at(16, 0),
        );
        backend = FakeBackend(
          chats: withMember(
            withChat(
              TeamState.atRest,
              heldBy(
                TeamState.search.copyWith(
                  state: AgentState.idle,
                  answeredAt: at(14, 30),
                ),
                secondsFiveHours(),
                word: 'blocked',
              ),
            ),
            heldBy(TeamState.prototyper, secondsFiveHours(), word: 'error'),
          ),
          projects: Projects.all,
        );
      });

      testWidgets(
        "when the bar's count is clicked, "
        "then the panel lists both under Claude's 5 hours ran out on Second, each resuming at 16:01.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await deliver(tester);

          await tester.tap(
            barSays('2 interrupted · next try 16:01'),
            kind: PointerDeviceKind.mouse,
          );
          await opens(tester);

          expect(
            [
              inPanel("Claude's 5 hours ran out on Second").evaluate().length,
              ...sheetRows(tester),
            ],
            [
              1,
              'Search · Larch | resumes 16:01',
              'prototyper · Larch | resumes 16:01',
            ],
          );
        },
      );

      testWidgets("when the bar's count is clicked, "
          'then the panel says each resumes automatically as its limit resets.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await deliver(tester);

        await tester.tap(
          barSays('2 interrupted · next try 16:01'),
          kind: PointerDeviceKind.mouse,
        );
        await opens(tester);

        expect(
          inPanel(
            '2 agents in 1 chat. Each resumes automatically as its limit resets.',
          ),
          findsOneWidget,
        );
      });

      testWidgets("when the bar's count is clicked, "
          'then the panel offers no Resume all now.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await deliver(tester);

        await tester.tap(
          barSays('2 interrupted · next try 16:01'),
          kind: PointerDeviceKind.mouse,
        );
        await opens(tester);

        expect(panelButton('Resume all now'), findsNothing);
      });

      testWidgets("when the bar's count is clicked, "
          "then each row's avatar wears the gray dot.", (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await deliver(tester);

        await tester.tap(
          barSays('2 interrupted · next try 16:01'),
          kind: PointerDeviceKind.mouse,
        );
        await opens(tester);

        expect(panelMarks(tester), [
          AvatarMark.interrupted,
          AvatarMark.interrupted,
        ]);
      });

      testWidgets(
        "when the bar's count is clicked and the prototyper's Resume now is clicked, "
        'then the server is asked to resume the prototyper alone.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await deliver(tester);
          await tester.tap(
            barSays('2 interrupted · next try 16:01'),
            kind: PointerDeviceKind.mouse,
          );
          await opens(tester);

          await tester.tap(resumeNowOf(TeamState.prototyper.id));
          await deliver(tester);

          expect(backend.resumedInterrupted, [TeamState.prototyper.id]);
        },
      );
    },
  );

  group(
    "Given Search held by Claude's usage limit on Second, which resets at 16:00, and Design pages at Claude's capacity, its next try at 14:36,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: withChat(
            withChat(
              ChatState.atRest,
              heldBy(
                ChatState.search,
                Interruption(
                  cause: InterruptionCause.usageLimit,
                  since: at(14, 20),
                  nextTryAt: at(16, 1),
                  window: UsageWindowKind.fiveHours,
                  waitsFor: LimitWait.itsReset,
                  waitsOn: 'Second',
                  waitsUntil: at(16, 0),
                ),
                word: 'error',
              ),
            ),
            ChatState.designPages.copyWith(
              state: AgentState.idle,
              interruption: Interruption(
                cause: InterruptionCause.capacity,
                since: at(14, 30),
                nextTryAt: at(14, 36),
              ),
            ),
          ),
          projects: Projects.all,
        ),
      );

      testWidgets("when the bar's count is clicked, "
          'then the panel offers Resume all now.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await deliver(tester);

        await tester.tap(
          barSays('2 interrupted · next try 14:36'),
          kind: PointerDeviceKind.mouse,
        );
        await opens(tester);

        expect(panelButton('Resume all now'), findsOneWidget);
      });

      testWidgets("when the bar's count is clicked, "
          "then Search's row alone offers its own Resume now.", (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await deliver(tester);

        await tester.tap(
          barSays('2 interrupted · next try 14:36'),
          kind: PointerDeviceKind.mouse,
        );
        await opens(tester);

        expect(
          [
            resumeNowOf(ChatState.search.id),
            resumeNowOf(ChatState.designPages.id),
          ].map((finder) => finder.evaluate().length),
          [1, 0],
        );
      });
    },
  );

  test(
    "Given your message, its agent's call cut short by Second's 5 hours, Ruddr's answer to its limit's question, then Ruddr's resume, its agent's next call and its report, "
    'when the thread lays them out, '
    "then Ruddr's resume and the next call are one run, and the report the agent's bubble after it, in your turn.",
    () {
      final entries = entriesOf([
        YourMessage(id: 'ask', at: at(14, 10), text: 'Draw the Projects view.'),
        ToolCall(id: 'cut', at: at(14, 19), name: 'Bash'),
        SubscriptionChange(
          id: 'limit:1',
          at: at(14, 20),
          ranOut: true,
          subscription: 'Second',
          window: UsageWindowKind.fiveHours,
          resetsAt: at(16, 0),
        ),
        Notice(
          id: 'answer:2',
          at: at(14, 20),
          text:
              'Answered for you: Wait here, then continue automatically '
              'when the limit resets',
        ),
        Notice(
          id: 'resume',
          at: at(16, 1),
          text: 'Continue where you stopped.',
          resume: true,
        ),
        ToolCall(id: 'call', at: at(16, 2), name: 'Bash'),
        AgentMessage(
          id: 'report',
          at: at(16, 5),
          text: 'The Projects view is drawn.',
        ),
      ], fromStart: true);

      expect(
        [
          for (final entry in entries.skipWhile(
            (entry) => !(entry is Run && entry.lines.first.id == 'resume'),
          ))
            switch (entry) {
              Run(:final lines) => 'run: ${lines.map((line) => line.id)}',
              Bubble(yours: false, :final blocks) =>
                'agent: ${blocks.map((block) => block.id)}',
              _ => '$entry',
            },
        ],
        ['run: (resume, call)', 'agent: (report)'],
      );
    },
  );

  group(
    "Given Search's prototyper held by Claude's usage limit on Second, waiting for its Fable week, which resets Sunday at 12:00, hc's word for it error,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: withMember(
            TeamState.atRest,
            heldBy(
              TeamState.prototyper,
              Interruption(
                cause: InterruptionCause.usageLimit,
                since: at(14, 20),
                nextTryAt: DateTime(2026, 11, 8, 12, 1),
                window: UsageWindowKind.model,
                model: 'Fable',
                waitsFor: LimitWait.itsReset,
                waitsOn: 'Second',
                waitsUntil: DateTime(2026, 11, 8, 12),
                waitsWindow: UsageWindowKind.model,
              ),
              word: 'error',
            ),
          ),
          projects: Projects.all,
        );
      });

      testWidgets(
        'when its strip opens, '
        "then the prototyper's row reads Waits for Second's Fable week (S502).",
        (tester) async {
          await openStrip(tester, TeamState.search.id, backend: backend);

          expect(
            inStripRow('prototyper', "Waits for Second's Fable week"),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when the bar's count is clicked, "
        "then the panel lists it under Claude's Fable week ran out on Second (S502).",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await deliver(tester);

          await tester.tap(
            barSays('1 interrupted · next try Sun 12:01'),
            kind: PointerDeviceKind.mouse,
          );
          await opens(tester);

          expect(
            inPanel("Claude's Fable week ran out on Second"),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Search's team sheet opens on the phone, "
        "then the prototyper's row reads Waits for Second's Fable week (S502).",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await tester.tap(find.text('Search · Larch'));
          await settle(tester);
          await tester.tap(find.byType(TeamButton));
          await settle(tester);

          expect(
            inStripRow('prototyper', "Waits for Second's Fable week"),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Home's foot count is tapped on the phone, "
        "then the sheet lists it under Claude's Fable week ran out on Second (S502).",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await deliver(tester);
          // What the foot says opens in as its line comes.
          await tester.pump(motionLimit);
          await tester.tap(
            find.descendant(
              of: machineFoot,
              matching: find.text('1 interrupted · next try Sun 12:01'),
            ),
          );
          await opens(tester);

          expect(
            inPanel("Claude's Fable week ran out on Second"),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages held by Claude\'s usage limit while it moves to Main, its relaunch to try again at 17:00, '
    "when the bar's count is clicked, "
    'then its row offers its own Resume now.',
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = FakeBackend(
        chats: withChat(
          ChatState.atRest,
          ChatState.designPages.copyWith(
            state: AgentState.idle,
            word: 'idle',
            interruption: Interruption(
              cause: InterruptionCause.usageLimit,
              since: at(14, 20),
              window: UsageWindowKind.week,
              switchingTo: 'Main',
              nextTryAt: at(17, 0),
            ),
          ),
        ),
        projects: Projects.all,
      );
      await pumpApp(tester, backend: backend);
      await deliver(tester);

      await tester.tap(
        barSays('1 interrupted · next try 17:00'),
        kind: PointerDeviceKind.mouse,
      );
      await opens(tester);

      expect(resumeNowOf(ChatState.designPages.id), findsOneWidget);
    },
  );

  testWidgets(
    "Given Design pages' thread: its call cut short by Second's 5 hours, Ruddr's answer to its limit's question, then Ruddr's resume where it ran and its agent's next call, "
    "when its chat opens and the next call's run is opened, "
    "then that run's first line is Ruddr's resume, after its own icon, with · Ruddr.",
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.designPages.id: [
            AgentMessage(id: 'ready', at: at(14, 0), text: 'Ready.'),
            ToolCall(
              id: 'cut',
              at: at(14, 19),
              name: 'Bash',
              summary: "Build the code view",
            ),
            SubscriptionChange(
              id: 'limit:1',
              at: at(14, 20),
              ranOut: true,
              subscription: 'Second',
              window: UsageWindowKind.fiveHours,
              resetsAt: at(16, 0),
            ),
            Notice(
              id: 'answer:2',
              at: at(14, 20),
              text:
                  'Answered for you: Wait here, then continue automatically '
                  'when the limit resets',
            ),
            Notice(
              id: 'resume',
              at: at(16, 1),
              text: 'Continue where you stopped.',
              resume: true,
            ),
            ToolCall(
              id: 'call',
              at: at(16, 2),
              name: 'Bash',
              summary: "Run the code view's tests",
            ),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await deliver(tester);
      await showChat(tester, ChatState.designPages.id);
      final call = find.descendant(
        of: find.byType(ThreadView),
        matching: find.text("Run the code view's tests"),
      );

      await tester.tap(call);
      await tester.pump(motionLimit);

      final run = [
        for (final line in tester.widgetList<InfoLineRow>(
          find.descendant(
            of: find.ancestor(of: call, matching: find.byType(InfoRun)).first,
            matching: find.byType(InfoLineRow),
          ),
        ))
          (line.glyph, line.what, line.detail?.text),
      ];
      expect(run.first, (
        Glyphs.goOn,
        'Continue where you stopped.',
        '· Ruddr',
      ));
    },
  );
}
