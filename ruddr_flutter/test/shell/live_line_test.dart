import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'team_lines_test.dart' show wordsOf;

/// Finds [text] on the line of what the agent does now.
Finder onLine(String text) =>
    find.descendant(of: find.byType(LiveLine), matching: find.text(text));

/// Finds the line of what the agent does now when it says [words], whether
/// its face moves, which ends them in …, or not.
Finder onLineSaying(String words) => find.descendant(
  of: find.byType(LiveLine),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Text &&
        (widget.data == words || widget.data == '$words\u2026'),
  ),
);

/// Finds [text] in the open chat's thread.
Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

/// Finds [text] on a line of a run in the open chat's thread.
Finder inRun(String text) =>
    find.descendant(of: find.byType(InfoRun), matching: find.text(text));

/// The Stop on the line of what the agent does now.
final lineStop = find.descendant(
  of: find.byType(LiveLine),
  matching: find.byTooltip('Stop'),
);

/// Clicks the line of what the agent does now, which opens the run over it
/// or folds it back, and waits out motion.md's limit: the agent's avatar
/// moves as it works, so its motion is waited out rather than settled.
Future<void> clickLiveLine(WidgetTester tester) async {
  await tester.tap(find.byType(LiveLine));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// How far the line of what the agent does now has opened, from 0 folded to
/// 1 whole.
double openOf(WidgetTester tester) => tester
    .widget<SizeTransition>(
      find
          .ancestor(
            of: find.byType(LiveLine),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .sizeFactor
    .value;

/// The glyphs the line of what the agent does now draws.
List<GlyphData> glyphsOnLine(WidgetTester tester) => [
  for (final glyph in tester.widgetList<Glyph>(
    find.descendant(of: find.byType(LiveLine), matching: find.byType(Glyph)),
  ))
    glyph.data,
];

/// [ChatState.chats] with [chat] in its place.
List<Chat> chatsWith(Chat chat) => [
  for (final each in ChatState.chats)
    if (each.id == chat.id) chat else each,
];

/// [count] of your messages, `Message 1` the oldest, a minute apart.
List<ThreadItem> messages(int count) => [
  for (var n = 1; n <= count; n++)
    YourMessage(
      id: 'm$n',
      at: DateTime(2026, 11, 6, 12).add(Duration(minutes: n)),
      text: 'Message $n',
    ),
];

void main() {
  group('Given Design pages open, its agent working on the Projects view '
      'since 14:30:54, six seconds before the drawing,', () {
    final drawing = ChatState.designPages.copyWith(
      status: 'Drawing the Projects view',
      since: DateTime(2026, 11, 6, 14, 30, 54),
    );
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        chats: chatsWith(drawing),
        threads: {
          ChatState.designPages.id: [
            YourMessage(
              id: 'ask',
              at: DateTime(2026, 11, 6, 14, 20),
              text: 'Draw the Projects view.',
            ),
          ],
        },
      );
    });

    testWidgets('when its chat opens, '
        'then the thread ends on a line that says what the agent is doing.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.designPages.id);

      expect(
        tester.getRect(onLine('Drawing the Projects view…')).top,
        greaterThan(tester.getRect(inThread('Draw the Projects view.')).bottom),
      );
    });

    testWidgets('when its chat opens, '
        'then the line counts the six seconds the agent has been at it.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.designPages.id);

      expect(onLine('6 s'), findsOneWidget);
    });

    testWidgets('when its chat opens, '
        'then the composer says nothing of what the agent does.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.designPages.id);

      expect(
        find.descendant(
          of: find.byType(Composer),
          matching: find.textContaining('Drawing the Projects view'),
        ),
        findsNothing,
      );
    });

    testWidgets('when a minute and six seconds pass, '
        'then the line counts 1:12.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      await tester.pump(const Duration(minutes: 1, seconds: 6));

      expect(onLine('1:12'), findsOneWidget);
    });

    testWidgets('when the agent says it does something else, '
        'then the line says so at once, in its place.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      final line = tester.getRect(onLine('Drawing the Projects view…'));

      backend.chats = chatsWith(
        drawing.copyWith(status: 'Capturing the Projects view'),
      );
      await deliver(tester);

      final now = onLine('Capturing the Projects view…');
      expect(tester.getRect(now).topLeft, line.topLeft);
      expect(opacityOf(tester, now), 1);
    });

    testWidgets('when the agent starts dart test, '
        'then the line names the call as its card does.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(
        drawing.copyWith(
          command: 'dart test',
          commandSince: DateTime(2026, 11, 6, 14, 29, 48),
        ),
      );
      await deliver(tester);

      expect(onLine('dart test'), findsOneWidget);
    });

    testWidgets('when the agent starts dart test, '
        "then the line draws no glyph but its Stop's.", (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(
        drawing.copyWith(
          command: 'dart test',
          commandSince: DateTime(2026, 11, 6, 14, 29, 48),
        ),
      );
      await deliver(tester);

      expect(glyphsOnLine(tester), [Glyphs.stop]);
    });

    testWidgets('when the agent starts dart test, at 14:29:48 by the server, '
        'then the line counts from the call\'s start, 1:12.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(
        drawing.copyWith(
          command: 'dart test',
          commandSince: DateTime(2026, 11, 6, 14, 29, 48),
        ),
      );
      await deliver(tester);

      expect(onLine('1:12'), findsOneWidget);
    });

    testWidgets('when its chat opens, '
        "then the line's time is drawn as your message's time over its "
        'bubble.', (tester) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.designPages.id);

      TextStyle drawn(Finder text) => tester
          .widget<RichText>(
            find.descendant(of: text, matching: find.byType(RichText)),
          )
          .text
          .style!;
      final line = drawn(onLine('6 s'));
      final message = drawn(inThread('14:20'));
      expect(
        (line.fontFamily, line.fontSize, line.fontWeight, line.color),
        (
          message.fontFamily,
          message.fontSize,
          message.fontWeight,
          message.color,
        ),
      );
    });

    testWidgets('when its chat opens, '
        "then the line's time keeps to its right end.", (tester) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.designPages.id);

      expect(
        tester.getRect(onLine('6 s')).right,
        moreOrLessEquals(tester.getRect(find.byType(LiveLine)).right),
      );
    });

    testWidgets('when its chat opens, '
        "then a Stop stands just before the line's time, after its words.", (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.designPages.id);

      final words = tester.getRect(onLine('Drawing the Projects view…'));
      final stop = tester.getRect(lineStop);
      final time = tester.getRect(onLine('6 s'));
      expect(stop.left, greaterThanOrEqualTo(words.right));
      expect(time.left - stop.right, inInclusiveRange(0, stop.width));
    });

    testWidgets('when its chat opens, '
        'then the line, its Stop on it, is as tall as a line of its words.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.designPages.id);

      expect(
        tester.getSize(find.byType(LiveLine)).height,
        FontSizes.s * Fonts.height,
      );
    });

    testWidgets('when its Stop is tapped, '
        "then the agent's stop key is pressed once.", (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      await tester.tap(lineStop);
      await tester.pump();

      expect(backend.interrupted, [ChatState.designPages.id]);
    });

    group('its call of dart test since 14:29:48 with no result yet,', () {
      final dartTest = ToolCall(
        id: 'dart-test',
        at: DateTime(2026, 11, 6, 14, 29, 48),
        name: 'Bash',
        summary: 'dart test',
        callId: 'toolu-dart-test',
        running: true,
      );
      final runningIt = drawing.copyWith(
        command: 'dart test',
        commandSince: DateTime(2026, 11, 6, 14, 29, 48),
      );

      testWidgets('when the transcript brings the call before the agent\'s '
          'state says it runs it, '
          'then the line names the call.', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.write(ChatState.designPages.id, [dartTest]);
        await deliver(tester);

        expect(onLine('dart test'), findsOneWidget);
      });

      testWidgets('when the transcript brings the call before the agent\'s '
          'state says it runs it, '
          "then the line draws no glyph but its Stop's.", (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.write(ChatState.designPages.id, [dartTest]);
        await deliver(tester);

        expect(glyphsOnLine(tester), [Glyphs.stop]);
      });

      testWidgets(
        "when the transcript brings the call before the agent's state says it runs it, and the line is clicked, "
        'then the call is no line of the thread.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [dartTest]);
          await deliver(tester);
          await clickLiveLine(tester);

          expect(inRun('dart test'), findsNothing);
        },
      );

      testWidgets(
        "when the agent's state says it runs the call before the transcript brings it, and the line is clicked, "
        'then the call is no line of the thread.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(runningIt);
          await deliver(tester);
          backend.write(ChatState.designPages.id, [dartTest]);
          await deliver(tester);
          await clickLiveLine(tester);

          expect(inRun('dart test'), findsNothing);
        },
      );

      testWidgets('when the call ends and the line is clicked, '
          'then the call shows in the run over the line, as one line.', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
        backend.write(ChatState.designPages.id, [dartTest]);
        backend.chats = chatsWith(runningIt);
        await deliver(tester);

        backend.endCall(ChatState.designPages.id, 'toolu-dart-test');
        backend.chats = chatsWith(drawing);
        await deliver(tester);
        await clickLiveLine(tester);

        expect(inRun('dart test'), findsOneWidget);
      });

      testWidgets('when the call ends before the agent\'s state says so, '
          'then the line no longer names it.', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
        backend.write(ChatState.designPages.id, [dartTest]);
        backend.chats = chatsWith(runningIt);
        await deliver(tester);

        backend.endCall(ChatState.designPages.id, 'toolu-dart-test');
        await deliver(tester);

        expect(onLine('dart test'), findsNothing);
      });

      testWidgets('when the call ends as the agent takes a message you queued '
          'while it ran, '
          'then the line folding away over your message no longer names '
          'the call.', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
        backend.write(ChatState.designPages.id, [
          dartTest,
          YourMessage(
            id: 'live:q:1',
            at: DateTime(2026, 11, 6, 14, 30, 10),
            text: 'And the empty state.',
            queued: true,
          ),
        ]);
        backend.chats = chatsWith(runningIt);
        await deliver(tester);
        await tester.pump(motionLimit);

        backend.endCall(ChatState.designPages.id, 'toolu-dart-test');
        backend.write(
          ChatState.designPages.id,
          [
            YourMessage(
              id: 'taken',
              at: DateTime(2026, 11, 6, 14, 30, 50),
              text: 'And the empty state.',
            ),
          ],
          gone: ['live:q:1'],
        );
        backend.chats = chatsWith(drawing);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(onLine('dart test'), findsNothing);
      });
    });

    testWidgets('its Codex call of dart test since 14:29:48 with no output '
        'yet, '
        'when the call\'s line goes as its execution comes, before the '
        'agent\'s state says it ended, '
        'then the line no longer names it.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      backend.write(ChatState.designPages.id, [
        ToolCall(
          id: 'call-dart-test',
          at: DateTime(2026, 11, 6, 14, 29, 48),
          name: 'exec_command',
          summary: 'dart test',
          callId: 'call-dart-test',
          running: true,
        ),
      ]);
      backend.chats = chatsWith(
        drawing.copyWith(
          command: 'dart test',
          commandSince: DateTime(2026, 11, 6, 14, 29, 48),
        ),
      );
      await deliver(tester);

      backend.write(
        ChatState.designPages.id,
        [
          ToolCall(
            id: 'execution-dart-test',
            at: DateTime(2026, 11, 6, 14, 30, 50),
            name: 'command',
            summary: 'dart test',
          ),
        ],
        gone: ['call-dart-test'],
      );
      await deliver(tester);

      expect(onLine('dart test'), findsNothing);
    });

    testWidgets('when its turn ends, '
        'then the line starts folding away.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(drawing.copyWith(state: AgentState.idle));
      await deliver(tester);
      await tester.pump(midMotion);

      expect(openOf(tester), inExclusiveRange(0, 1));
    });

    testWidgets('when its turn ends, '
        'then the line keeps its words as it folds away.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(
        drawing.copyWith(state: AgentState.idle, status: 'Done'),
      );
      await deliver(tester);
      await tester.pump(midMotion);

      expect(onLine('Drawing the Projects view'), findsOneWidget);
    });

    testWidgets('when its turn ends, '
        'then within motion.md\'s limit the line is gone.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(drawing.copyWith(state: AgentState.idle));
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(find.byType(LiveLine), findsNothing);
    });
  });

  group('Given Design pages open with its agent done,', () {
    final drawing = ChatState.designPages.copyWith(
      status: 'Drawing the Projects view',
      since: DateTime(2026, 11, 6, 14, 31),
    );

    testWidgets('when it starts working on the Projects view, '
        'then the line starts opening.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(drawing);
      await deliver(tester);
      await tester.pump(midMotion);

      expect(openOf(tester), inExclusiveRange(0, 1));
    });

    testWidgets('when it starts working on the Projects view, '
        'then within motion.md\'s limit the line shows whole.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(drawing);
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(openOf(tester), 1);
    });
  });

  testWidgets('Given reduced motion and Design pages open with its agent '
      'done, '
      'when it starts working on the Projects view, '
      'then the next frame shows the line whole, with nothing running.', (
    tester,
  ) async {
    setReducedMotion(tester);
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.chats = chatsWith(
      ChatState.designPages.copyWith(status: 'Drawing the Projects view'),
    );
    await deliver(tester);

    expect((openOf(tester), tester.hasRunningAnimations), (1.0, false));
  });

  testWidgets('Given reduced motion and Design pages open, its agent working '
      'on the Projects view, '
      'when its turn ends, '
      'then the next frame shows the line gone, with nothing running.', (
    tester,
  ) async {
    setReducedMotion(tester);
    final drawing = ChatState.designPages.copyWith(
      status: 'Drawing the Projects view',
    );
    final backend = FakeBackend(chats: chatsWith(drawing));
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.chats = chatsWith(drawing.copyWith(state: AgentState.idle));
    await deliver(tester);
    await tester.pump();

    expect(
      (find.byType(LiveLine).evaluate().length, tester.hasRunningAnimations),
      (0, false),
    );
  });

  testWidgets('Given Search open with its agent done, '
      'when its chat opens, '
      'then nothing in its thread says what the agent does.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    await showChat(tester, ChatState.search.id);

    expect(find.byType(LiveLine), findsNothing);
  });

  testWidgets('Given Design pages open, its agent working with no words '
      'from hc, '
      'when its chat opens, '
      'then the line says Working…, its face moving.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(chats: chatsWith(ChatState.designPages)),
    );

    await showChat(tester, ChatState.designPages.id);

    expect(onLine('Working…'), findsOneWidget);
  });

  testWidgets('Given Design pages open, its agent working with no time from '
      'the server, '
      'when its chat opens, '
      'then the line counts nothing.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: chatsWith(
          ChatState.designPages.copyWith(status: 'Drawing the Projects view'),
        ),
      ),
    );

    await showChat(tester, ChatState.designPages.id);

    expect(
      find.descendant(
        of: find.byType(LiveLine),
        matching: find.textContaining(RegExp(r'^\d[\d:]* s?$')),
      ),
      findsNothing,
    );
  });

  testWidgets('Given Design pages open, its agent working, with a message '
      'you queued, '
      'when its chat opens, '
      'then the line sits above your queued message.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: chatsWith(
          ChatState.designPages.copyWith(status: 'Drawing the Projects view'),
        ),
        threads: {
          ChatState.designPages.id: [
            YourMessage(
              id: 'later',
              at: DateTime(2026, 11, 6, 14, 30),
              text: 'And the empty state.',
              queued: true,
            ),
          ],
        },
      ),
    );

    await showChat(tester, ChatState.designPages.id);

    expect(
      tester.getRect(onLine('Drawing the Projects view…')).bottom,
      lessThan(tester.getRect(messageOf('And the empty state.')).top),
    );
  });

  testWidgets('Given Search\'s long thread scrolled up from its end, its '
      'agent done, '
      'when its agent starts working, '
      'then what\'s in view stays where it is.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: messages(40)},
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    await tester.drag(find.byType(ThreadView), const Offset(0, 1300));
    await settle(tester);
    final before = tester.getRect(messageOf('Message 20'));

    backend.chats = [
      for (final chat in ChatState.atRest)
        if (chat.id == ChatState.search.id)
          chat.copyWith(
            state: AgentState.working,
            status: 'Capturing B with no search history',
          )
        else
          chat,
    ];
    await deliver(tester);
    await tester.pump(motionLimit);

    expect(tester.getRect(messageOf('Message 20')), before);
  });

  group('Given Design pages open, its agent drawing the Projects view since '
      '14:30:54, at 212k of its window,', () {
    final drawing = ChatState.designPages.copyWith(
      status: 'Drawing the Projects view',
      since: DateTime(2026, 11, 6, 14, 30, 54),
      context: const AgentContext(tokens: 212000, window: 600000),
    );
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: chatsWith(drawing));
    });

    testWidgets('when its row says pausing, its turn still running, '
        'then the line says Ending its turn, then pausing.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(drawing.copyWith(pausing: true));
      await deliver(tester);

      expect(onLine('Ending its turn, then pausing…'), findsOneWidget);
    });

    testWidgets('when its row says pausing, its turn still running, '
        'then its time alone ends the line, with no Stop.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(drawing.copyWith(pausing: true));
      await deliver(tester);

      expect(lineStop, findsNothing);
      expect(
        tester.getRect(onLine('6 s')).right,
        moreOrLessEquals(tester.getRect(find.byType(LiveLine)).right),
      );
    });

    group('its call of dart test since 14:30:30 with no result yet,', () {
      final dartTest = ToolCall(
        id: 'dart-test',
        at: DateTime(2026, 11, 6, 14, 30, 30),
        name: 'Bash',
        summary: 'dart test',
        callId: 'toolu-dart-test',
        running: true,
      );
      final runningIt = drawing.copyWith(
        command: 'dart test',
        commandSince: DateTime(2026, 11, 6, 14, 30, 30),
      );

      setUp(() {
        backend = FakeBackend(
          chats: chatsWith(runningIt),
          threads: {
            ChatState.designPages.id: [dartTest],
          },
        );
      });

      testWidgets('when its row says pausing and the line is clicked, '
          'then the call is a line of its run.', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(runningIt.copyWith(pausing: true));
        await deliver(tester);
        await clickLiveLine(tester);

        expect(inRun('dart test'), findsOneWidget);
      });

      testWidgets('when its row says pausing, '
          'then the line says Ending its turn, then pausing, in place of the '
          'call.', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(runningIt.copyWith(pausing: true));
        await deliver(tester);

        expect(
          (
            onLine('Ending its turn, then pausing…').evaluate().length,
            onLine('dart test').evaluate().length,
          ),
          (1, 0),
        );
      });
    });

    group('its latest step a thinking,', () {
      setUp(() {
        backend = FakeBackend(
          chats: chatsWith(drawing),
          threads: {
            ChatState.designPages.id: [
              Thinking(id: 'thinking', at: DateTime(2026, 11, 6, 14, 30, 58)),
            ],
          },
        );
      });

      testWidgets('when its row says pausing, '
          'then the line says Ending its turn, then pausing, in place of '
          'Thinking.', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(drawing.copyWith(pausing: true));
        await deliver(tester);

        expect(
          (
            onLine('Ending its turn, then pausing…').evaluate().length,
            onLineSaying('Thinking').evaluate().length,
          ),
          (1, 0),
        );
      });
    });

    testWidgets('when its row says its pause compacts it, since 14:30:30, '
        'then the line says Compacting 212k, then pausing.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(
        drawing.copyWith(
          pausing: true,
          compactingSince: DateTime(2026, 11, 6, 14, 30, 30),
        ),
      );
      await deliver(tester);

      expect(onLine('Compacting 212k, then pausing…'), findsOneWidget);
    });

    testWidgets('when its row says its pause compacts it, since 14:30:30, '
        'then the line counts from the compaction\'s start, 30 s.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(
        drawing.copyWith(
          pausing: true,
          compactingSince: DateTime(2026, 11, 6, 14, 30, 30),
        ),
      );
      await deliver(tester);

      expect(onLine('30 s'), findsOneWidget);
    });

    testWidgets('when its row says its pause compacts it, since 14:30:30, '
        'then its time alone ends the line, with no Stop.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(
        drawing.copyWith(
          pausing: true,
          compactingSince: DateTime(2026, 11, 6, 14, 30, 30),
        ),
      );
      await deliver(tester);

      expect(lineStop, findsNothing);
      expect(
        tester.getRect(onLine('30 s')).right,
        moreOrLessEquals(tester.getRect(find.byType(LiveLine)).right),
      );
    });

    testWidgets('when its turn ends with its row saying pausing, '
        'then the line stays whole, saying Pausing.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(
        drawing.copyWith(state: AgentState.idle, pausing: true),
      );
      await deliver(tester);
      await tester.pump(motionLimit);

      expect((openOf(tester), onLine('Pausing').evaluate().length), (1.0, 1));
    });
  });

  testWidgets('Given Design pages open, its agent at rest as it pauses, its '
      'terminal on its way out, '
      'when it pauses, '
      'then within motion.md\'s limit the line is gone.', (tester) async {
    final stopping = ChatState.designPages.copyWith(
      state: AgentState.idle,
      running: false,
      pausing: true,
    );
    final backend = FakeBackend(chats: chatsWith(stopping));
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.chats = chatsWith(
      stopping.copyWith(
        agentId: null,
        pausing: false,
        pausedAt: DateTime(2026, 11, 6, 14, 31),
      ),
    );
    await deliver(tester);
    await tester.pump(motionLimit);
    await tester.pump();

    expect(find.byType(LiveLine), findsNothing);
  });

  group(
    'Given Design pages open, its agent at rest at 212k of its window,',
    () {
      final resting = ChatState.designPages.copyWith(
        state: AgentState.idle,
        running: false,
        context: const AgentContext(tokens: 212000, window: 600000),
      );
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: chatsWith(resting));
      });

      testWidgets('when a compaction you asked for goes in at 14:30:30, before '
          'hc tells it at work, '
          'then the line says Compacting 212k.', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(
          resting.copyWith(compactingSince: DateTime(2026, 11, 6, 14, 30, 30)),
        );
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(onLine('Compacting 212k'), findsOneWidget);
      });

      testWidgets(
        'when it works on a compaction you asked for, since 14:30:30, '
        'then the line counts from the compaction\'s start, 30 s.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(
            resting.copyWith(
              state: AgentState.working,
              since: DateTime(2026, 11, 6, 14, 30, 54),
              compactingSince: DateTime(2026, 11, 6, 14, 30, 30),
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(onLine('30 s'), findsOneWidget);
        },
      );

      testWidgets(
        'when it works on a compaction you asked for, since 14:30:30, '
        'then its time alone ends the line, with no Stop.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(
            resting.copyWith(
              state: AgentState.working,
              since: DateTime(2026, 11, 6, 14, 30, 54),
              compactingSince: DateTime(2026, 11, 6, 14, 30, 30),
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(lineStop, findsNothing);
          expect(
            tester.getRect(onLine('30 s')).right,
            moreOrLessEquals(tester.getRect(find.byType(LiveLine)).right),
          );
        },
      );
    },
  );

  testWidgets('Given Design pages open, its agent at rest with no context '
      'known, '
      'when a compaction you asked for goes in, '
      'then the line says Compacting.', (tester) async {
    final resting = ChatState.designPages.copyWith(
      state: AgentState.idle,
      running: false,
    );
    final backend = FakeBackend(chats: chatsWith(resting));
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.chats = chatsWith(
      resting.copyWith(compactingSince: DateTime(2026, 11, 6, 14, 30, 30)),
    );
    await deliver(tester);
    await tester.pump(motionLimit);

    expect(onLine('Compacting'), findsOneWidget);
  });

  testWidgets('Given Design pages open, its agent stopped at its own dialog '
      'as it pauses, '
      'when its chat opens, '
      'then nothing in its thread says what the agent does.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: chatsWith(
          ChatState.designPages.copyWith(
            state: AgentState.stopped,
            stop: AgentStop.ownDialog,
            pausing: true,
          ),
        ),
      ),
    );

    await showChat(tester, ChatState.designPages.id);

    expect(find.byType(LiveLine), findsNothing);
  });

  testWidgets(
    'Given Design pages open, its agent at work on more than its line holds, '
    'when its chat opens, '
    "then its Stop and its time keep to the line's end, its words giving way before them.",
    (tester) async {
      const words =
          "Capturing the Projects view in both themes at the drawing's size, "
          "then comparing each capture with the page's own, pixel by pixel, "
          'before writing up whatever differs';
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: chatsWith(
            ChatState.designPages.copyWith(
              status: words,
              since: DateTime(2026, 11, 6, 14, 30, 54),
            ),
          ),
        ),
      );

      await showChat(tester, ChatState.designPages.id);

      final stop = tester.getRect(lineStop);
      expect(
        stop.left - tester.getRect(onLine('$words…')).right,
        inInclusiveRange(0, stop.width),
      );
      expect(
        tester.getRect(onLine('6 s')).right,
        moreOrLessEquals(tester.getRect(find.byType(LiveLine)).right),
      );
    },
  );

  group(
    'Given Design pages open in its folder, its agent writing ruddr_flutter/lib/src/shell/live_line.dart since 14:29:48,',
    () {
      const path =
          '${FileState.folder}/ruddr_flutter/lib/src/shell/live_line.dart';
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [
            for (final chat in FileState.chats)
              if (chat.id == FileState.designPages.id)
                FileState.designPages.copyWith(
                  state: AgentState.working,
                  command: path,
                  commandSince: DateTime(2026, 11, 6, 14, 29, 48),
                )
              else
                chat,
          ],
          threads: {
            FileState.designPages.id: [
              YourMessage(
                id: 'ask',
                at: DateTime(2026, 11, 6, 14, 20),
                text: 'Draw the live line as its run draws it.',
              ),
              ToolCall(
                id: 'write',
                at: DateTime(2026, 11, 6, 14, 29, 48),
                name: 'Write',
                summary: path,
                callId: 'toolu-write',
                running: true,
              ),
            ],
          },
        );
      });

      testWidgets(
        'when its chat opens, '
        'then the line reads Write, live_line.dart and ruddr_flutter/lib/src/shell.',
        (tester) async {
          await pumpApp(tester, backend: backend);

          await showChat(tester, FileState.designPages.id);

          expect(wordsOf(tester, 'Write'), [
            'Write',
            'live_line.dart',
            'ruddr_flutter/lib/src/shell',
          ]);
        },
      );

      testWidgets("when the pointer rests on its file's name on the desktop, "
          'then its tip shows the whole path alone, with no Click to copy.', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, FileState.designPages.id);

        final pointer = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        addTearDown(pointer.removePointer);
        await pointer.addPointer(location: Offset.zero);
        await pointer.moveTo(tester.getCenter(onLine('live_line.dart')));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(find.byTooltip(path), findsOneWidget);
        expect(find.text(path, findRichText: true), findsOneWidget);
      });
    },
  );

  group(
    'Given Design pages open in its folder, hc saying since 14:29:48 that its agent is Writing, with the whole path of ruddr_flutter/lib/src/shell/live_line.dart,',
    () {
      const path =
          '${FileState.folder}/ruddr_flutter/lib/src/shell/live_line.dart';
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [
            for (final chat in FileState.chats)
              if (chat.id == FileState.designPages.id)
                FileState.designPages.copyWith(
                  state: AgentState.working,
                  status: 'Writing $path',
                  since: DateTime(2026, 11, 6, 14, 29, 48),
                )
              else
                chat,
          ],
          threads: {
            FileState.designPages.id: [
              YourMessage(
                id: 'ask',
                at: DateTime(2026, 11, 6, 14, 20),
                text: 'Draw the live line as its run draws it.',
              ),
            ],
          },
        );
      });

      testWidgets(
        'when its chat opens, '
        'then the line reads Writing, live_line.dart and ruddr_flutter/lib/src/shell.',
        (tester) async {
          await pumpApp(tester, backend: backend);

          await showChat(tester, FileState.designPages.id);

          expect(wordsOf(tester, 'Writing'), [
            'Writing',
            'live_line.dart',
            'ruddr_flutter/lib/src/shell',
          ]);
        },
      );

      testWidgets("when the pointer rests on its file's name on the desktop, "
          'then its tip shows the whole path alone.', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, FileState.designPages.id);

        final pointer = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        addTearDown(pointer.removePointer);
        await pointer.addPointer(location: Offset.zero);
        await pointer.moveTo(tester.getCenter(onLine('live_line.dart')));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(find.byTooltip(path), findsOneWidget);
        expect(find.text(path, findRichText: true), findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given Design pages open in its folder, its agent's card naming ruddr_flutter/lib/src/shell/live_line.dart by its whole path since 14:29:48, before its thread has the call, "
    'when its chat opens, '
    'then the line reads live_line.dart and ruddr_flutter/lib/src/shell.',
    (tester) async {
      const path =
          '${FileState.folder}/ruddr_flutter/lib/src/shell/live_line.dart';
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            for (final chat in FileState.chats)
              if (chat.id == FileState.designPages.id)
                FileState.designPages.copyWith(
                  state: AgentState.working,
                  command: path,
                  commandSince: DateTime(2026, 11, 6, 14, 29, 48),
                )
              else
                chat,
          ],
          threads: {
            FileState.designPages.id: [
              YourMessage(
                id: 'ask',
                at: DateTime(2026, 11, 6, 14, 20),
                text: 'Draw the live line as its run draws it.',
              ),
            ],
          },
        ),
      );

      await showChat(tester, FileState.designPages.id);

      expect(wordsOf(tester, 'live_line.dart'), [
        'live_line.dart',
        'ruddr_flutter/lib/src/shell',
      ]);
    },
  );

  testWidgets(
    "Given the phone, Design pages' agent working on the Projects view for six seconds, "
    'when its chat opens, '
    "then a Stop stands just before the line's time.",
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: chatsWith(
            ChatState.designPages.copyWith(
              status: 'Drawing the Projects view',
              since: DateTime(2026, 11, 6, 14, 30, 54),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Design pages · herdr'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      final stop = tester.getRect(lineStop);
      expect(
        tester.getRect(onLine('6 s')).left - stop.right,
        inInclusiveRange(0, stop.width),
      );
    },
  );

  test("Given an agent at 212k whose model Claude's settings give no window, "
      'when its pause compacts it, '
      'then the line says Compacting 212k, then pausing.', () {
    final label = underwayLabel(
      Underway.pauseCompacting,
      const AgentContext(tokens: 212000),
    );

    expect(label, 'Compacting 212k, then pausing');
  });
}
