import 'package:flutter/widgets.dart' show MatrixUtils;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/message_words.dart' show messageWordsOf;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/named_file.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/model/routine.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show QuotableWords;
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/widgets/marked_words.dart';

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show showDecision;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart' show MadeUp;
import '../support/issue_threads.dart' show backendSaying, openLocalDatabase;
import '../support/motion.dart';
import '../support/named_files.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/quiet_fixtures.dart';
import '../support/routines.dart';
import '../support/routines_fixtures.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'message_boxes_test.dart' show showS25;
import 'named_files_test.dart' show runsFile;

// Every place that draws a chat's words draws the files they name as chips (A529):
// its threads, a page's notes, a decision's text, its state, its routines
// and its runs, each asking for its own chat; GitHub's words draw none.

/// What `tide.dart` names, wherever a chat says it.
final named = {
  'tide.dart': NamedFile([NamedFilesPage.file('lib/tide.dart')]),
};

void main() {
  readsSemantics();

  testWidgets("Given a thread of Design pages' whose answer names tide.dart, "
      'when the thread is opened beside the chat, '
      'then tide.dart is a chip.', (tester) async {
    final thread = CodeFiles.macNote;
    final backend = CodeFiles.backend(
      chats: CodeWork.chats,
      worktrees: CodeFiles.worktrees,
      files: CodeFiles.files,
      notes: [thread],
      said: {
        thread.id: [
          CodeFiles.macNoteWords,
          AgentMessage(
            id: 'thread:51:a1',
            at: DateTime(2026, 11, 19, 15, 44),
            messageId: 'thread:51:a1',
            text: 'It says so now, in `tide.dart`.',
          ),
        ],
      },
    )..filesNamedIn[thread.chat] = named;
    await startOnKestrel(tester, backend, frame: FakeFrame());
    await showChat(tester, thread.chat);

    containerOf(
      tester,
    ).read(sidePanelProvider.notifier).openThread(thread.chat, thread.id);
    await letPageSettle(tester);

    expect(fileChip('tide.dart'), findsOneWidget);
  });

  testWidgets(
    "Given a thread of Design pages' on words of an answer that name gateway.dart among them, "
    'when the thread is opened beside the chat, '
    "then its mark stands under those words, from the first to the last, gateway.dart's chip among them.",
    (tester) async {
      const words = 'socket_path.dart:9. gateway.dart keeps the error';
      final thread = ChatThread(
        id: const ChatThreadId(52),
        chat: NamedFilesPage.chat,
        number: 4,
        topic: 'Who keeps it',
        openedAt: DateTime(2026, 11, 6, 15, 40),
        lastAt: DateTime(2026, 11, 6, 15, 40),
        yoursIn: true,
        fromItem: NamedFilesPage.answered.id,
        fromAt: NamedFilesPage.answered.at,
        words: QuotedWords(
          text: words,
          start: messageWordsOf(NamedFilesPage.answer).indexOf(words),
        ),
      );
      await startOnKestrel(
        tester,
        NamedFilesPage.backend(notes: [thread]),
        frame: FakeFrame(),
      );
      await showChat(tester, thread.chat);

      containerOf(
        tester,
      ).read(sidePanelProvider.notifier).openThread(thread.chat, thread.id);
      await letPageSettle(tester);

      final mark = tester.renderObject<RenderMarkedWords>(
        find.descendant(
          of: find.byWidgetPredicate(
            (widget) =>
                widget is QuotableWords &&
                widget.item == NamedFilesPage.answered.id,
          ),
          matching: find.byType(MarkedWords),
        ),
      );
      final marked = [
        for (final box in mark.marked)
          MatrixUtils.transformRect(mark.getTransformTo(null), box),
      ];
      expect(
        [
          for (final part in [
            'socket_path.dart:9',
            'gateway.dart',
            'keeps the error',
          ])
            marked.any((box) => box.inflate(1).overlaps(wordsAt(tester, part))),
        ],
        [true, true, true],
      );
    },
  );

  testWidgets(
    "Given a page of Design pages' whose note's answer names tide.dart, "
    'when the note is opened, '
    'then tide.dart is a chip.',
    (tester) async {
      final backend = PagesPage.backend(
        view: AgentPageView(
          page: PagesPage.id,
          version: 1,
          file: PagesPage.file,
          thread: [
            PagesPage.note,
            PageEntry(
              kind: PageEntryKind.reply,
              at: DateTime(2026, 11, 6, 14, 3),
              id: 'n2',
              note: 'n1',
              words: 'It is drawn from `tide.dart`.',
            ),
          ],
        ),
      )..filesNamedIn[PagesPage.chat.id] = named;
      await startOnKestrel(tester, backend, frame: FakeFrame());

      await openPageIn(tester, shows: const PageNoteShows('n1'));

      expect(fileChip('tide.dart'), findsOneWidget);
    },
  );

  group(
    "Given a decision of Design pages' whose context names gateway.dart,",
    () {
      late FakeBackend backend;

      setUp(() {
        final decision = DecisionsPage.p8;
        backend = NamedFilesPage.backend(
          decisions: [decision],
          views: {
            decision.id: DecisionView(
              version: 1,
              blocks: const [
                DecisionBlock(id: 'q', text: 'Where do captures open?'),
                DecisionBlock(
                  id: 'ctx',
                  text: 'Today, as `gateway.dart` says.',
                ),
                DecisionBlock(id: 'A', title: 'Docked', text: 'In the panel.'),
                DecisionBlock(id: 'B', title: 'Apart', text: 'In a window.'),
              ],
            ),
          },
        );
      });

      testWidgets('when the decision is opened, '
          'then gateway.dart is a chip.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        expect(fileChip('gateway.dart'), findsOneWidget);
      });

      testWidgets('when gateway.dart is clicked, '
          "then the file's ‹ says Back to P8.", (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await clickFileChip(tester, 'gateway.dart');
        await letPageSettle(tester);

        expect(
          tester
              .widget<BackButtonGhost>(
                inFilesCode(find.byType(BackButtonGhost)),
              )
              .label,
          'Back to P8',
        );
      });
    },
  );

  testWidgets(
    "Given Round 2's state, whose S25 has a line that names tide.dart, "
    'when S25 is opened in it, '
    'then tide.dart is a chip.',
    (tester) async {
      final backend = QuietPage.backend(
        chats: QuietPage.alone(QuietPage.chatsAtRest),
      )..filesNamedIn[QuietPage.round2.id] = named;
      final state = backend.stateOf(QuietPage.round2.id);
      backend.tellState(
        QuietPage.round2.id,
        state.copyWith(
          blocks: [
            for (final block in state.blocks)
              block.id == 's25'
                  ? StateBlock(
                      id: block.id,
                      title: block.title,
                      members: block.members,
                      changedAt: block.changedAt,
                      kind: block.kind,
                      version: 90,
                      lines: [
                        StateLine(
                          version: 90,
                          text: 'Its test is in `tide.dart`',
                          at: QuietPage.at(17, 5),
                        ),
                      ],
                    )
                  : block,
          ],
        ),
      );

      await showS25(tester, backend);

      expect(fileChip('tide.dart'), findsWidgets);
    },
  );

  testWidgets(
    "Given a routine of Marketing's whose instructions name tide.dart, "
    'when the routine is opened, '
    'then tide.dart is a chip.',
    (tester) async {
      final chat = RoutinesPage.marketing.id;
      final backend = RoutinesPage.backend()..filesNamedIn[chat] = named;
      await startOnRoutines(
        tester,
        backend,
        chat: chat,
        at: RoutinesPage.drawnAt,
      );
      backend.tellRoutine(
        Routine(
          id: RoutinesPage.posts.id,
          chat: chat,
          name: RoutinesPage.posts.name,
          instructions: 'Read `tide.dart`, then write the posts.',
          runs: RoutinesPage.posts.runs,
        ),
      );
      await letRoutines(tester);

      containerOf(tester)
          .read(sidePanelProvider.notifier)
          .showRoutines(chat, name: RoutinesPage.posts.name);
      await letRoutines(tester);

      expect(fileChip('tide.dart'), findsOneWidget);
    },
  );

  testWidgets(
    "Given a report of Brief's in Design pages' thread that names tide.dart, a file Brief knows, "
    'when the report is opened in its run, '
    'then tide.dart is a chip.',
    (tester) async {
      final backend = NamedFilesPage.backend(
        items: [
          NamedFilesPage.asked,
          FromAgent(
            id: 'mac-report',
            at: DateTime(2026, 11, 6, 15, 31),
            text: 'The path comes from `tide.dart`.\n\nIt throws there.',
            terminal: 't9',
            chat: CodeWork.brief.id,
          ),
          ToolCall(
            id: 'mac-read',
            at: DateTime(2026, 11, 6, 15, 31),
            name: 'Read',
            summary: '/tmp/notes.txt',
            files: const ['/tmp/notes.txt'],
          ),
          NamedFilesPage.answered,
        ],
        named: const {},
      )..filesNamedIn[CodeWork.brief.id] = named;
      await startOnKestrel(tester, backend, frame: FakeFrame());
      await showChat(tester, NamedFilesPage.chat);
      await letPageSettle(tester);
      await tester.tap(runsFile('notes.txt'));
      await settle(tester);

      await tester.tap(find.text('From Brief'));
      await settle(tester);

      expect(fileChip('tide.dart'), findsOneWidget);
    },
  );

  testWidgets(
    "Given a comment on GitHub that names tide.dart in harbor's #6150, "
    'when the issue is opened, '
    'then nothing asks what its words name.',
    (tester) async {
      final backend = backendSaying(
        'It fails in `tide.dart`.',
        chat: MadeUp.ship.id,
      );

      await openLocalDatabase(tester, backend);

      expect([
        for (final (_, texts) in backend.filesNamedAsked)
          for (final words in texts)
            if (words.contains('tide.dart')) words,
      ], isEmpty);
    },
  );
}
