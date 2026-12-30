import 'dart:ui' show Color;

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/demo/demo_backend.dart';
import 'package:ruddr_flutter/src/demo/demo_script.dart';
import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart' show Note;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/live_terminal.dart'
    show hasLiveTerminal;

// The demo's agents as their turns meet what else you do (A390, round 2):
// an agent that goes, deleted, archived or paused, ends its turn there; one
// that waits on your Allow? takes no typing, what you send queuing behind
// that turn; your notes on a page get their replies however they reach its
// agent; an answered decision settles a beat later, keeping the chosen
// option's captures alone, and a reply after it leaves it waiting on no
// one; a new chat's title never stands over a name you gave it.

/// Lets [count] beats pass, each step they bring taken.
Future<void> beats(WidgetTester tester, int count) async {
  for (var beat = 0; beat < count; beat++) {
    await tester.pump(DemoBackend.beat);
  }
}

/// How many of [chat]'s agent's messages say [words].
int said(DemoBackend demo, ChatId chat, String words) => demo
    .turnOf(chat)
    .items
    .whereType<AgentMessage>()
    .where((message) => message.text.contains(words))
    .length;

/// How many of [chat]'s agent's calls ran [summary].
int ran(DemoBackend demo, ChatId chat, String summary) => demo
    .turnOf(chat)
    .items
    .whereType<ToolCall>()
    .where((call) => call.summary == summary)
    .length;

/// The words of your messages that wait in [chat]'s agent's queue.
List<String> queuedIn(DemoBackend demo, ChatId chat) => [
  for (final message in demo.turnOf(chat).items.whereType<YourMessage>())
    if (message.queued) message.text,
];

/// The words of your messages that went into [chat]'s agent since its
/// Start fresh's line.
List<String> tookSinceFresh(DemoBackend demo, ChatId chat) => [
  for (final message
      in demo
          .turnOf(chat)
          .items
          .skipWhile((item) => item is! Pause || !item.fresh)
          .whereType<YourMessage>())
    if (!message.queued) message.text,
];

/// [chat]'s row as the demo lists it now.
Chat rowOf(DemoBackend demo, ChatId chat) =>
    demo.chats.singleWhere((row) => row.id == chat);

/// Decision [id]'s row as the demo lists it now.
Decision decisionOf(DemoBackend demo, DecisionId id) =>
    demo.decisions.singleWhere((row) => row.id == id);

