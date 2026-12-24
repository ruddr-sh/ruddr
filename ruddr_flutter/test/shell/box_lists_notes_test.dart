import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/shell/file_threads.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/calls.dart' show containerOf;
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/app.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../support/work_fixtures.dart';
import 'box_lists_test.dart' show clickSend;
import 'chat_threads_test.dart' show fieldIn;
import 'files_test.dart' show ctrlClickLine, showKestrelFiles, socketPathRows;
import 'page_answers_test.dart' show editBox;
import 'page_note_images_test.dart' show n5Edit, n5Words, showN4;

// Whose lists a note's box opens (shortcuts.md, *Whose lists*; design page
// 39, 3; A175): those of the agent of the chat that answers it, redrawn as
// another chat is picked, and `$` waits while none answers; and the chips
// a note's or a thread's words carry to the server.

/// The Optimizer, as Files' fixtures have it, on Codex.
final optimizerOnCodex = Chat(
  id: CodeWork.optimizer.id,
  name: CodeWork.optimizer.name,
  project: CodeWork.optimizer.project,
  projectId: CodeWork.optimizer.projectId,
  palette: CodeWork.optimizer.palette,
  folder: CodeWork.optimizer.folder,
  latest: CodeWork.optimizer.latest,
  latestAt: CodeWork.optimizer.latestAt,
  seed: CodeWork.optimizer.seed,
  agentId: CodeWork.optimizer.agentId,
  kind: AgentKind.codex,
);

/// Writes [text] in the new note's box, its caret at its end, and lets what
/// it opens come to rest.
Future<void> typeInNote(WidgetTester tester, String text) async {
  await tester.enterText(newNoteBox, text);
  await settle(tester);
}

/// Picks [chat] to answer the new note, from its card's answers line.
Future<void> pickToAnswer(WidgetTester tester, String chat) async {
  await tester.tap(
    find.descendant(of: newNoteCard, matching: find.byType(AnswersLine)),
  );
  await letPageSettle(tester);
  await tester.tap(find.widgetWithText(MenuItem, chat));
  await letPageSettle(tester);
}

/// Starts the app on [backend] with [chat]'s Files door on [worktree], and
/// opens [chat].
Future<void> showWithDoorOn(
  WidgetTester tester,
  FakeBackend backend, {
  required ChatId chat,
  required String worktree,
}) async {
  await pumpApp(tester, backend: backend);
  containerOf(tester)
      .read(
        filesPlaceProvider((project: Projects.kestrel.id, chat: chat)).notifier,
      )
      .pick(worktree);
  await showChat(tester, chat);
}

