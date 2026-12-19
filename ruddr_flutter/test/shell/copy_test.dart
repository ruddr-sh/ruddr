import 'dart:math' as math;

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/copy_button.dart';
import 'package:ruddr_flutter/src/shell/message_frame.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart' show FakePageWeb;
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/threads.dart' show replyInThread;
import 'formatted_bubble_test.dart' show rangeOf;
import 'team_lines_test.dart' show clipboardOf;
import 'thread_view_test.dart' show messages;

/// The first words of the agent's answer, and of your question, in Search's
/// formatted thread.
const answerOpens = 'It does, at both widths. What changed in B:';
const questionOpens = 'Can B keep the field under the thumb';

/// The message whose words hold [text], as the thread draws it.
Finder messageHolding(String text) => find.ancestor(
  of: find.textContaining(text),
  matching: find.byType(BubbleView),
);

/// What the message that holds [text] draws past the piece it is in.
Finder frameOf(String text) => find.ancestor(
  of: find.textContaining(text),
  matching: find.byType(MessageFrame),
);

/// The Copy of the message that holds [text], beside its time.
Finder copyOf(String text) => find.descendant(
  of: frameOf(text),
  matching: find.byWidgetPredicate(
    (widget) => widget is CopyButton && widget.label == 'Copy',
  ),
);

/// The Copy of the code block in the message that holds [text].
Finder codeCopyOf(String text) => find.descendant(
  of: frameOf(text),
  matching: find.byWidgetPredicate(
    (widget) => widget is CopyButton && widget.label == 'Copy the code',
  ),
);

/// Where [copy] draws [glyph].
Finder glyphIn(Finder copy, GlyphData glyph) =>
    find.descendant(of: copy, matching: findGlyph(glyph));

/// How opaque [copy] draws its copy glyph, through its fade and its swap:
/// not at all while it builds no button, hidden at rest (A318).
double copyShown(WidgetTester tester, Finder copy) =>
    _drawn(tester, copy, Glyphs.copy);

/// How opaque [copy] draws its check, through its fade and its swap.
double checkShown(WidgetTester tester, Finder copy) =>
    _drawn(tester, copy, Glyphs.check);

double _drawn(WidgetTester tester, Finder copy, GlyphData glyph) {
  // The Copy itself is there, its button built or not.
  tester.element(copy);
  final drawn = glyphIn(copy, glyph);
  return drawn.evaluate().isEmpty ? 0 : opacityOf(tester, drawn);
}

/// The Reply in thread of the message that holds [text], beside its Copy.
Finder replyOf(String text) =>
    find.descendant(of: frameOf(text), matching: replyInThread);

/// The button [copy] builds while it shows or fades: its glyphs, and its
/// tip over them.
Finder buttonOf(Finder copy) => find.descendant(
  of: copy,
  matching: find.byWidgetPredicate(
    (widget) => widget is Tip || widget is Glyph,
  ),
);

/// What a screen reader finds of [copy], which says [label], shown or not.
SemanticsNode readOf(WidgetTester tester, Finder copy, String label) =>
    tester.getSemantics(
      find.descendant(of: copy, matching: find.bySemanticsLabel(label)),
    );

/// [copy], which says [label], as it stands: how many of its button's parts
/// it builds, and what a screen reader finds of it.
({int button, SemanticsData read}) standing(
  WidgetTester tester,
  Finder copy,
  String label,
) => (
  button: buttonOf(copy).evaluate().length,
  read: readOf(tester, copy, label).getSemanticsData(),
);

/// Each glyph [copy] builds, in order, and how opaque it draws it through
/// its fade and its swap: the one it shows alone at rest, both only while
/// they cross.
List<(GlyphData, double)> glyphsShown(WidgetTester tester, Finder copy) => [
  for (final glyph
      in find.descendant(of: copy, matching: find.byType(Glyph)).evaluate())
    (
      (glyph.widget as Glyph).data,
      opacityOf(
        tester,
        find.byElementPredicate((each) => identical(each, glyph)),
      ),
    ),
];

