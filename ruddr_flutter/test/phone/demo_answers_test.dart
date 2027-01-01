import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_script.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/found.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/threads_screen.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/bring_in.dart' show inFoundRow, letBringInCome;
import '../support/ask_once.dart' show inQuestion;
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/templates.dart'
    show buttonSaying, inTeamSheet, openChatOf, openNewTeam;
import '../support/threads.dart' show newThreadBox;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import 'demo_world_test.dart' show onChat, outsideAddress, showDemo, welcomeWeb;

// The demo's agents answer, scripted (phone.md, *A demo*; design page 100,
// rule 3; A390): a send puts its chat to work, then its thinking, its calls
// and its reply come a beat apart, Claude's blocks of a message together
// and Codex's items one by one (SPEC §9.7), and it rests; what you send
// while it works queues and goes in as its next turn; a new chat is ready a
// beat after it starts, then answers its task and takes its name from it;
// Allow goes on and Deny brings its reply; an answered decision settles on
// your answer, and a note on a decision or a page gets its reply. Interrupt
// ends the turn, and once the demo ends, nothing more comes.

/// The live line's Stop, which shows while its agent works on a turn.
Finder get stopButton => find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == 'Stop',
);

/// Whether the open chat's agent works on a turn, and what its live line
/// says it does then: its words, or the call it runs, by its name or its
/// command; none once it rests.
({bool works, String? line}) workOf(WidgetTester tester) {
  final works = stopButton.evaluate().isNotEmpty;
  final words = tester.widgetList<Text>(
    find.descendant(of: find.byType(LiveLine), matching: find.byType(Text)),
  );
  return (
    works: works,
    line: works
        ? words.first.data ?? words.first.textSpan!.toPlainText()
        : null,
  );
}

/// What [read] reads once what you just did has drawn and its motion
/// ended, then as long after each beat to come, for [beats] beats: a frame
/// as the beat's step comes, and another once what it brought has drawn.
Future<List<T>> eachBeat<T>(
  WidgetTester tester,
  int beats,
  T Function() read,
) async {
  await tester.pump();
  await tester.pump(motionLimit);
  final seen = [read()];
  for (var beat = 0; beat < beats; beat++) {
    await tester.pump(DemoBackend.beat - motionLimit);
    await tester.pump(motionLimit);
    seen.add(read());
  }
  return seen;
}

/// Lets [beats] beats pass, and what they bring draw.
Future<void> letBeatsPass(WidgetTester tester, int beats) async {
  for (var beat = 0; beat < beats; beat++) {
    await tester.pump(DemoBackend.beat);
  }
  await tester.pump();
  await tester.pump(motionLimit);
}

/// [finder]'s widgets in the page's sheet.
Finder inSheet(Finder finder) =>
    find.descendant(of: theSheet, matching: finder);