void main() {
  readsSemantics();

  group(
    "Given kestrel's Files on the desktop with socket_path.dart open, Design pages answering there on Claude Code, which lists simplify, and the Optimizer on Codex, which lists review-agent, skill-creator and test,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            CodeFiles.backend(
                chats: [
                  for (final chat in CodeWork.chats)
                    chat.id == optimizerOnCodex.id ? optimizerOnCodex : chat,
                ],
                worktrees: CodeFiles.worktrees,
                files: CodeFiles.files,
              )
              ..shortcuts = {
                CodeWork.designPages.id: ShortcutsPage.claudeLists,
                optimizerOnCodex.id: ShortcutsPage.codexLists,
              },
      );

      testWidgets(
        r'when a note is opened on line 4, the Optimizer picked to answer it, and $ written in it, '
        "then its list shows Codex's skills, review-agent, skill-creator and test.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);
          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );
          await pickToAnswer(tester, 'Optimizer');

          await typeInNote(tester, r'Check this with $');

          expect(namesListed(tester), [
            'review-agent',
            'skill-creator',
            'test',
          ]);
        },
      );

      testWidgets(
        r'when a note is opened on line 4, the simplify chip picked in it from $sim, and the Optimizer then picked to answer it, '
        'then the simplify chip is drawn muted, Codex listing no simplify.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);
          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );
          await typeInNote(tester, r'Check this with $sim');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);

          await pickToAnswer(tester, 'Optimizer');

          expect(picksMutedIn(tester, newNoteCard), [(r'$simplify', true)]);
        },
      );

      testWidgets(
        r'when a note is opened on line 4, the simplify chip picked in it from $sim, first written after it, and the note sent with Send, '
        r'then Design pages gets the note as you would type it, Check this with $simplify first, and the simplify chip where $simplify stands.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);
          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );
          await typeInNote(tester, r'Check this with $sim');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);
          await writeAfter(tester, newNoteBox, 'first');

          await tester.tap(
            find.descendant(
              of: newNoteCard,
              matching: find.bySemanticsLabel('Send'),
            ),
          );
          await letPageSettle(tester);

          expect(
            [
              backend.filesNotes.single.text,
              backend.chipsSent.single.$1,
              ...backend.chipsSent.single.$2,
            ],
            [
              r'Check this with $simplify first',
              CodeWork.designPages.id,
              const MessageChip(
                kind: ChipKind.skill,
                start: 16,
                end: 25,
                value: 'simplify',
              ),
            ],
          );
        },
      );

      testWidgets(
        'when a note is opened on line 4, the Optimizer picked to answer it, socket_path.dart picked in it from Compare #socket_path, and the note sent with Send, '
        "then the Optimizer, which works in its own worktree, gets its chip as its absolute path in kestrel's main worktree.",
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);
          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );
          await pickToAnswer(tester, 'Optimizer');
          await typeInNote(tester, 'Compare #socket_path');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);

          await tester.tap(
            find.descendant(
              of: newNoteCard,
              matching: find.bySemanticsLabel('Send'),
            ),
          );
          await letPageSettle(tester);

          expect(
            [
              backend.chipsSent.single.$1,
              backend.chipsSent.single.$2.single.value,
            ],
            [
              optimizerOnCodex.id,
              '${CodeFiles.kestrel}/${CodeFiles.socketPath}',
            ],
          );
        },
      );
    },
  );

  group(
    "Given kestrel's Files on the desktop with socket_path.dart open, the Optimizer on Codex, which lists review-agent, and Design pages on Claude Code, whose lists haven't come yet,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeFiles.backend(
          chats: [
            for (final chat in CodeWork.chats)
              chat.id == optimizerOnCodex.id ? optimizerOnCodex : chat,
          ],
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        )..shortcuts = {optimizerOnCodex.id: ShortcutsPage.codexLists},
      );

      testWidgets(
        r'when a note is opened on line 4, the Optimizer picked to answer it, review-agent picked in it from $rev, Design pages then picked, and Send clicked, '
        'then nothing goes yet, Claude Code not having said whether it lists review-agent.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);
          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );
          await pickToAnswer(tester, 'Optimizer');
          await typeInNote(tester, r'Check this with $rev');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);
          await pickToAnswer(tester, 'Design pages');

          await tester.tap(
            find.descendant(
              of: newNoteCard,
              matching: find.bySemanticsLabel('Send'),
            ),
          );
          await letPageSettle(tester);

          expect(backend.filesNotes, isEmpty);
        },
      );

      testWidgets(
        r'when a note is opened on line 4, the Optimizer picked to answer it, review-agent picked in it from $rev, first written after it, Design pages then picked, its lists come, and Send clicked, '
        r'then Design pages gets review-agent as your words, Check this with $review-agent first, with no chip, Claude Code listing none.',
        (tester) async {
          await showKestrelFiles(tester, backend);
          await openInTree(tester, socketPathRows);
          await ctrlClickLine(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
          );
          await pickToAnswer(tester, 'Optimizer');
          await typeInNote(tester, r'Check this with $rev');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);
          await writeAfter(tester, newNoteBox, 'first');
          await pickToAnswer(tester, 'Design pages');
          backend.shortcuts = {
            optimizerOnCodex.id: ShortcutsPage.codexLists,
            CodeWork.designPages.id: ShortcutsPage.claudeLists,
          };
          await letPageSettle(tester);

          await tester.tap(
            find.descendant(
              of: newNoteCard,
              matching: find.bySemanticsLabel('Send'),
            ),
          );
          await letPageSettle(tester);

          expect(
            [
              for (final note in backend.filesNotes) note.text,
              backend.chipsSent.length,
            ],
            [r'Check this with $review-agent first', 0],
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages with its threads, on Claude Code, which lists simplify, '
    r"when A context with no window's line is clicked, and a reply with the simplify chip picked from Try $sim, then here written after it, sent from its card's box, "
    r'then the reply goes to the thread as you would type it, Try $simplify here, with the simplify chip where $simplify stands.',
    (tester) async {
      final backend = Threaded.backend()
        ..shortcuts = {Threaded.chat.id: ShortcutsPage.claudeLists};
      await startThreaded(tester, backend);
      await tapThenSettle(tester, lineOf(Threaded.context));

      final box = fieldIn(cardOf(Threaded.context));
      await tester.enterText(box, r'Try $sim');
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      await writeAfter(tester, box, 'here');
      await ctrlEnter(tester);
      await settle(tester);

      expect(
        [
          backend.threadWrites.single.$2,
          backend.chipsSent.single.$1,
          ...backend.chipsSent.single.$2,
        ],
        [
          r'Try $simplify here',
          Threaded.context.id,
          const MessageChip(
            kind: ChipKind.skill,
            start: 4,
            end: 13,
            value: 'simplify',
          ),
        ],
      );
    },
  );

  testWidgets(
    "Given kestrel's Files on the desktop with Ruddr's review of A117 picked, where no chat works, and its socket_path.dart open, "
    r'when a note is opened on line 4 and $ written in it, '
    'then its list says the skills come with the chat that answers, # and @ working now.',
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [
          CodeFiles.dart(
            CodeFiles.socketPath,
            CodeFiles.socketPathText,
            worktree: CodeFiles.review,
          ),
        ],
      );
      await showKestrelFiles(tester, backend);
      containerOf(tester)
          .read(
            filesPlaceProvider((
              project: Projects.kestrel.id,
              chat: null,
            )).notifier,
          )
          .pick(CodeFiles.review);
      await letPageSettle(tester);
      await openFileInFiles(tester, CodeFiles.socketPath);
      await ctrlClickLine(
        tester,
        'String hcSocketPath(Map<String, String> environment) {',
      );

      await typeInNote(tester, r'Check this with $');

      expect(linesListed(tester), [
        'SKILLS',
        r'$',
        'They come with the chat that answers',
        'Pick it below. # and @ work now.',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's Files on the desktop with Ruddr's review of A117 picked, where no chat works, and its socket_path.dart open, "
    r'when a note is opened on line 4, $ written in it and Escape pressed, '
    'then the line saying the skills come with the chat that answers closes, and the note stays with its words.',
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [
          CodeFiles.dart(
            CodeFiles.socketPath,
            CodeFiles.socketPathText,
            worktree: CodeFiles.review,
          ),
        ],
      );
      await showKestrelFiles(tester, backend);
      containerOf(tester)
          .read(
            filesPlaceProvider((
              project: Projects.kestrel.id,
              chat: null,
            )).notifier,
          )
          .pick(CodeFiles.review);
      await letPageSettle(tester);
      await openFileInFiles(tester, CodeFiles.socketPath);
      await ctrlClickLine(
        tester,
        'String hcSocketPath(Map<String, String> environment) {',
      );
      await typeInNote(tester, r'Check this with $');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(
        [
          mentionList.evaluate().length,
          tester.widget<EditableText>(newNoteBox).controller.text,
        ],
        [0, r'Check this with $'],
      );
    },
  );

  group(
    "Given Design pages open on the desktop, which works in kestrel, and its Files door on Ruddr's review of A117, which holds socket_wait.dart,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [
            CodeFiles.dart(CodeFiles.socketPath, CodeFiles.socketPathText),
            CodeFiles.dart(
              'ruddr_server/lib/src/hc/socket_wait.dart',
              'void waitForSocket() {}\n',
              worktree: CodeFiles.review,
            ),
          ],
        );
      });

      testWidgets(
        'when #socket is written in its composer, '
        "then the list shows the review's socket_wait.dart, as the door reads it, not kestrel's socket_path.dart.",
        (tester) async {
          await showWithDoorOn(
            tester,
            backend,
            chat: CodeWork.designPages.id,
            worktree: CodeFiles.review,
          );

          await writeInComposer(tester, '#socket');
          await settle(tester);

          expect(namesListed(tester), [
            'ruddr_server/lib/src/hc/socket_wait.dart',
          ]);
        },
      );

      testWidgets(
        'when socket_wait.dart is picked from Read #socket_wait and the message sent, '
        "then the server gets its chip as the file's whole path in the review, since its agent reads a path from kestrel.",
        (tester) async {
          await showWithDoorOn(
            tester,
            backend,
            chat: CodeWork.designPages.id,
            worktree: CodeFiles.review,
          );
          await writeInComposer(tester, 'Read #socket_wait');
          await settle(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);

          await clickSend(tester);

          expect(
            backend.chipsSent.single.$2.single.value,
            '${CodeFiles.review}/ruddr_server/lib/src/hc/socket_wait.dart',
          );
        },
      );

      testWidgets(
        'when socket_wait.dart is picked from Read #socket_wait, '
        "then the composer's chip shows its path in the review, which kestrel's worktree holds too.",
        (tester) async {
          await showWithDoorOn(
            tester,
            backend,
            chat: CodeWork.designPages.id,
            worktree: CodeFiles.review,
          );
          await writeInComposer(tester, 'Read #socket_wait');
          await settle(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);

          expect(picksIn(tester, composerField), [
            '#ruddr_server/lib/src/hc/socket_wait.dart',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open on the desktop, which works in kestrel, its message sent with kestrel's socket_path.dart picked from Read #socket_path, "
    "when its Files door is switched to Ruddr's review of A117, which doesn't hold socket_path.dart, "
    'then your bubble still draws socket_path.dart as its chip.',
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [
          CodeFiles.dart(CodeFiles.socketPath, CodeFiles.socketPathText),
          CodeFiles.dart(
            'README.md',
            'Review notes',
            worktree: CodeFiles.review,
          ),
        ],
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, CodeWork.designPages.id);
      await writeInComposer(tester, 'Read #socket_path');
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      await clickSend(tester);

      containerOf(tester)
          .read(
            filesPlaceProvider((
              project: Projects.kestrel.id,
              chat: CodeWork.designPages.id,
            )).notifier,
          )
          .pick(CodeFiles.review);
      await settle(tester);

      expect(picksIn(tester, find.byType(ThreadView)), [
        '#${CodeFiles.socketPath}',
      ]);
    },
  );

  testWidgets(
    "Given the page's n4 open, your write n5 in it waiting for Send notes, the README.md file picked in it on another device, "
    'when n5 is edited, please. written after its words and kept, '
    'then the edit goes with the README.md chip where it stood.',
    (tester) async {
      const chip = MessageChip(
        kind: ChipKind.file,
        start: n5Words.length + 1,
        end: n5Words.length + 11,
        value: 'README.md',
      );
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: AgentPageView(
          page: PagesPage.id,
          version: 1,
          file: PagesPage.file,
          thread: [
            PagesPage.note,
            PagesPage.reply,
            PagesPage.addIt,
            PagesPage.n4,
            PageEntry(
              kind: PageEntryKind.write,
              id: 'n5',
              note: 'n4',
              at: PagesPage.n4More.at,
              words: '$n5Words #README.md',
              chips: const [chip],
            ),
          ],
        ),
        questions: [PagesPage.p9],
      );
      await showN4(tester, backend);
      await tester.tap(n5Edit);
      await letPageSettle(tester);
      await writeAfter(tester, editBox, 'please.');

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await letPageSettle(tester);

      expect(
        [
          for (final (_, _, words) in backend.pageNotesEdited) words,
          for (final (_, chips) in backend.chipsSent) ...chips,
        ],
        ['$n5Words #README.md please.', chip],
      );
    },
  );
}
