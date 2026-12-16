import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/files_fixtures.dart';
import '../support/mention_fixtures.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/shortcuts.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../support/work_fixtures.dart';
import 'box_lists_notes_test.dart'
    show optimizerOnCodex, pickToAnswer, typeInNote;
import 'chat_threads_test.dart' show fieldIn;
import 'files_test.dart' show ctrlClickLine, showKestrelFiles, socketPathRows;
import 'mention_picker_test.dart' show showDesignPages, writeAndSettle;
import 'page_pane_test.dart' show pageWords, ruleClicked;

// Where the list a box opens stands (mentions.md, *One box*; A281): over the
// mark it lists for, @, `$`, `/` or `#`, as it stands over a box whose words
// start with it, its start as far before the mark as the box's start is
// before its words; so over a one-line box whose words start with it, where
// it always stood, and in a tall box over the line you write on. With no
// room over that line, it opens under it (L166). The phone's stands over
// its whole box, as wide as it, as it always did.

/// Where the caret stands before [offset] of [field]'s words, on the screen.
Rect caretBefore(WidgetTester tester, Finder field, int offset) {
  final words = tester.state<EditableTextState>(field).renderEditable;
  final caret = words.getLocalRectForCaret(TextPosition(offset: offset));
  return words.localToGlobal(caret.topLeft) & caret.size;
}

/// The box whose field is [field].
Finder boxOf(Finder field) =>
    find.ancestor(of: field, matching: find.byType(MessageBox)).first;

/// The new note's box, its field [newNoteBox].
Finder get noteBox => boxOf(newNoteBox);

/// Whether the list's foot stands over the line of [field]'s words that
/// holds [mark], under the top of the line before it.
bool overItsLine(WidgetTester tester, Finder field, int mark) {
  final words = tester.widget<EditableText>(field).controller.text;
  final foot = tester.getRect(mentionList).bottom;
  return caretBefore(tester, field, words.lastIndexOf('\n', mark)).top < foot &&
      foot <= caretBefore(tester, field, mark).top;
}

/// How the list stands against the mark at [mark] of [field]'s words, in
/// [box]: whether its foot is over the mark's line ([overItsLine]), and
/// under the box's top; and whether it spans the mark, kept inside the
/// window as it is.
({bool overLine, bool underTop, bool overMark}) standsAt(
  WidgetTester tester, {
  required Finder field,
  required Finder box,
  required int mark,
}) {
  final list = tester.getRect(mentionList);
  final at = caretBefore(tester, field, mark);
  return (
    overLine: overItsLine(tester, field, mark),
    underTop: list.bottom > tester.getRect(box).top,
    overMark: list.left <= at.left && at.right <= list.right,
  );
}

/// How far the list's start is before the mark at [mark] of [field]'s
/// words.
String listBefore(WidgetTester tester, Finder field, int mark) =>
    (caretBefore(tester, field, mark).left - tester.getRect(mentionList).left)
        .toStringAsFixed(1);