/// Opens Release notes' decision over its chat, as its card does, swipes to
/// option A's page and taps Answer.
Future<void> answerReleaseNotesA(WidgetTester tester) async {
  await showOverChat(
    tester,
    DemoWorld.releaseNotesLayoutId,
    DemoWorld.releaseNotesId,
  );
  await swipeLeft(tester);
  await tester.tap(answerButton);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Deletes [chat] from its menu, as Delete… and its question's Delete do, and
/// lets what that moves end.
Future<void> deleteFromItsMenu(WidgetTester tester, ChatId chat) async {
  await showChat(tester, chat);
  await chooseInChatMenu(tester, 'Delete…');
  await tester.tap(inQuestion(find.text('Delete')));
  await settle(tester);
}

/// Presses the system's Back, as the phone's gesture does, until the
/// Threads screen has gone up to its chat, its card folding first.
Future<void> backToTheChat(WidgetTester tester) async {
  for (var press = 0; press < 3; press++) {
    if (find.byType(ThreadsScreen).evaluate().isEmpty) return;
    await tester.binding.handlePopRoute();
    await settle(tester);
  }
}

/// Starts a thread in the open chat from its menu's New thread, on
/// [words], and lets what that moves end.
Future<void> startThreadFromItsMenu(WidgetTester tester, String words) async {
  await chooseInChatMenu(tester, 'New thread');
  await tester.enterText(
    find.descendant(of: newThreadBox, matching: find.byType(EditableText)).last,
    words,
  );
  await ctrlEnter(tester);
  await settle(tester);
}

void main() {
  readsSemantics();

  group('Given the demo opened at 14:31 on 21 December 2026, on the phone,', () {
    final at = DateTime(2026, 12, 21, 14, 31);

    testWidgets(
      "when Onboarding, Claude's, is sent a message and three beats pass, "
      'then it goes to work, names its Read a beat later, its thinking in that same message so that it never says Thinking…, and its reply comes two beats after, as it rests.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.onboardingId);

        await sendFromComposer(tester, 'Is the page ready to ship?');
        final seen = await eachBeat(
          tester,
          3,
          () => (work: workOf(tester), reply: onChat('I read the page again')),
        );

        expect(seen, [
          (work: (works: true, line: 'Working…'), reply: 0),
          (work: (works: true, line: 'welcome.html'), reply: 0),
          (work: (works: true, line: 'welcome.html'), reply: 0),
          (work: (works: false, line: null), reply: 1),
        ]);
      },
    );

    testWidgets(
      "when Search, Codex's, is sent a message and three beats pass, "
      'then it goes to work, says Thinking… a beat later, runs npm run lint -- src/search the next, and its reply comes the beat after, as it rests.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.searchId);

        await sendFromComposer(tester, 'Is search fast enough?');
        final seen = await eachBeat(
          tester,
          3,
          () => (work: workOf(tester), reply: onChat('passes its lint')),
        );

        expect(seen, [
          (work: (works: true, line: 'Working…'), reply: 0),
          (work: (works: true, line: 'Thinking…'), reply: 0),
          (work: (works: true, line: 'npm run lint -- src/search'), reply: 0),
          (work: (works: false, line: null), reply: 1),
        ]);
      },
    );

    testWidgets(
      'when Search is sent a message, then another once it has answered, and three beats pass, '
      'then its answer to the second says this chat has had its own.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.searchId);
        await sendFromComposer(tester, 'Is search fast enough?');
        await letBeatsPass(tester, 3);

        await sendFromComposer(tester, 'And on a phone?');
        await letBeatsPass(tester, 3);

        expect(
          (
            first: onChat('passes its lint'),
            second: onChat('this chat has had its own'),
          ),
          (first: 1, second: 1),
        );
      },
    );

    testWidgets(
      'when Docs pass, at work on its command, is sent a message and six beats pass, '
      'then your message waits queued, its command comes back a beat later and its reply the next, your message goes in then, and its answer comes four beats after.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.docsPassId);

        await sendFromComposer(tester, 'Check the setup guide first.');
        final seen = await eachBeat(
          tester,
          6,
          () => (
            queued: queuedLineWords.evaluate().length,
            reply: onChat('still names npm start'),
            answer: onChat('the docs check passes'),
          ),
        );

        expect(seen, [
          (queued: 1, reply: 0, answer: 0),
          (queued: 1, reply: 0, answer: 0),
          (queued: 0, reply: 1, answer: 0),
          (queued: 0, reply: 1, answer: 0),
          (queued: 0, reply: 1, answer: 0),
          (queued: 0, reply: 1, answer: 0),
          (queued: 0, reply: 1, answer: 1),
        ]);
      },
    );

    testWidgets(
      'when + is tapped, Add a legend to the map, please. is sent as its task and four beats pass, '
      'then the task waits until its agent is ready a beat later, and its answer comes three beats after, the chat named Add a legend to the map.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await tapPlus(tester);

        await sendFromComposer(tester, 'Add a legend to the map, please.');
        final seen = await eachBeat(
          tester,
          4,
          () => (
            waits: queuedLineWords.evaluate().length,
            answer: onChat('this is as far as I go'),
            named: find
                .descendant(
                  of: find.byType(ChatScreen),
                  matching: find.text('Add a legend to the map'),
                )
                .evaluate()
                .length,
          ),
        );

        expect(seen, [
          (waits: 1, answer: 0, named: 0),
          (waits: 0, answer: 0, named: 0),
          (waits: 0, answer: 0, named: 0),
          (waits: 0, answer: 0, named: 0),
          (waits: 0, answer: 1, named: 1),
        ]);
      },
    );

    testWidgets(
      "when Map tiles' Allow is tapped and three beats pass, "
      'then its agent goes to work, runs the tile tests a beat later, and its reply that they pass comes two beats after, as it rests.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.mapTilesId);

        await tester.tap(find.text('Allow'));
        final seen = await eachBeat(
          tester,
          3,
          () => (work: workOf(tester), reply: onChat('The tile tests pass')),
        );

        expect(seen, [
          (work: (works: true, line: 'Working…'), reply: 0),
          (work: (works: true, line: 'Run the tile tests'), reply: 0),
          (work: (works: true, line: 'Run the tile tests'), reply: 0),
          (work: (works: false, line: null), reply: 1),
        ]);
      },
    );

    testWidgets(
      "when Map tiles' Deny is tapped and a beat passes, "
      "then its agent's reply says it won't run the tile tests, and it rests.",
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.mapTilesId);

        await tester.tap(find.text('Deny'));
        await letBeatsPass(tester, 1);

        expect(
          (work: workOf(tester), reply: onChat('I will not run them')),
          (work: (works: false, line: null), reply: 1),
        );
      },
    );

    testWidgets(
      "when Release notes' decision, opened over its chat, is answered A and three beats pass, "
      'then its card in the chat reads it settled on A a beat later, as its agent runs the settle, '
      'and its agent says so two beats after.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.releaseNotesId);

        await answerReleaseNotesA(tester);
        final seen = await eachBeat(
          tester,
          3,
          () => (
            card: onChat('Settled · A · One list, newest first'),
            reply: onChat('Settled on A, one list, newest first'),
          ),
        );

        expect(seen, [
          (card: 0, reply: 0),
          (card: 1, reply: 0),
          (card: 1, reply: 0),
          (card: 1, reply: 1),
        ]);
      },
    );

    testWidgets(
      "when Release notes' decision, opened over its chat, is answered A, three beats pass and it opens again, "
      'then its band reads it settled on A.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.releaseNotesId);
        await answerReleaseNotesA(tester);
        await letBeatsPass(tester, 3);

        await showOverChat(
          tester,
          DemoWorld.releaseNotesLayoutId,
          DemoWorld.releaseNotesId,
        );

        expect(
          onDecision(find.textContaining('Settled on A at')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when a note, Keep the fixes to one line each., is sent from Release notes' decision and a beat passes, "
      "then its agent's reply comes in the decision's thread.",
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.releaseNotesId);
        await showOverChat(
          tester,
          DemoWorld.releaseNotesLayoutId,
          DemoWorld.releaseNotesId,
        );

        await tester.enterText(
          decisionField,
          'Keep the fixes to one line each.',
        );
        await tester.pump();
        await tester.tap(onDecision(find.bySemanticsLabel('Send')));
        await letBeatsPass(tester, 1);

        expect(
          onDecision(
            find.textContaining(
              'Whichever layout you pick',
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when Onboarding's page opens from its card, its note on the second step opens in its sheet, Name both files. is sent in it and a beat passes, "
      "then its agent's reply comes in that note's thread.",
      (tester) async {
        await showDemo(
          tester,
          at: at,
          brightness: Brightness.light,
          web: welcomeWeb(),
        );
        await showChat(tester, DemoWorld.onboardingId);
        await tester.tap(find.text('Open page'));
        await letPageSettle(tester);
        await openThreads(tester);
        await tester.tap(inSheet(find.textContaining('Should this step say')));
        await letPageSettle(tester);

        await tester.enterText(
          inSheet(find.byType(EditableText)),
          'Name both files.',
        );
        await tester.pump();
        await tester.tap(inSheet(find.bySemanticsLabel('Send')));
        await letBeatsPass(tester, 1);

        expect(
          inSheet(
            find.textContaining(
              'work it into the next version',
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when Search is sent a message, its Stop is tapped a beat later as it thinks, and three beats pass, '
      'then its command and its reply never come, and it rests.',
      (tester) async {
        await showDemo(tester, at: at, brightness: Brightness.light);
        await showChat(tester, DemoWorld.searchId);
        await sendFromComposer(tester, 'Is search fast enough?');
        await letBeatsPass(tester, 1);

        await tester.tap(stopButton);
        await letBeatsPass(tester, 3);

        expect(
          (
            work: workOf(tester),
            command: onChat('npm run lint -- src/search'),
            reply: onChat('passes its lint'),
          ),
          (work: (works: false, line: null), command: 0, reply: 0),
        );
      },
    );

    testWidgets(
      'when Search is sent a message, the demo ends a beat later as it thinks, and three beats pass, '
      'then its command and its reply never come.',
      (tester) async {
        final backend = await showDemo(
          tester,
          at: at,
          brightness: Brightness.light,
        );
        await showChat(tester, DemoWorld.searchId);
        await sendFromComposer(tester, 'Is search fast enough?');
        await letBeatsPass(tester, 1);

        backend.end();
        await letBeatsPass(tester, 3);

        expect(
          (
            command: onChat('npm run lint -- src/search'),
            reply: onChat('passes its lint'),
          ),
          (command: 0, reply: 0),
        );
      },
    );

    testWidgets(
      'when Search is sent a message and the demo ends a beat later as it thinks, '
      'then the test ends with no timer of the demo left.',
      (tester) async {
        final backend = await showDemo(
          tester,
          at: at,
          brightness: Brightness.light,
        );
        await showChat(tester, DemoWorld.searchId);
        await sendFromComposer(tester, 'Is search fast enough?');
        await letBeatsPass(tester, 1);

        backend.end();

        // No time passes after the end, so a timer of the demo left pending
        // is still there for flutter_test's own check as the test ends, once
        // its widgets are gone, which fails it.
      },
    );

    testWidgets(
      'when Docs pass is interrupted, Pricing table, the last chat the world opened with, is deleted from its menu, '
      'and an Empty team is started from Role in a new chat, and its agent is ready a beat later, '
      "then its coordinator's chat is its own, with no word of Pricing table's.",
      (tester) async {
        final backend = await showDemo(
          tester,
          at: at,
          brightness: Brightness.light,
        );
        await backend.interrupt(DemoWorld.docsPassId);
        await deleteFromItsMenu(tester, DemoWorld.pricingTableId);

        await openNewTeam(tester, 'Empty');
        await tester.tap(inTeamSheet(buttonSaying('Start the team')));
        await settle(tester);
        await letBeatsPass(tester, 1);

        expect(
          (
            opened: openChatOf(tester) == DemoWorld.pricingTableId,
            pricing: onChat('Two layouts are ready'),
          ),
          (opened: false, pricing: 0),
        );
      },
    );

    testWidgets(
      'when Docs pass is interrupted, Pricing table, the last chat the world opened with, is deleted from its menu, '
      'and + is tapped and Check map labels on a phone. sent as its task and five beats pass, '
      "then the new chat answers its own task, with no word of Pricing table's.",
      (tester) async {
        final backend = await showDemo(
          tester,
          at: at,
          brightness: Brightness.light,
        );
        await backend.interrupt(DemoWorld.docsPassId);
        await deleteFromItsMenu(tester, DemoWorld.pricingTableId);

        await tapPlus(tester);
        await sendFromComposer(tester, 'Check map labels on a phone.');
        await letBeatsPass(tester, 5);

        expect(
          (
            answer: onChat('this is as far as I go'),
            pricing: onChat('Two layouts are ready'),
          ),
          (answer: 1, pricing: 0),
        );
      },
    );

    testWidgets(
      "when Docs pass is interrupted, atlas's Legend session is found to bring in, Pricing table, the last chat the world opened with, is deleted from its menu, "
      'and Legend is brought in from Bring in beside + and opened, '
      "then its chat is its own, with no word of Pricing table's.",
      (tester) async {
        final backend = await showDemo(
          tester,
          at: at,
          brightness: Brightness.light,
        );
        await backend.interrupt(DemoWorld.docsPassId);
        backend.found = [
          FoundRepository(
            name: DemoWorld.atlas.name,
            folder: DemoWorld.atlas.folder,
            projectId: DemoWorld.atlas.id,
            agents: [
              FoundAgent(
                kind: AgentKind.claude,
                session: 'legend',
                folder: DemoWorld.atlas.folder,
                title: 'Legend',
                lastActivityAt: at,
                state: FoundState.idle,
                place: FoundPlace.herdr,
                placeName: 'terminal 2',
                seed: 'b7k2',
              ),
            ],
          ),
        ];
        await deleteFromItsMenu(tester, DemoWorld.pricingTableId);

        await tester.tap(railBringIn);
        await letBringInCome(tester);
        await tester.tap(inFoundRow('Legend', find.text('Bring in')));
        await letBringInCome(tester);
        final legend = backend.chats
            .singleWhere((chat) => chat.name == 'Legend')
            .id;
        backend.comeIn(legend);
        await showChat(tester, legend);

        expect(
          (
            opened: openChatOf(tester) == DemoWorld.pricingTableId,
            pricing: onChat('Two layouts are ready'),
          ),
          (opened: false, pricing: 0),
        );
      },
    );

    testWidgets(
      "when Docs pass is interrupted, Search's new thread is started on Which three words are slow?, Search is deleted from its menu, "
      "and Map tiles' new thread is started on Is the cache fixed?, "
      "then Map tiles' thread opens on its own words, with none of Search's thread.",
      (tester) async {
        final backend = await showDemo(
          tester,
          at: at,
          brightness: Brightness.light,
        );
        await backend.interrupt(DemoWorld.docsPassId);
        await showChat(tester, DemoWorld.searchId);
        await startThreadFromItsMenu(tester, 'Which three words are slow?');
        await backToTheChat(tester);
        await deleteFromItsMenu(tester, DemoWorld.searchId);

        await showChat(tester, DemoWorld.mapTilesId);
        await startThreadFromItsMenu(tester, 'Is the cache fixed?');
        // Its agent's answer, which comes in beats, comes in too.
        await letBeatsPass(tester, 2);

        expect(
          (
            own: find
                .textContaining('Is the cache fixed?', findRichText: true)
                .evaluate()
                .isNotEmpty,
            search: find
                .textContaining(
                  'Which three words are slow?',
                  findRichText: true,
                )
                .evaluate()
                .length,
          ),
          (own: true, search: 0),
        );
      },
    );
  });

  test(
    "Given the demo's script, "
    'when every word its agents write is read, '
    'then none holds an address that a web view or a launcher would open.',
    () {
      final turns = [
        ...DemoScript.sends.values,
        ...DemoScript.ends.values,
        ...DemoScript.allowed.values,
        ...DemoScript.denied.values,
        DemoScript.starts(AgentKind.claude),
        DemoScript.starts(AgentKind.codex),
        DemoScript.again(AgentKind.claude),
        DemoScript.again(AgentKind.codex),
      ];

      final words = [
        for (final turn in turns) ...[
          ?turn.thinking,
          for (final call in turn.calls) call.summary,
          turn.reply,
        ],
        for (final settle in DemoScript.settles.values) ...[
          settle.thinking,
          ...settle.replies.values,
        ],
        ...DemoScript.decisionReplies.values,
        ...DemoScript.pageReplies.values,
        DemoScript.noted,
      ];

      expect([
        for (final each in words)
          if (outsideAddress.hasMatch(each)) each,
      ], isEmpty);
    },
  );
}