void main() {
  group('Given the demo opened at 14:31 on 21 December 2026,', () {
    final at = DateTime(2026, 12, 21, 14, 31);

    testWidgets(
      'when Search is sent Is search fast enough? and And on a phone?, which queues, '
      'and it is deleted a beat later, as it thinks, and four beats pass, '
      'then nothing more is written to it.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.send(DemoWorld.searchId, 'Is search fast enough?');
        await demo.send(DemoWorld.searchId, 'And on a phone?');
        await beats(tester, 1);
        final written = demo.turnOf(DemoWorld.searchId).items.length;

        await demo.deleteChat(DemoWorld.searchId);
        await beats(tester, 4);

        expect(demo.turnOf(DemoWorld.searchId).items, hasLength(written));
      },
    );

    testWidgets(
      'when Search is sent Is search fast enough? and archived a beat later, as it thinks, and three beats pass, '
      'then its command and its reply never come, and it rests.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.send(DemoWorld.searchId, 'Is search fast enough?');
        await beats(tester, 1);

        await demo.archive(DemoWorld.searchId);
        await beats(tester, 3);

        expect(
          (
            command: ran(
              demo,
              DemoWorld.searchId,
              'npm run lint -- src/search',
            ),
            reply: said(demo, DemoWorld.searchId, 'passes its lint'),
            state: rowOf(demo, DemoWorld.searchId).state,
          ),
          (command: 0, reply: 0, state: AgentState.idle),
        );
      },
    );

    testWidgets(
      'when Search is sent Is search fast enough? and started fresh a beat later, as it thinks, and three beats pass, '
      'then its command and its reply never come, and it rests.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.send(DemoWorld.searchId, 'Is search fast enough?');
        await beats(tester, 1);

        await demo.startFresh(DemoWorld.searchId);
        await beats(tester, 3);

        expect(
          (
            command: ran(
              demo,
              DemoWorld.searchId,
              'npm run lint -- src/search',
            ),
            reply: said(demo, DemoWorld.searchId, 'passes its lint'),
            state: rowOf(demo, DemoWorld.searchId).state,
          ),
          (command: 0, reply: 0, state: AgentState.idle),
        );
      },
    );

    testWidgets(
      'when Map tiles, waiting on your Allow? of its tile tests, is started fresh, '
      'then its fresh session waits on no Allow?.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        addTearDown(demo.end);

        await demo.startFresh(DemoWorld.mapTilesId);

        expect(rowOf(demo, DemoWorld.mapTilesId).approvals, isEmpty);
      },
    );

    testWidgets(
      'when Map tiles, waiting on your Allow? of its tile tests, is started fresh, and Undo tapped, '
      'then its Allow? waits again as it did.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        addTearDown(demo.end);
        final waiting = rowOf(demo, DemoWorld.mapTilesId).approvals;

        await demo.startFresh(DemoWorld.mapTilesId);
        await demo.undoFresh(DemoWorld.mapTilesId);

        expect(rowOf(demo, DemoWorld.mapTilesId).approvals, waiting);
      },
    );

    testWidgets(
      'when Map tiles, waiting on your Allow? of its tile tests, is sent Check the old tile cache first., which queues, '
      'and is started fresh and sent Review the new legend., and nine beats pass, '
      'then its fresh agent took Review the new legend. alone.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        addTearDown(demo.end);
        await demo.send(
          DemoWorld.mapTilesId,
          'Check the old tile cache first.',
        );

        await demo.startFresh(DemoWorld.mapTilesId);
        await demo.send(DemoWorld.mapTilesId, 'Review the new legend.');
        await beats(tester, 9);

        expect(tookSinceFresh(demo, DemoWorld.mapTilesId), [
          'Review the new legend.',
        ]);
      },
    );

    testWidgets(
      'when Map tiles, waiting on your Allow? of its tile tests, is sent Check the old tile cache first., which queues, '
      'and is started fresh, and Undo tapped, '
      'then Check the old tile cache first. waits in its queue again as it did.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        addTearDown(demo.end);
        await demo.send(
          DemoWorld.mapTilesId,
          'Check the old tile cache first.',
        );

        await demo.startFresh(DemoWorld.mapTilesId);
        await demo.undoFresh(DemoWorld.mapTilesId);

        expect(queuedIn(demo, DemoWorld.mapTilesId), [
          'Check the old tile cache first.',
        ]);
      },
    );

    testWidgets('when Search is paused, then started fresh, '
        "then its fresh session isn't paused, its agent's terminal there.", (
      tester,
    ) async {
      final demo = DemoBackend(clock: Clock.fixed(at));
      addTearDown(demo.end);

      await demo.pause(DemoWorld.searchId);
      await demo.startFresh(DemoWorld.searchId);

      expect(
        (
          paused: rowOf(demo, DemoWorld.searchId).paused,
          terminal: hasLiveTerminal(rowOf(demo, DemoWorld.searchId)),
        ),
        (paused: false, terminal: true),
      );
    });

    testWidgets('when Search is paused, started fresh, and Undo tapped, '
        'then it stands paused again as it was.', (tester) async {
      final demo = DemoBackend(clock: Clock.fixed(at));
      addTearDown(demo.end);

      await demo.pause(DemoWorld.searchId);
      await demo.startFresh(DemoWorld.searchId);
      await demo.undoFresh(DemoWorld.searchId);

      expect(rowOf(demo, DemoWorld.searchId).paused, isTrue);
    });

    testWidgets(
      'when Search is sent Is search fast enough?, started fresh a beat later, as it thinks, Undo tapped, and three beats pass, '
      'then its command and its reply never come, and it rests.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.send(DemoWorld.searchId, 'Is search fast enough?');
        await beats(tester, 1);

        await demo.startFresh(DemoWorld.searchId);
        await demo.undoFresh(DemoWorld.searchId);
        await beats(tester, 3);

        expect(
          (
            command: ran(
              demo,
              DemoWorld.searchId,
              'npm run lint -- src/search',
            ),
            reply: said(demo, DemoWorld.searchId, 'passes its lint'),
            state: rowOf(demo, DemoWorld.searchId).state,
          ),
          (command: 0, reply: 0, state: AgentState.idle),
        );
      },
    );

    testWidgets(
      'when Search is sent Is search fast enough? and paused a beat later, as it thinks, and three beats pass, '
      'then its command and its reply never come, and it stays paused at rest.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.send(DemoWorld.searchId, 'Is search fast enough?');
        await beats(tester, 1);

        await demo.pause(DemoWorld.searchId);
        await beats(tester, 3);

        expect(
          (
            command: ran(
              demo,
              DemoWorld.searchId,
              'npm run lint -- src/search',
            ),
            reply: said(demo, DemoWorld.searchId, 'passes its lint'),
            paused: rowOf(demo, DemoWorld.searchId).paused,
            state: rowOf(demo, DemoWorld.searchId).state,
          ),
          (command: 0, reply: 0, paused: true, state: AgentState.idle),
        );
      },
    );

    testWidgets(
      'when Map tiles, its Allow? for the tile tests waiting, is sent Check two fractional zoom levels. and four beats pass, '
      'then the message stays queued behind that turn, and its Allow? still waits (SPEC §10).',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));

        await demo.send(
          DemoWorld.mapTilesId,
          'Check two fractional zoom levels.',
        );
        await beats(tester, 4);

        expect(
          (
            queued: demo
                .turnOf(DemoWorld.mapTilesId)
                .items
                .whereType<YourMessage>()
                .singleWhere(
                  (message) =>
                      message.text == 'Check two fractional zoom levels.',
                )
                .queued,
            allows: [
              for (final approval in rowOf(
                demo,
                DemoWorld.mapTilesId,
              ).approvals)
                approval.id,
            ].join(', '),
          ),
          (queued: true, allows: 'tile-tests'),
        );
      },
    );

    testWidgets(
      'when Map tiles, its Allow? for the tile tests waiting, is sent Check two fractional zoom levels., its Allow? is allowed and six beats pass, '
      "then the message goes in after the tile tests' reply, and its agent's answer to it comes after that.",
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.send(
          DemoWorld.mapTilesId,
          'Check two fractional zoom levels.',
        );

        await demo.answer(
          DemoWorld.mapTilesId,
          rowOf(demo, DemoWorld.mapTilesId).approvals.single,
          allow: true,
        );
        await beats(tester, 6);

        expect(
          [
            for (final item in demo.turnOf(DemoWorld.mapTilesId).items)
              switch (item) {
                YourMessage(:final text, :final queued)
                    when text == 'Check two fractional zoom levels.' =>
                  queued ? 'yours, queued' : 'yours',
                AgentMessage(:final text)
                    when text.startsWith('The tile tests pass') =>
                  'the tile tests pass',
                AgentMessage(:final text)
                    when text.startsWith('Every zoom between') =>
                  'every zoom',
                _ => null,
              },
          ].nonNulls,
          ['the tile tests pass', 'yours', 'every zoom'],
        );
      },
    );

    testWidgets(
      "when Onboarding's page's notes go together, Name both files. is written in its note n1, its notes turn to go at once and two beats pass, "
      "then its agent's reply comes in n1's thread.",
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.setPageNotes(DemoWorld.welcomePageId, PageNotes.together);
        await demo.writeInPageNote(
          DemoWorld.welcomePageId,
          'n1',
          'Name both files.',
        );

        await demo.setPageNotes(DemoWorld.welcomePageId, PageNotes.atOnce);
        await beats(tester, 2);

        expect(
          [
            for (final entry
                in demo.pageViewOf(DemoWorld.welcomePageId)!.thread)
              if (entry.kind == PageEntryKind.reply &&
                  (entry.words ?? '').startsWith('Good point'))
                entry.note,
          ],
          ['n1'],
        );
      },
    );

    testWidgets(
      "when Onboarding's page's notes go together, Name both files. is written in its note n1, its notes are sent and two beats pass, "
      "then its agent's reply comes in n1's thread.",
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.setPageNotes(DemoWorld.welcomePageId, PageNotes.together);
        await demo.writeInPageNote(
          DemoWorld.welcomePageId,
          'n1',
          'Name both files.',
        );

        await demo.sendPageNotes(DemoWorld.welcomePageId);
        await beats(tester, 2);

        expect(
          [
            for (final entry
                in demo.pageViewOf(DemoWorld.welcomePageId)!.thread)
              if (entry.kind == PageEntryKind.reply &&
                  (entry.words ?? '').startsWith('Good point'))
                entry.note,
          ],
          ['n1'],
        );
      },
    );

    testWidgets(
      "when Release notes' decision, with captures of A and of B, is answered A and three beats pass, "
      "then its view settles on A, keeping A's capture alone (decisions.md).",
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        final views = <DecisionView>[];
        final watch = demo
            .watchDecision(DemoWorld.releaseNotesLayoutId)
            .listen(views.add);
        addTearDown(watch.cancel);
        await tester.pump();

        await demo.answerDecision(
          DemoWorld.releaseNotesLayoutId,
          version: 1,
          options: ['A'],
        );
        await beats(tester, 3);

        expect(
          (
            settle: views.last.settle?.options.join(', '),
            captures: views.last.captures.join(', '),
          ),
          (settle: 'A', captures: DemoWorld.oneListCapture),
        );
      },
    );

    testWidgets(
      "when Release notes' decision is answered A, Keep the fixes to one line each. is noted on it before it settles, "
      'and five beats pass, '
      'then it stands settled, its reply to the note in its thread, waiting on no one (decisions.md).',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.answerDecision(
          DemoWorld.releaseNotesLayoutId,
          version: 1,
          options: ['A'],
        );

        await demo.noteDecision(
          DemoWorld.releaseNotesLayoutId,
          version: 1,
          pin: 'q',
          text: 'Keep the fixes to one line each.',
        );
        await beats(tester, 5);

        final row = decisionOf(demo, DemoWorld.releaseNotesLayoutId);
        expect(
          (
            state: row.state,
            waitsOn: row.waitsOn,
            replyUnseen: row.replyUnseen,
          ),
          (state: DecisionState.settled, waitsOn: null, replyUnseen: true),
        );
      },
    );

    testWidgets(
      'when a Claude chat is started in atlas on Add a legend to the map., renamed Map on a phone a beat later, and four beats pass, '
      'then it keeps the name you gave it over its title.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        final chat = await demo.launch(
          kind: AgentKind.claude,
          folder: DemoWorld.atlas.folder,
          task: 'Add a legend to the map.',
          seed: 'fresh-chat',
        );
        await beats(tester, 1);

        await demo.rename(chat, 'Map on a phone');
        await beats(tester, 4);

        expect(
          (
            name: rowOf(demo, chat).name,
            answered: said(demo, chat, 'I have looked around the project'),
          ),
          (name: 'Map on a phone', answered: 1),
        );
      },
    );

    testWidgets(
      'when a Claude chat is started in atlas on Add a legend to the map., named Legend, and five beats pass, '
      'then its agent answers its task, as a chat you left unnamed, and it keeps the name Legend.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));

        final chat = await demo.launch(
          kind: AgentKind.claude,
          folder: DemoWorld.atlas.folder,
          task: 'Add a legend to the map.',
          seed: 'fresh-chat',
          name: 'Legend',
        );
        await beats(tester, 5);

        expect(
          (
            name: rowOf(demo, chat).name,
            answered: said(demo, chat, 'I have looked around the project'),
          ),
          (name: 'Legend', answered: 1),
        );
      },
    );

    testWidgets(
      'when Pricing table is deleted, a Claude chat is started in atlas on Check map labels on a phone. and six beats pass, '
      "then the new chat answers that task, titled from it, with none of Pricing table's thread.",
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.deleteChat(DemoWorld.pricingTableId);

        final chat = await demo.launch(
          kind: AgentKind.claude,
          folder: DemoWorld.atlas.folder,
          task: 'Check map labels on a phone.',
          seed: 'map-labels',
        );
        await beats(tester, 6);

        expect(
          (
            name: rowOf(demo, chat).name,
            answered: said(demo, chat, 'I have looked around the project'),
            pricing: said(demo, chat, 'layouts'),
          ),
          (name: 'Check map labels on a phone', answered: 1, pricing: 0),
        );
      },
    );

    testWidgets(
      'when Release notes is deleted, its decision, which tide keeps, is answered A and three beats pass, '
      'then the answer is taken, and the decision, its agent gone, waits on it unsettled.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.deleteChat(DemoWorld.releaseNotesId);

        await demo.answerDecision(
          DemoWorld.releaseNotesLayoutId,
          version: 1,
          options: ['A'],
        );
        await beats(tester, 3);

        final row = decisionOf(demo, DemoWorld.releaseNotesLayoutId);
        expect(
          (state: row.state, waitsOn: row.waitsOn),
          (state: DecisionState.waiting, waitsOn: WaitsOn.agent),
        );
      },
    );

    testWidgets(
      'when harbor is deleted, its Search at work on Is it fast?, and three beats pass, '
      "then its chats, its decision and its review are gone, and atlas's and tide's stay.",
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.send(DemoWorld.searchId, 'Is it fast?');

        await demo.deleteProject(DemoWorld.harbor.id);
        await beats(tester, 3);

        expect(
          {
            'projects': demo.projects.map((each) => each.name).join(', '),
            'chats': {for (final chat in demo.chats) chat.project},
            'decisions': {for (final each in demo.decisions) each.project},
            'pages': {for (final each in demo.agentPages) each.project},
          },
          {
            'projects': 'atlas, tide',
            'chats': {'atlas', 'tide'},
            'decisions': {DemoWorld.tide.id},
            'pages': {DemoWorld.atlas.id},
          },
        );
      },
    );

    testWidgets(
      'when a note is kept in harbor and one in atlas, and harbor is deleted, '
      "then harbor's note is gone, and atlas's stays.",
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.saveNote(
          Note(id: 'crane', project: DemoWorld.harbor.id, text: 'The crane.'),
        );
        await demo.saveNote(
          Note(id: 'roads', project: DemoWorld.atlas.id, text: 'The roads.'),
        );

        await demo.deleteProject(DemoWorld.harbor.id);
        final harbors = await demo.notes(DemoWorld.harbor.id);
        final atlass = await demo.notes(DemoWorld.atlas.id);

        expect(
          (
            harbor: harbors.length,
            atlas: atlass.map((note) => note.text).join(', '),
          ),
          (harbor: 0, atlas: 'The roads.'),
        );
      },
    );

    test(
      'when tide is deleted, and a project is made in its folder again, '
      "then the folder was still there, and the new one has its files and none of tide's work.",
      () async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.deleteProject(DemoWorld.tide.id);

        final made = await demo.makeProject(
          DemoWorld.tide.folder,
          name: 'tide',
          colour: const Color(0xFF2E7D5B),
        );
        final worktree = (await demo.filesWorktrees(made.id)).single;
        final work = await demo
            .watchWork(made.id)
            .first
            .timeout(const Duration(seconds: 10));

        expect(
          (
            foldersMade: demo.foldersMade.length,
            itself: made.id == DemoWorld.tide.id,
            files: worktree.path,
            answers: worktree.answers,
            work: work.rows.length,
          ),
          (
            foldersMade: 0,
            itself: false,
            files: DemoWorld.tide.folder,
            answers: null,
            work: 0,
          ),
        );
      },
    );

    test(
      'when tide, the last made, is deleted, and a project is made in another folder, '
      "then it has none of tide's files and none of its work.",
      () async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.deleteProject(DemoWorld.tide.id);

        final made = await demo.makeProject(
          '/work/quay',
          name: 'quay',
          colour: const Color(0xFF2E7D5B),
          makeFolder: true,
        );
        final worktrees = await demo.filesWorktrees(made.id);
        final work = await demo
            .watchWork(made.id)
            .first
            .timeout(const Duration(seconds: 10));

        expect(
          (worktrees: worktrees.length, work: work.rows.length),
          (worktrees: 0, work: 0),
        );
      },
    );

    testWidgets(
      'when harbor is archived, its Docs pass at work, reopened, Is it fast? sent to Search, and five beats pass, '
      'then both its chats are back, and Search has its answer.',
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.archiveProject(DemoWorld.harbor.id);
        final away = [
          for (final chat in demo.chats)
            if (chat.archived && chat.projectId == DemoWorld.harbor.id)
              chat.name,
        ].join(', ');

        await demo.reopenProject(DemoWorld.harbor.id);
        await demo.send(DemoWorld.searchId, 'Is it fast?');
        await beats(tester, 5);

        expect(
          (
            away: away,
            docsPassAway: rowOf(demo, DemoWorld.docsPassId).archived,
            searchAway: rowOf(demo, DemoWorld.searchId).archived,
            answered: said(
              demo,
              DemoWorld.searchId,
              DemoScript.sends[DemoWorld.searchId]!.reply,
            ),
          ),
          (
            away: 'Docs pass, Search',
            docsPassAway: false,
            searchAway: false,
            answered: 1,
          ),
        );
      },
    );

    testWidgets(
      'when Onboarding is sent Is the page ready to ship?, then /goal Verify the matcher on a phone., which queues, and seven beats pass, '
      "then the goal goes in after the turn, under its goal's line.",
      (tester) async {
        final demo = DemoBackend(clock: Clock.fixed(at));
        await demo.send(DemoWorld.onboardingId, 'Is the page ready to ship?');

        await demo.send(
          DemoWorld.onboardingId,
          '/goal Verify the matcher on a phone.',
        );
        await beats(tester, 7);

        final goal = demo
            .turnOf(DemoWorld.onboardingId)
            .items
            .whereType<YourMessage>()
            .singleWhere(
              (message) => message.text == 'Verify the matcher on a phone.',
            );
        expect(
          (queued: goal.queued, goal: goal.goal?.step),
          (queued: false, goal: GoalStep.started),
        );
      },
    );
  });
}