/// As many words `the ` as fill the open chat's composer's first line but
/// for [end] and a little room after it, so that [end] ends that line.
String fillingLineBefore(WidgetTester tester, String end) {
  final field = tester.state<EditableTextState>(composerField).renderEditable;
  final style = tester.widget<EditableText>(composerField).style;
  double widthOf(String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  final count = ((field.size.width - widthOf(end) - 18) / widthOf('the '))
      .floor();
  return 'the ' * count;
}

/// How far [box]'s start is before its [field]'s words.
String boxBefore(WidgetTester tester, Finder field, Finder box) =>
    (caretBefore(tester, field, 0).left - tester.getRect(box).left)
        .toStringAsFixed(1);

void main() {
  group(
    "Given kestrel's Files on the desktop with socket_path.dart open, a note opened on its line 4, the Optimizer on Codex answering it, which lists review-agent, skill-creator and test,",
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

      /// Opens the note on socket_path.dart's line 4, the Optimizer
      /// answering it.
      Future<void> openNote(WidgetTester tester) async {
        await showKestrelFiles(tester, backend);
        await openInTree(tester, socketPathRows);
        await ctrlClickLine(
          tester,
          'String hcSocketPath(Map<String, String> environment) {',
        );
        await pickToAnswer(tester, 'Optimizer');
      }

      testWidgets(
        'when seven lines are written in it, the seventh ending in @Optim, '
        'then the list stands over that line, inside the box, over the @.',
        (tester) async {
          await openNote(tester);
          const words = 'One\nTwo\nThree\nFour\nFive\nSix\nSeven @Optim';

          await typeInNote(tester, words);

          expect(
            standsAt(
              tester,
              field: newNoteBox,
              box: noteBox,
              mark: words.indexOf('@'),
            ),
            (overLine: true, underTop: true, overMark: true),
          );
        },
      );

      testWidgets(
        r'when seven lines are written in it, the seventh ending in $, '
        r'then the list stands over that line, inside the box, over the $.',
        (tester) async {
          await openNote(tester);
          const words = 'One\nTwo\nThree\nFour\nFive\nSix\nSeven \$';

          await typeInNote(tester, words);

          expect(
            standsAt(
              tester,
              field: newNoteBox,
              box: noteBox,
              mark: words.indexOf(r'$'),
            ),
            (overLine: true, underTop: true, overMark: true),
          );
        },
      );

      testWidgets(
        'when seven lines are written in it, the seventh ending in #socket, '
        'then the list stands over that line, inside the box, over the #.',
        (tester) async {
          await openNote(tester);
          const words = 'One\nTwo\nThree\nFour\nFive\nSix\nSeven #socket';

          await typeInNote(tester, words);

          expect(
            standsAt(
              tester,
              field: newNoteBox,
              box: noteBox,
              mark: words.indexOf('#'),
            ),
            (overLine: true, underTop: true, overMark: true),
          );
        },
      );

      testWidgets(
        "when @ is written on its first line, near the window's top, "
        "then the list opens under that line, where there's more room (L166).",
        (tester) async {
          await openNote(tester);

          await typeInNote(tester, '@');

          expect(
            tester.getRect(mentionList).top >=
                caretBefore(tester, newNoteBox, 0).bottom,
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given Design pages open, its team app-implementer, app-reviewer and light-implementer,',
    () {
      late FakeBackend backend;

      setUp(() => backend = MentionsPage.backend());

      testWidgets(
        'when Ask @app-r is written in its composer, '
        'then the list stands over the composer, as far before the @ as the composer is before its words.',
        (tester) async {
          await showDesignPages(tester, backend);

          await writeAndSettle(tester, 'Ask @app-r');

          final list = tester.getRect(mentionList);
          final box = tester.getRect(find.byType(MessageBox));
          expect(
            (
              over: list.bottom < box.top,
              before: (caretBefore(tester, composerField, 4).left - list.left)
                  .toStringAsFixed(1),
            ),
            (
              over: true,
              before: boxBefore(tester, composerField, find.byType(MessageBox)),
            ),
          );
        },
      );

      testWidgets(
        'when seven lines are written in its composer, the seventh Ask @app-r, '
        'then the list stands over that line, as far before the @ as the composer is before its words.',
        (tester) async {
          await showDesignPages(tester, backend);
          const words = 'One\nTwo\nThree\nFour\nFive\nSix\nAsk @app-r';

          await writeAndSettle(tester, words);

          final mark = words.indexOf('@');
          expect(
            (
              over: overItsLine(tester, composerField, mark),
              before:
                  (caretBefore(tester, composerField, mark).left -
                          tester.getRect(mentionList).left)
                      .toStringAsFixed(1),
            ),
            (
              over: true,
              before: boxBefore(tester, composerField, find.byType(MessageBox)),
            ),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open, @qzx on its draft\'s first line, which finds no one, and Ask @app-r at the end of its third, the list open over the third, '
    'when @qzx is clicked into, and the list folds until it\'s gone, '
    'then on every frame of its fold it stands where it stood open, and folds back to one point (motion.md, *Sheets, menus and popovers*; A281).',
    (tester) async {
      const words =
          '@qzx\nSecond line\nHere are the notes to send and please ask @app-r';
      await showDesignPages(tester, MentionsPage.backend());
      await writeAndSettle(tester, words);
      final open = listPlaceOf(tester).stands;
      final openRect = tester.getRect(mentionList);
      final into = caretBefore(tester, composerField, 2).center;

      await tester.tapAt(into);
      await tester.pump();
      final on = tester
          .widget<EditableText>(composerField)
          .controller
          .selection
          .baseOffset;
      final fold = await listFoldOf(tester);

      expect(
        (
          clear: openRect.contains(into),
          on: on,
          stands: {for (final frame in fold) frame.stands}.join(' / '),
          from: {for (final frame in fold) ?frame.from}.length,
          gone: mentionList.evaluate().isEmpty,
        ),
        (clear: false, on: 2, stands: open, from: 1, gone: true),
      );
    },
  );

  testWidgets(
    'Given Design pages open, a draft whose line ends in Please ask @app-r, with room for it but not for app-reviewer\'s chip, the list open over that line, '
    'when Enter picks app-reviewer, its chip taking the next line, and the list folds until it\'s gone, '
    'then on every frame of its fold it stands where it stood open, and folds back to one point (A281).',
    (tester) async {
      await showDesignPages(tester, MentionsPage.backend());
      final words =
          '${fillingLineBefore(tester, 'Please ask @app-r')}'
          'Please ask @app-r';
      await writeAndSettle(tester, words);
      final open = listPlaceOf(tester).stands;

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      final wrapped =
          tester.getRect(chipNamed('app-reviewer', where: composerField)).top >
          caretBefore(tester, composerField, 0).top;
      final fold = await listFoldOf(tester);

      expect(
        (
          wrapped: wrapped,
          stands: {for (final frame in fold) frame.stands}.join(' / '),
          from: {for (final frame in fold) ?frame.from}.length,
          gone: mentionList.evaluate().isEmpty,
        ),
        (wrapped: true, stands: open, from: 1, gone: true),
      );
    },
  );

  testWidgets(
    "Given Ruddr Coordinator open, Claude Code's terminal keeping config, "
    'when /config, Next line and Ask @app-r are written on three lines in its composer, '
    "then the list says config is for Claude Code's terminal over the first line, where /config stands (shortcuts/p2 A; A281).",
    (tester) async {
      await showCoordinator(tester, ShortcutsPage.backend());
      const words = '/config\nNext line\nAsk @app-r';

      await typeInComposer(tester, words);

      expect(
        (
          says: find
              .text("config is for Claude Code's terminal")
              .evaluate()
              .length,
          over:
              tester.getRect(mentionList).bottom <=
              caretBefore(tester, composerField, 0).top,
        ),
        (says: 1, over: true),
      );
    },
  );

  testWidgets(
    "Given Ruddr Coordinator open, Claude Code's terminal keeping config, /config on its draft's first line and Look in /tmp on its second, the list saying config is for its terminal, the caret clicked to the draft's start, "
    'when Delete takes the / of /config, and the list folds until it\'s gone, '
    'then on every frame of its fold it stands where it stood open, over /config, not over /tmp, and folds back to one point (motion.md, *Sheets, menus and popovers*; A281).',
    (tester) async {
      await showCoordinator(tester, ShortcutsPage.backend());
      await typeInComposer(tester, '/config\nLook in /tmp');
      await tester.tapAt(caretBefore(tester, composerField, 0).center);
      await settle(tester);
      final open = listPlaceOf(tester).stands;

      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      final words = tester.widget<EditableText>(composerField).controller.text;
      final fold = await listFoldOf(tester);

      expect(
        (
          words: words,
          stands: {for (final frame in fold) frame.stands}.join(' / '),
          from: {for (final frame in fold) ?frame.from}.length,
          gone: mentionList.evaluate().isEmpty,
        ),
        (words: 'config\nLook in /tmp', stands: open, from: 1, gone: true),
      );
    },
  );

  testWidgets(
    "Given Ruddr Coordinator open, Claude Code's terminal keeping config, an indented /config and Look in /tmp pasted on two lines in its composer, the list saying config is for its terminal, the draft selected whole, "
    'when Check the config and Look in /tmp replace it, and the list folds until it\'s gone, '
    'then on every frame of its fold it stands where it stood open, and folds back to one point (A281).',
    (tester) async {
      await showCoordinator(tester, ShortcutsPage.backend());
      await typeInComposer(tester, '    /config\nLook in /tmp');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester);
      final open = listPlaceOf(tester).stands;

      const replaced = 'Check the config\nLook in /tmp';
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: replaced,
          selection: TextSelection.collapsed(offset: replaced.length),
        ),
      );
      await tester.pump();
      final fold = await listFoldOf(tester);

      expect(
        (
          stands: {for (final frame in fold) frame.stands}.join(' / '),
          from: {for (final frame in fold) ?frame.from}.length,
          gone: mentionList.evaluate().isEmpty,
        ),
        (stands: open, from: 1, gone: true),
      );
    },
  );

  testWidgets(
    "Given Design pages with its threads, on Claude Code, which lists simplify, A context with no window's line clicked, "
    r"when four lines are written in its card's box, the fourth Try $sim, "
    r'then the list stands over that line, as far before the $ as the box is before its words.',
    (tester) async {
      final backend = Threaded.backend()
        ..shortcuts = {Threaded.chat.id: ShortcutsPage.claudeLists};
      await startThreaded(tester, backend);
      await tapThenSettle(tester, lineOf(Threaded.context));
      final field = fieldIn(cardOf(Threaded.context));
      const words = 'One\nTwo\nThree\nTry \$sim';

      await tester.enterText(field, words);
      await settle(tester);

      final mark = words.indexOf(r'$');
      expect(
        (
          over: overItsLine(tester, field, mark),
          before: listBefore(tester, field, mark),
        ),
        (over: true, before: boxBefore(tester, field, boxOf(field))),
      );
    },
  );

  testWidgets(
    'Given P8 in the side panel, nothing picked or written, '
    "when four lines are written in its field, the fourth Ask @, "
    'then the list stands over that line, as far before the @ as the box is before its words.',
    (tester) async {
      await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);
      const words = 'One\nTwo\nThree\nAsk @';

      await writeInDecision(tester, words);
      await settle(tester);

      final mark = words.indexOf('@');
      expect(
        (
          over: overItsLine(tester, decisionWords, mark),
          before: listBefore(tester, decisionWords, mark),
        ),
        (
          over: true,
          before: boxBefore(tester, decisionWords, boxOf(decisionWords)),
        ),
      );
    },
  );

  testWidgets(
    "Given Design pages' page open beside its chat, a note started on its rule near the window's top, "
    'when four lines are written in it, the second Ask @, and the caret set after that @, '
    "then the list opens under the second line, where there's more room, over the third's foot (L166).",
    (tester) async {
      final web = FakePageWeb();
      await startWithPage(tester, PagesPage.backend(), web);
      await openPageIn(tester);
      web.shown.tell(ruleClicked());
      await letPageSettle(tester);
      const words = 'One\nAsk @\nThree\nFour';
      final mark = words.indexOf('@');

      await tester.enterText(pageWords, words);
      tester.widget<EditableText>(pageWords).controller.selection =
          TextSelection.collapsed(offset: mark + 1);
      await settle(tester);

      final top = tester.getRect(mentionList).top;
      expect(
        caretBefore(tester, pageWords, mark).bottom < top &&
            top < caretBefore(tester, pageWords, mark + 2).bottom,
        isTrue,
      );
    },
  );
}