/// The time over the message that holds [text], which reads [time].
Finder timeOf(String text, String time) =>
    find.descendant(of: messageHolding(text), matching: find.text(time));

/// A mouse, resting where nothing is until it moves.
Future<TestGesture> aMouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  return mouse;
}

/// Clicks [mouse] on what [finder] finds, moving it there first.
Future<void> click(
  WidgetTester tester,
  TestGesture mouse,
  Finder finder,
) async {
  final at = tester.getCenter(finder);
  await mouse.moveTo(at);
  await mouse.down(at);
  await mouse.up();
}

/// Opens Search on its formatted thread, on the desktop's drawing.
Future<void> openFormatted(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await showChat(tester, ChatState.search.id);
}

/// Opens Search on its formatted thread, on the phone.
Future<void> openFormattedOnPhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showChat(tester, ChatState.search.id);
}

/// Copies the selection, as Ctrl+C does.
Future<void> pressCopy(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

/// Drags a mouse from the start of [from]'s words to past the end of
/// [to]'s line, selecting what lies between.
Future<void> selectWithMouse(
  WidgetTester tester, {
  required Finder from,
  required Finder to,
}) async {
  final start = tester.getRect(from);
  final end = tester.getRect(to);
  final thread = tester.getRect(find.byType(ThreadView));
  final mouse = await tester.startGesture(
    start.centerLeft + const Offset(1, 0),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await mouse.moveTo(Offset(thread.right - 2, end.center.dy));
  await tester.pump();
  await mouse.up();
  await tester.pump();
}

/// How strongly the message that holds [text] shows a tap's mark.
double markOf(WidgetTester tester, String text) => opacityOf(
  tester,
  find.descendant(of: frameOf(text), matching: find.byType(TapMark)),
);

void main() {
  readsSemantics();

  group('Given Search open on its formatted thread,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: FormattedState.thread},
      ),
    );

    testWidgets('when it opens, '
        'then neither message shows its Copy.', (tester) async {
      await openFormatted(tester, backend);

      expect(
        [
          copyShown(tester, copyOf(answerOpens)),
          copyShown(tester, copyOf(questionOpens)),
        ],
        [0, 0],
      );
    });

    testWidgets('when it opens, '
        'then its code block shows no Copy.', (tester) async {
      await openFormatted(tester, backend);

      expect(copyShown(tester, codeCopyOf(answerOpens)), 0);
    });

    testWidgets('when it opens, '
        "then the agent's Copy builds no button, "
        'and a screen reader finds it, a button it can tap (A318).', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();

      await openFormatted(tester, backend);
      final copy = standing(tester, copyOf(answerOpens), 'Copy');
      semantics.dispose();

      expect(copy.button, 0);
      expect(
        copy.read,
        isSemantics(label: 'Copy', isButton: true, hasTapAction: true),
      );
    });

    testWidgets('when it opens, '
        "then its code block's Copy builds no button, "
        'and a screen reader finds it, a button it can tap (A318).', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();

      await openFormatted(tester, backend);
      final copy = standing(tester, codeCopyOf(answerOpens), 'Copy the code');
      semantics.dispose();

      expect(copy.button, 0);
      expect(
        copy.read,
        isSemantics(label: 'Copy the code', isButton: true, hasTapAction: true),
      );
    });

    testWidgets('when it opens, '
        "then the agent's Reply in thread builds no button, "
        'and a screen reader finds it, a button it can tap (A318).', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();

      await openFormatted(tester, backend);
      final reply = standing(tester, replyOf(answerOpens), 'Reply in thread');
      semantics.dispose();

      expect(reply.button, 0);
      expect(
        reply.read,
        isSemantics(
          label: 'Reply in thread',
          isButton: true,
          hasTapAction: true,
        ),
      );
    });

    testWidgets(
      "when the pointer rests over the agent's message, "
      "then its Copy shows, on the node a screen reader found it on at rest (A318).",
      (tester) async {
        final semantics = tester.ensureSemantics();
        await openFormatted(tester, backend);
        final mouse = await aMouse(tester);
        final atRest = readOf(tester, copyOf(answerOpens), 'Copy').id;

        await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
        await settle(tester);
        final shown = (
          copy: copyShown(tester, copyOf(answerOpens)),
          node: readOf(tester, copyOf(answerOpens), 'Copy').id,
        );
        semantics.dispose();

        expect(shown, (copy: 1.0, node: atRest));
      },
    );

    testWidgets("when a screen reader taps the agent's Copy, "
        'then the clipboard holds the message as written (A318).', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openFormatted(tester, backend);
      final copied = clipboardOf(tester);
      final copy = readOf(tester, copyOf(answerOpens), 'Copy');

      copy.owner!.performAction(copy.id, SemanticsAction.tap);
      await settle(tester);
      semantics.dispose();

      expect(copied, [FormattedState.answer.text]);
    });

    testWidgets('when the pointer rests over the agent\'s message, '
        'then its Copy shows, and yours doesn\'t.', (tester) async {
      await openFormatted(tester, backend);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);

      expect(
        [
          copyShown(tester, copyOf(answerOpens)),
          copyShown(tester, copyOf(questionOpens)),
        ],
        [1, 0],
      );
    });

    testWidgets('when the pointer rests over your message, '
        'then your Copy shows, and the agent\'s doesn\'t.', (tester) async {
      await openFormatted(tester, backend);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.textContaining(questionOpens)));
      await settle(tester);

      expect(
        [
          copyShown(tester, copyOf(questionOpens)),
          copyShown(tester, copyOf(answerOpens)),
        ],
        [1, 0],
      );
    });

    testWidgets('when the pointer rests over the agent\'s message, '
        'then its code block shows its Copy.', (tester) async {
      await openFormatted(tester, backend);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);

      expect(copyShown(tester, codeCopyOf(answerOpens)), 1);
    });

    testWidgets('when the pointer rests over the agent\'s message, '
        'then its Copy sits after its time, on its line.', (tester) async {
      await openFormatted(tester, backend);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);

      final time = tester.getRect(timeOf(answerOpens, '14:41'));
      final copy = tester.getRect(copyOf(answerOpens));
      expect(copy.left, greaterThan(time.right));
      expect(copy.center.dy, moreOrLessEquals(time.center.dy, epsilon: .5));
    });

    testWidgets('when the pointer rests over your message, '
        'then your Copy sits before your time, on its line.', (tester) async {
      await openFormatted(tester, backend);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.textContaining(questionOpens)));
      await settle(tester);

      final time = tester.getRect(timeOf(questionOpens, '14:40'));
      final copy = tester.getRect(copyOf(questionOpens));
      expect(copy.right, lessThan(time.left));
      expect(copy.center.dy, moreOrLessEquals(time.center.dy, epsilon: .5));
    });

    testWidgets('when the pointer rests over the agent\'s message, '
        'then its time stays where it was.', (tester) async {
      await openFormatted(tester, backend);
      final mouse = await aMouse(tester);
      final before = tester.getRect(timeOf(answerOpens, '14:41'));

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);

      expect(tester.getRect(timeOf(answerOpens, '14:41')), before);
    });

    testWidgets('when the pointer leaves the agent\'s message, '
        'then its Copy fades away.', (tester) async {
      await openFormatted(tester, backend);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);
      await mouse.moveTo(Offset.zero);
      await settle(tester);

      expect(copyShown(tester, copyOf(answerOpens)), 0);
    });

    testWidgets('when you click the agent\'s Copy, '
        'then the clipboard holds the message as written.', (tester) async {
      await openFormatted(tester, backend);
      final copied = clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);
      await click(tester, mouse, copyOf(answerOpens));
      await settle(tester);

      expect(copied, [FormattedState.answer.text]);
    });

    testWidgets('when you click your Copy, '
        'then the clipboard holds your message as written.', (tester) async {
      await openFormatted(tester, backend);
      final copied = clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.textContaining(questionOpens)));
      await settle(tester);
      await click(tester, mouse, copyOf(questionOpens));
      await settle(tester);

      expect(copied, [FormattedState.question.text]);
    });

    testWidgets('when you click the agent\'s Copy at its top, '
        'where it rises above the time\'s line, '
        'then the clipboard holds the message.', (tester) async {
      await openFormatted(tester, backend);
      final copied = clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);
      final line = tester.getRect(timeOf(answerOpens, '14:41'));
      final copy = tester.getRect(copyOf(answerOpens));
      final top = Offset(copy.center.dx, (copy.top + line.top) / 2);
      await mouse.moveTo(top);
      await settle(tester);
      await mouse.down(top);
      await mouse.up();
      await settle(tester);

      expect(copied, [FormattedState.answer.text]);
    });

    testWidgets('when you click the code block\'s Copy, '
        'then the clipboard holds its code alone.', (tester) async {
      await openFormatted(tester, backend);
      final copied = clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);
      await click(tester, mouse, codeCopyOf(answerOpens));
      await settle(tester);

      expect(copied, [
        "flutter test test/search/empty_state_test.dart --plain-name 'no history'",
      ]);
    });

    testWidgets('when you click the agent\'s Copy, '
        'then it shows a check in place of its glyph.', (tester) async {
      await openFormatted(tester, backend);
      clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);
      await click(tester, mouse, copyOf(answerOpens));
      await settle(tester);

      expect(glyphsShown(tester, copyOf(answerOpens)), [(Glyphs.check, 1.0)]);
    });

    testWidgets('when you click the agent\'s Copy and its moment passes, '
        'then its glyph comes back in place of the check.', (tester) async {
      await openFormatted(tester, backend);
      clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);
      await click(tester, mouse, copyOf(answerOpens));
      await settle(tester);
      await tester.pump(copiedFor);
      await settle(tester);

      expect(glyphsShown(tester, copyOf(answerOpens)), [(Glyphs.copy, 1.0)]);
    });

    testWidgets('when you select the agent\'s words from its first line to '
        'its list\'s end and press Ctrl+C, '
        'then the clipboard holds them, a line break between lines.', (
      tester,
    ) async {
      await openFormatted(tester, backend);
      final copied = clipboardOf(tester);

      await selectWithMouse(
        tester,
        from: find.text(answerOpens),
        to: find.textContaining('it stays above the keyboard'),
      );
      await pressCopy(tester);

      expect(copied, [
        '$answerOpens\n'
            'Empty state: three suggestions stand in for recent searches.\n'
            'Field: it stays above the keyboard, where SearchBar.bottom '
            'puts it.',
      ]);
    });

    testWidgets('when you select from your message into the agent\'s and '
        'press Ctrl+C, '
        'then the clipboard holds both, a line break apart.', (tester) async {
      await openFormatted(tester, backend);
      final copied = clipboardOf(tester);

      await selectWithMouse(
        tester,
        from: find.textContaining(questionOpens),
        to: find.text(answerOpens),
      );
      await pressCopy(tester);

      expect(copied, [
        'Can B keep the field under the thumb with no history? '
            'Use the no-history fixture.\n'
            '14:41\n'
            '$answerOpens',
      ]);
    });

    testWidgets('when you select across its table and press Ctrl+C, '
        'then the clipboard holds a row a line, its cells a space apart.', (
      tester,
    ) async {
      await openFormatted(tester, backend);
      final copied = clipboardOf(tester);

      await selectWithMouse(
        tester,
        from: find.text('Taps to search'),
        to: find.text('Desktop'),
      );
      await pressCopy(tester);

      expect(copied, ['Taps to search A B\nPhone 2 1\nDesktop 1 1\n']);
    });
  });

  testWidgets(
    'Given Search open on its formatted thread after 12 messages of yours, in a desktop window 600 points tall, '
    "when the pointer rests over the agent's message and the wheel turns the thread up under it, "
    'then its Copy still sits after its time, on its line, inside the thread.',
    (tester) async {
      setWindowSize(tester, const Size(1280, 600));
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [...messages(12), ...FormattedState.thread],
          },
        ),
        frame: FakeFrame(),
      );
      await showChat(tester, ChatState.search.id);
      final mouse = await aMouse(tester);
      // Low on what shows of it, so that it stays under the pointer as
      // the thread moves down.
      final message = tester.getRect(messageHolding(answerOpens));
      final thread = tester.getRect(find.byType(ThreadView));
      final over = Offset(
        message.center.dx,
        math.min(message.bottom, thread.bottom) - 20,
      );
      await mouse.moveTo(over);
      await settle(tester);
      final before = tester.getRect(timeOf(answerOpens, '14:41'));

      await turnWheel(tester, over, -60);
      await settle(tester);

      final time = tester.getRect(timeOf(answerOpens, '14:41'));
      final copy = tester.getRect(copyOf(answerOpens));
      expect(
        (
          moved: time.top > before.top,
          shown: copyShown(tester, copyOf(answerOpens)),
          after: copy.left > time.right,
          level: (copy.center.dy - time.center.dy).abs() < .5,
          inside:
              thread.contains(copy.topLeft) &&
              thread.contains(copy.bottomRight),
        ),
        (moved: true, shown: 1.0, after: true, level: true, inside: true),
      );
    },
  );

  group('Given Search open on its formatted thread on the phone,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: FormattedState.thread},
      ),
    );

    testWidgets('when it opens, '
        "then the agent's Copy builds no chip, "
        'and a screen reader finds it, a button it can tap (A318).', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();

      await openFormattedOnPhone(tester, backend);
      final copy = standing(tester, copyOf(answerOpens), 'Copy');
      semantics.dispose();

      expect(copy.button, 0);
      expect(
        copy.read,
        isSemantics(label: 'Copy', isButton: true, hasTapAction: true),
      );
    });

    testWidgets('when it opens, '
        "then its code block's Copy builds no button, "
        'and a screen reader finds it, a button it can tap (A318).', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();

      await openFormattedOnPhone(tester, backend);
      final copy = standing(tester, codeCopyOf(answerOpens), 'Copy the code');
      semantics.dispose();

      expect(copy.button, 0);
      expect(
        copy.read,
        isSemantics(label: 'Copy the code', isButton: true, hasTapAction: true),
      );
    });

    testWidgets('when it opens, '
        "then the agent's Reply in thread builds no chip, "
        'and a screen reader finds it, a button it can tap (A318).', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();

      await openFormattedOnPhone(tester, backend);
      final reply = standing(tester, replyOf(answerOpens), 'Reply in thread');
      semantics.dispose();

      expect(reply.button, 0);
      expect(
        reply.read,
        isSemantics(
          label: 'Reply in thread',
          isButton: true,
          hasTapAction: true,
        ),
      );
    });

    testWidgets('when you tap the agent\'s message, '
        'then its Copy shows beside its time.', (tester) async {
      await openFormattedOnPhone(tester, backend);

      await tester.tap(find.text(answerOpens));
      await settle(tester);

      expect(copyShown(tester, copyOf(answerOpens)), 1);
    });

    testWidgets('when you tap the agent\'s message, then yours, '
        'then only yours shows its Copy.', (tester) async {
      await openFormattedOnPhone(tester, backend);

      await tester.tap(find.text(answerOpens));
      await settle(tester);
      await tester.tap(find.textContaining(questionOpens));
      await settle(tester);

      expect(
        [
          copyShown(tester, copyOf(questionOpens)),
          copyShown(tester, copyOf(answerOpens)),
        ],
        [1, 0],
      );
    });

    testWidgets('when you tap the agent\'s message, then the thread above '
        'it, '
        'then its Copy goes.', (tester) async {
      await openFormattedOnPhone(tester, backend);

      await tester.tap(find.text(answerOpens));
      await settle(tester);
      await tester.tapAt(
        tester.getRect(find.byType(ThreadView)).topCenter + const Offset(0, 40),
      );
      await settle(tester);

      expect(copyShown(tester, copyOf(answerOpens)), 0);
    });

    testWidgets('when you tap the agent\'s message, then drag the thread, '
        'then its Copy stays.', (tester) async {
      await openFormattedOnPhone(tester, backend);

      await tester.tap(find.text(answerOpens));
      await settle(tester);
      await tester.dragFrom(
        tester.getRect(find.byType(ThreadView)).topCenter + const Offset(0, 40),
        const Offset(0, 120),
      );
      await settle(tester);

      expect(copyShown(tester, copyOf(answerOpens)), 1);
    });

    testWidgets('when you tap the agent\'s message and its Copy, '
        'then the clipboard holds the message as written.', (tester) async {
      await openFormattedOnPhone(tester, backend);
      final copied = clipboardOf(tester);

      await tester.tap(find.text(answerOpens));
      await settle(tester);
      await tester.tap(copyOf(answerOpens));
      await settle(tester);

      expect(copied, [FormattedState.answer.text]);
    });

    testWidgets('when you tap the agent\'s message and its Copy, '
        'then its Copy stays, with its check.', (tester) async {
      await openFormattedOnPhone(tester, backend);
      clipboardOf(tester);

      await tester.tap(find.text(answerOpens));
      await settle(tester);
      await tester.tap(copyOf(answerOpens));
      await settle(tester);

      expect(checkShown(tester, copyOf(answerOpens)), 1);
    });

    testWidgets('when you long-press the agent\'s message, '
        'then its Copy doesn\'t show.', (tester) async {
      await openFormattedOnPhone(tester, backend);

      await tester.longPress(find.text(answerOpens));
      await settle(tester);

      expect(copyShown(tester, copyOf(answerOpens)), 0);
    });

    testWidgets('when you tap the agent\'s message, '
        'then its code block shows its Copy.', (tester) async {
      await openFormattedOnPhone(tester, backend);

      await tester.tap(find.text(answerOpens));
      await settle(tester);

      expect(copyShown(tester, codeCopyOf(answerOpens)), 1);
    });
  });

  group(
    'Given Search open on the phone, the agent\'s message with a link,',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [
              AgentMessage(
                id: 'linked',
                at: DateTime(2026, 11, 6, 14, 41),
                messageId: 'linked-reply',
                text: 'The run is on [its page](https://example.com/run).',
              ),
            ],
          },
        );
        web = FakePageWeb();
      });

      testWidgets('when you tap the link and come back to the chat with Back, '
          'then the message shows no Copy.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          overrides: [pageWebProvider.overrideWithValue(web)],
        );
        await showChat(tester, ChatState.search.id);

        // The link opens its live page over the chat's pages (A93), and
        // Back goes up to them, then to the chat, with no tap to take a
        // mark away.
        await tester.tapOnText(rangeOf('its page'));
        await settle(tester);
        await tester.binding.handlePopRoute();
        await settle(tester);
        await tester.binding.handlePopRoute();
        await settle(tester);

        expect(copyShown(tester, copyOf('The run is on')), 0);
      });
    },
  );

  group('Given Search open on its formatted thread, motion:', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: FormattedState.thread},
      ),
    );

    testWidgets('when the pointer comes over the agent\'s message, '
        'then its Copy starts fading in.', (tester) async {
      await openFormatted(tester, backend);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await tester.pump();
      await tester.pump(midMotion);

      expect(copyShown(tester, copyOf(answerOpens)), inExclusiveRange(0, 1));
    });

    testWidgets('when the pointer comes over the agent\'s message, '
        'then its Copy shows whole within the limit.', (tester) async {
      await openFormatted(tester, backend);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(copyShown(tester, copyOf(answerOpens)), 1);
    });

    testWidgets('when the pointer leaves the agent\'s message, '
        'then its Copy starts fading out.', (tester) async {
      await openFormatted(tester, backend);
      final mouse = await aMouse(tester);
      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await tester.pump(midMotion);

      expect(copyShown(tester, copyOf(answerOpens)), inExclusiveRange(0, 1));
    });

    testWidgets(
      'when the pointer leaves the agent\'s message, '
      'then its Copy is gone within the limit, its button built no more (A318).',
      (tester) async {
        await openFormatted(tester, backend);
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
        await settle(tester);
        final over = copyShown(tester, copyOf(answerOpens));

        await mouse.moveTo(Offset.zero);
        await tester.pump();
        final moved = await settle(tester);

        expect(moved, lessThanOrEqualTo(motionLimit));
        expect(
          (
            over: over,
            copy: copyOf(answerOpens).evaluate().length,
            button: buttonOf(copyOf(answerOpens)).evaluate().length,
          ),
          (over: 1.0, copy: 1, button: 0),
        );
      },
    );

    testWidgets('when you click the agent\'s Copy, '
        'then its check starts fading in.', (tester) async {
      await openFormatted(tester, backend);
      clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);
      await click(tester, mouse, copyOf(answerOpens));
      await tester.pump();
      await tester.pump(midMotion);

      expect(checkShown(tester, copyOf(answerOpens)), inExclusiveRange(0, 1));
    });

    testWidgets('when you click the agent\'s Copy, '
        'then its check shows whole within the limit.', (tester) async {
      await openFormatted(tester, backend);
      clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await settle(tester);
      await click(tester, mouse, copyOf(answerOpens));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(checkShown(tester, copyOf(answerOpens)), 1);
    });
  });

  group('Given Search open on its formatted thread on the phone, motion:', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: FormattedState.thread},
      ),
    );

    testWidgets('when you tap the agent\'s message, '
        'then its mark starts coming in.', (tester) async {
      await openFormattedOnPhone(tester, backend);

      await tester.tap(find.text(answerOpens));
      await tester.pump();
      await tester.pump(midMotion);

      expect(markOf(tester, answerOpens), inExclusiveRange(0, 1));
    });

    testWidgets('when you tap the agent\'s message, '
        'then its mark shows whole within the limit.', (tester) async {
      await openFormattedOnPhone(tester, backend);

      await tester.tap(find.text(answerOpens));
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(markOf(tester, answerOpens), 1);
    });
  });

  group('Given reduced motion and Search open on its formatted thread,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: FormattedState.thread},
      ),
    );

    testWidgets('when the pointer comes over the agent\'s message, '
        'then the next frame shows its Copy whole, with nothing running.', (
      tester,
    ) async {
      setReducedMotion(tester);
      await openFormatted(tester, backend);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await tester.pump();

      expect(
        (copyShown(tester, copyOf(answerOpens)), tester.hasRunningAnimations),
        (1, false),
      );
    });

    testWidgets(
      'when the pointer comes over the agent\'s message and leaves, '
      'then the next frame shows its Copy no more, its button built no more (A318).',
      (tester) async {
        setReducedMotion(tester);
        await openFormatted(tester, backend);
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
        await tester.pump();
        final over = copyShown(tester, copyOf(answerOpens));

        await mouse.moveTo(Offset.zero);
        await tester.pump();

        expect(
          (
            over: over,
            copy: copyOf(answerOpens).evaluate().length,
            button: buttonOf(copyOf(answerOpens)).evaluate().length,
            running: tester.hasRunningAnimations,
          ),
          (over: 1.0, copy: 1, button: 0, running: false),
        );
      },
    );

    testWidgets('when you click the agent\'s Copy, '
        'then the next frame shows its check whole, with nothing running.', (
      tester,
    ) async {
      setReducedMotion(tester);
      await openFormatted(tester, backend);
      clipboardOf(tester);
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(find.text(answerOpens)));
      await tester.pump();
      await click(tester, mouse, copyOf(answerOpens));
      await tester.pump();

      expect(
        (checkShown(tester, copyOf(answerOpens)), tester.hasRunningAnimations),
        (1, false),
      );
    });
  });

  group('Given reduced motion and Search open on its formatted thread on the '
      'phone,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: FormattedState.thread},
      ),
    );

    testWidgets('when you tap the agent\'s message, '
        'then the next frame shows its mark whole, with nothing running.', (
      tester,
    ) async {
      setReducedMotion(tester);
      await openFormattedOnPhone(tester, backend);

      await tester.tap(find.text(answerOpens));
      await tester.pump();

      expect(
        (markOf(tester, answerOpens), tester.hasRunningAnimations),
        (1, false),
      );
    });
  });
}
