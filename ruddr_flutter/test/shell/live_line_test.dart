import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/pause_all.dart';
import 'package:ruddr_flutter/src/model/project.dart' show ProjectRenaming;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/builds.dart' show workUnder;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'team_lines_test.dart' show wordsOf;
import '../support/keys.dart' show findTip;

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
  matching: findTip('Stop'),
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

/// What the line of what the agent does now reads, text by text: what
/// names its step, then its time.
List<String?> lineReads(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(LiveLine), matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan?.toPlainText(),
];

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

/// Every project, kestrel's rename under way.
final _kestrelRenaming = [
  for (final project in Projects.all)
    project.id == Projects.kestrel.id
        ? project.renamed(renaming: const ProjectRenaming(name: 'kite'))
        : project,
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

    testWidgets(
      'when another second passes, '
      'then its time counts it alone, nothing else of the line built again (A623).',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
        await tester.pump(const Duration(seconds: 1));

        final work = await workUnder(
          find.byType(LiveLine),
          apart: find.byWidgetPredicate(
            (widget) => widget is Elapsed || widget is Avatar && widget.working,
          ),
          () => tester.pump(const Duration(seconds: 1)),
        );

        expect(
          (built: work.built, counted: onLine('8 s').evaluate().length),
          (built: 0, counted: 1),
        );
      },
    );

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

    testWidgets(
      'when its card names its call of dart test, '
      "then the line still reads the agent's words alone and the turn's 6 s.",
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(
          drawing.copyWith(
            command: 'dart test',
            commandSince: DateTime(2026, 11, 6, 14, 29, 48),
          ),
        );
        await deliver(tester);

        expect(lineReads(tester), ['Drawing the Projects view…', '6 s']);
      },
    );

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
        "then the line keeps the turn's count, 6 s.", (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.chats = chatsWith(
        drawing.copyWith(
          command: 'dart test',
          commandSince: DateTime(2026, 11, 6, 14, 29, 48),
        ),
      );
      await deliver(tester);

      expect(
        (onLine('6 s').evaluate().length, onLine('1:12').evaluate().length),
        (1, 0),
      );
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

      testWidgets(
        "when the transcript brings the call before the agent's state says it runs it, "
        "then the line still reads the agent's words alone and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [dartTest]);
          await deliver(tester);

          expect(lineReads(tester), ['Drawing the Projects view…', '6 s']);
        },
      );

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

  testWidgets(
    "Given Design pages' long thread read a little up from its end, the line still in view, its agent at work on its call of dart test with no words of its own, "
    'when it asks your Allow? for the call at 14:30:58, hc saying what it asks, '
    'then the line holds its place reading nothing, its count gone, as it folds for the card at the end.',
    (tester) async {
      final working = ChatState.designPages.copyWith(
        machineAtWork: true,
        since: DateTime(2026, 11, 6, 14, 30, 54),
      );
      final backend = FakeBackend(
        chats: chatsWith(working),
        threads: {
          ChatState.designPages.id: [
            ...messages(40),
            ToolCall(
              id: 'dart-test',
              at: DateTime(2026, 11, 6, 14, 30, 58),
              name: 'Bash',
              summary: 'dart test',
              callId: 'toolu-dart-test',
              running: true,
            ),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      await tester.drag(find.byType(ThreadView), const Offset(0, 60));
      await tester.pump(motionLimit);

      backend.chats = chatsWith(
        working.copyWith(
          state: AgentState.idle,
          word: 'blocked',
          machineAtWork: false,
          since: DateTime(2026, 11, 6, 14, 30, 58),
          status: 'approve Bash: dart test',
          approvals: [
            Approval(
              id: 'allow-dart-test',
              summary: 'dart test',
              requestedAt: DateTime(2026, 11, 6, 14, 30, 58),
              tool: 'Bash',
            ),
          ],
        ),
      );
      await deliver(tester);

      expect(find.byType(LiveLine), findsOneWidget);
      expect(lineReads(tester), isEmpty);
    },
  );

  group(
    "Given Design pages' long thread read a little up from its end, the line still in view naming flutter build web, which its agent left running once its turn ended, since 14:20,",
    () {
      final background = ChatState.designPages.copyWith(
        state: AgentState.idle,
        word: 'done',
        machineAtWork: false,
        running: true,
        command: 'flutter build web',
        commandSince: DateTime(2026, 11, 6, 14, 20),
      );
      final mail = FromAgent(
        id: 'new-ask',
        at: DateTime(2026, 11, 6, 14, 30, 54),
        text: 'Run the focused test.',
        terminal: 't7',
      );
      final working = background.copyWith(
        state: AgentState.working,
        word: 'working',
        machineAtWork: true,
        since: DateTime(2026, 11, 6, 14, 30, 54),
        command: 'dart test',
        commandSince: DateTime(2026, 11, 6, 14, 30, 58),
      );

      testWidgets(
        "when a teammate's mail starts a new turn at 14:30:54, its card naming its call of dart test, "
        "then the line reads the new turn as it goes, Working… for its 6 s, never the card's call nor the build.",
        (tester) async {
          final backend = FakeBackend(
            chats: chatsWith(background),
            threads: {ChatState.designPages.id: messages(40)},
          );
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          await tester.drag(find.byType(ThreadView), const Offset(0, 60));
          await tester.pump(motionLimit);

          backend.write(ChatState.designPages.id, [mail]);
          backend.chats = chatsWith(working);
          await deliver(tester);

          expect(lineReads(tester), ['Working…', '6 s']);
        },
      );

      testWidgets(
        "when a teammate's mail starts a new turn at 14:30:54, and its thread brings the call of dart test its card names, the agent saying it is Running the tests, "
        "then the line reads the agent's words for the new turn, counting its 6 s.",
        (tester) async {
          final backend = FakeBackend(
            chats: chatsWith(background),
            threads: {ChatState.designPages.id: messages(40)},
          );
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          await tester.drag(find.byType(ThreadView), const Offset(0, 60));
          await tester.pump(motionLimit);

          backend.write(ChatState.designPages.id, [
            mail,
            ToolCall(
              id: 'dart-test',
              at: DateTime(2026, 11, 6, 14, 30, 58),
              name: 'Bash',
              summary: 'dart test',
              callId: 'toolu-dart-test',
              running: true,
            ),
          ]);
          backend.chats = chatsWith(
            working.copyWith(status: 'Running the tests'),
          );
          await deliver(tester);

          expect(lineReads(tester), ['Running the tests…', '6 s']);
        },
      );

      testWidgets(
        'when flutter build web reports back, its agent at rest, '
        'then the line holds its place reading nothing, the build neither named nor counted.',
        (tester) async {
          final backend = FakeBackend(
            chats: chatsWith(background),
            threads: {ChatState.designPages.id: messages(40)},
          );
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          await tester.drag(find.byType(ThreadView), const Offset(0, 60));
          await tester.pump(motionLimit);

          backend.chats = chatsWith(
            ChatState.designPages.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
              running: false,
            ),
          );
          await deliver(tester);

          expect(find.byType(LiveLine), findsOneWidget);
          expect(lineReads(tester), isEmpty);
        },
      );
    },
  );

  group(
    "Given Design pages' long thread read a little up from its end, the line still in view, its agent at work on your ask since 14:30:54 with no words of its own,",
    () {
      final working = ChatState.designPages.copyWith(
        machineAtWork: true,
        since: DateTime(2026, 11, 6, 14, 30, 54),
      );

      testWidgets(
        'when its thread brings its call of dart test, which waits below what you read, '
        'then the line names the call, counting the turn, 6 s, as at the end.',
        (tester) async {
          final backend = FakeBackend(
            chats: chatsWith(working),
            threads: {ChatState.designPages.id: messages(40)},
          );
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          await tester.drag(find.byType(ThreadView), const Offset(0, 60));
          await tester.pump(motionLimit);

          backend.write(ChatState.designPages.id, [
            ToolCall(
              id: 'dart-test',
              at: DateTime(2026, 11, 6, 14, 30, 58),
              name: 'Bash',
              summary: 'dart test',
              callId: 'toolu-dart-test',
              running: true,
            ),
          ]);
          await deliver(tester);

          expect(lineReads(tester), ['dart test', '6 s']);
        },
      );

      testWidgets(
        'when its turn ends at 14:30:54 with flutter build web left running since 14:29:48, '
        'then the line names the build, and since when it runs, 14:29 (held/p1 A).',
        (tester) async {
          final backend = FakeBackend(
            chats: chatsWith(working),
            threads: {ChatState.designPages.id: messages(40)},
          );
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          await tester.drag(find.byType(ThreadView), const Offset(0, 60));
          await tester.pump(motionLimit);

          backend.write(ChatState.designPages.id, [
            ToolCall(
              id: 'build',
              at: DateTime(2026, 11, 6, 14, 29, 48),
              name: 'Bash',
              summary: 'flutter build web',
            ),
            AgentMessage(
              id: 'end',
              at: DateTime(2026, 11, 6, 14, 30, 54),
              text: 'The build is running in the background.',
            ),
          ]);
          backend.chats = chatsWith(
            working.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
              running: true,
              command: 'flutter build web',
              commandSince: DateTime(2026, 11, 6, 14, 29, 48),
            ),
          );
          await deliver(tester);

          expect(lineReads(tester), ['flutter build web', ' · since 14:29']);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' long thread read a little up from its end, the line in view naming flutter build web, left running since 14:20 once its turn ended, hc saying The build is running in the background, "
    'when the build reports back, the line holding its place empty, and you come back to the end, '
    'then the line folds away empty, with no words and no count.',
    (tester) async {
      final background = ChatState.designPages.copyWith(
        state: AgentState.idle,
        word: 'done',
        machineAtWork: false,
        status: 'The build is running in the background',
        since: DateTime(2026, 11, 6, 14, 29, 54),
        running: true,
        command: 'flutter build web',
        commandSince: DateTime(2026, 11, 6, 14, 20),
      );
      final backend = FakeBackend(
        chats: chatsWith(background),
        threads: {ChatState.designPages.id: messages(40)},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      await tester.drag(find.byType(ThreadView), const Offset(0, 60));
      await tester.pump(motionLimit);

      backend.chats = chatsWith(
        ChatState.designPages.copyWith(
          state: AgentState.idle,
          word: 'done',
          machineAtWork: false,
          status: 'The build is running in the background',
          since: DateTime(2026, 11, 6, 14, 29, 54),
          running: false,
        ),
      );
      await deliver(tester);
      await tester.drag(find.byType(ThreadView), const Offset(0, -60));
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        (
          folding: openOf(tester) > 0 && openOf(tester) < 1,
          reads: lineReads(tester).join(' | '),
        ),
        (folding: true, reads: ''),
      );
    },
  );

  testWidgets(
    "Given Design pages' long thread with its run open, read a little up from its end, its agent at work since 14:30:54 on dart test after dart --version, "
    'when the call stops for your Allow?, '
    "then what you read stays where it was: the line and the run's dart --version keep their places, and dart test doesn't join the run.",
    (tester) async {
      final working = ChatState.designPages.copyWith(
        machineAtWork: true,
        since: DateTime(2026, 11, 6, 14, 30, 54),
      );
      final backend = FakeBackend(
        chats: chatsWith(working),
        threads: {
          ChatState.designPages.id: [
            ...messages(40),
            ToolCall(
              id: 'previous',
              at: DateTime(2026, 11, 6, 14, 30, 55),
              name: 'Bash',
              summary: 'dart --version',
            ),
            ToolCall(
              id: 'dart-test',
              at: DateTime(2026, 11, 6, 14, 30, 58),
              name: 'Bash',
              summary: 'dart test',
              callId: 'toolu-dart-test',
              running: true,
            ),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      await clickLiveLine(tester);
      await tester.drag(find.byType(ThreadView), const Offset(0, 60));
      await tester.pump(motionLimit);
      final line = tester.getRect(find.byType(LiveLine));
      final previous = tester.getRect(inRun('dart --version'));

      backend.chats = chatsWith(
        working.copyWith(
          state: AgentState.idle,
          word: 'blocked',
          machineAtWork: false,
          since: DateTime(2026, 11, 6, 14, 30, 58),
          status: 'approve Bash: dart test',
          approvals: [
            Approval(
              id: 'allow-dart-test',
              summary: 'dart test',
              requestedAt: DateTime(2026, 11, 6, 14, 30, 58),
              tool: 'Bash',
            ),
          ],
        ),
      );
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(
        (
          line: tester.getRect(find.byType(LiveLine)),
          previous: tester.getRect(inRun('dart --version')),
          joined: inRun('dart test').evaluate().length,
        ),
        (line: line, previous: previous, joined: 0),
      );
    },
  );

  group(
    'Given Design pages open, its agent at work on your ask since 14:30:54, six seconds before the drawing, with no words of its own yet,',
    () {
      final working = ChatState.designPages.copyWith(
        since: DateTime(2026, 11, 6, 14, 30, 54),
      );
      final dartTest = ToolCall(
        id: 'dart-test',
        at: DateTime(2026, 11, 6, 14, 30, 58),
        name: 'Bash',
        summary: 'dart test',
        callId: 'toolu-dart-test',
        running: true,
      );
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: chatsWith(working),
          threads: {
            ChatState.designPages.id: [
              YourMessage(
                id: 'ask',
                at: DateTime(2026, 11, 6, 14, 30, 54),
                text: 'Run the tests.',
              ),
            ],
          },
        );
      });

      testWidgets('when its chat opens, '
          "then the line reads Working… and the turn's 6 s.", (tester) async {
        await pumpApp(tester, backend: backend);

        await showChat(tester, ChatState.designPages.id);

        expect(lineReads(tester), ['Working…', '6 s']);
      });

      testWidgets('when its thread brings a thinking, '
          "then the line reads Thinking… and the turn's 6 s.", (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.write(ChatState.designPages.id, [
          Thinking(id: 'thinking', at: DateTime(2026, 11, 6, 14, 30, 57)),
        ]);
        await deliver(tester);

        expect(lineReads(tester), ['Thinking…', '6 s']);
      });

      testWidgets(
        'when its card names its call of dart test since 14:30:58, before its thread has it, '
        "then the line still reads Working… and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(
            working.copyWith(
              command: 'dart test',
              commandSince: DateTime(2026, 11, 6, 14, 30, 58),
            ),
          );
          await deliver(tester);

          expect(lineReads(tester), ['Working…', '6 s']);
        },
      );

      testWidgets(
        'when its thread brings a call with no summary, as a read of its to-do list, '
        "then the line reads Working… and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [
            ToolCall(
              id: 'task-list',
              at: DateTime(2026, 11, 6, 14, 30, 58),
              name: 'TaskList',
              summary: '',
              callId: 'toolu-task-list',
              running: true,
            ),
          ]);
          backend.chats = chatsWith(
            working.copyWith(
              command: 'TaskList',
              commandSince: DateTime(2026, 11, 6, 14, 30, 58),
            ),
          );
          await deliver(tester);

          expect(lineReads(tester), ['Working…', '6 s']);
        },
      );

      testWidgets(
        'when its call of dart test ends before its card says so, '
        "then the line still reads dart test, its next step not yet come, and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [dartTest]);
          backend.chats = chatsWith(
            working.copyWith(
              command: 'dart test',
              commandSince: DateTime(2026, 11, 6, 14, 30, 58),
            ),
          );
          await deliver(tester);

          backend.endCall(ChatState.designPages.id, 'toolu-dart-test');
          await deliver(tester);

          expect(lineReads(tester), ['dart test', '6 s']);
        },
      );

      testWidgets(
        'when its call of dart test ends as it takes a message you queued while the call ran, '
        'then the line folding away over your message no longer names the call.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [
            dartTest,
            YourMessage(
              id: 'live:q:1',
              at: DateTime(2026, 11, 6, 14, 30, 59),
              text: 'And the empty state.',
              queued: true,
            ),
          ]);
          backend.chats = chatsWith(
            working.copyWith(
              command: 'dart test',
              commandSince: DateTime(2026, 11, 6, 14, 30, 58),
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          backend.endCall(ChatState.designPages.id, 'toolu-dart-test');
          backend.write(
            ChatState.designPages.id,
            [
              YourMessage(
                id: 'taken',
                at: DateTime(2026, 11, 6, 14, 30, 59),
                text: 'And the empty state.',
              ),
            ],
            gone: ['live:q:1'],
          );
          backend.chats = chatsWith(working);
          await deliver(tester);
          await tester.pump(midMotion);

          expect(onLine('dart test'), findsNothing);
        },
      );

      testWidgets(
        'when its thread brings its call of dart test since 14:30:58, '
        "then the line reads the call's command alone, with no tool's name, and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [dartTest]);
          await deliver(tester);

          expect(lineReads(tester), ['dart test', '6 s']);
        },
      );

      testWidgets(
        'when its thread brings its call of dart test, and the agent says it is Running the tests, '
        "then the line reads the agent's words alone and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [dartTest]);
          backend.chats = chatsWith(
            working.copyWith(
              status: 'Running the tests',
              command: 'dart test',
              commandSince: DateTime(2026, 11, 6, 14, 30, 58),
            ),
          );
          await deliver(tester);

          expect(lineReads(tester), ['Running the tests…', '6 s']);
        },
      );

      testWidgets(
        'when the agent, saying it is Running the tests on its call of dart test, has the call end, '
        "then the line still reads the agent's words alone and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          final running = working.copyWith(status: 'Running the tests');
          backend.write(ChatState.designPages.id, [dartTest]);
          backend.chats = chatsWith(
            running.copyWith(
              command: 'dart test',
              commandSince: DateTime(2026, 11, 6, 14, 30, 58),
            ),
          );
          await deliver(tester);

          backend.endCall(ChatState.designPages.id, 'toolu-dart-test');
          backend.chats = chatsWith(running);
          await deliver(tester);

          expect(lineReads(tester), ['Running the tests…', '6 s']);
        },
      );

      testWidgets(
        'when the agent, Running the tests on its call of dart test, ends it and starts reading the test log, saying so, '
        "then the line reads the agent's new words alone and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [dartTest]);
          backend.chats = chatsWith(
            working.copyWith(
              status: 'Running the tests',
              command: 'dart test',
              commandSince: DateTime(2026, 11, 6, 14, 30, 58),
            ),
          );
          await deliver(tester);

          backend.endCall(ChatState.designPages.id, 'toolu-dart-test');
          backend.write(ChatState.designPages.id, [
            ToolCall(
              id: 'read-log',
              at: DateTime(2026, 11, 6, 14, 30, 59),
              name: 'Read',
              summary: '/tmp/test.log',
              callId: 'toolu-read-log',
              running: true,
            ),
          ]);
          backend.chats = chatsWith(
            working.copyWith(
              status: 'Reading the test log',
              command: '/tmp/test.log',
              commandSince: DateTime(2026, 11, 6, 14, 30, 59),
            ),
          );
          await deliver(tester);

          expect(lineReads(tester), ['Reading the test log…', '6 s']);
        },
      );

      testWidgets(
        'when it asks your Allow? for its call of dart test at 14:30:58, and once you allow it comes back to work at 14:30:59, saying it is Running the tests, '
        "then the line reads the agent's words alone, counting from its return, 1 s.",
        (tester) async {
          final ask = Approval(
            id: 'allow-dart-test',
            summary: 'dart test',
            requestedAt: DateTime(2026, 11, 6, 14, 30, 58),
            tool: 'Bash',
          );
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [dartTest]);
          backend.chats = chatsWith(working.copyWith(machineAtWork: true));
          await deliver(tester);

          backend.chats = chatsWith(
            working.copyWith(
              state: AgentState.idle,
              word: 'blocked',
              machineAtWork: false,
              since: DateTime(2026, 11, 6, 14, 30, 58),
              status: 'approve Bash: dart test',
              approvals: [ask],
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);
          backend.endApproval(
            ChatState.designPages.id,
            ask,
            end: ApprovalEnd.allowed,
          );
          backend.chats = chatsWith(
            working.copyWith(
              word: 'working',
              machineAtWork: true,
              since: DateTime(2026, 11, 6, 14, 30, 59),
              status: 'Running the tests',
            ),
          );
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(lineReads(tester), ['Running the tests…', '1 s']);
        },
      );
    },
  );

  group(
    'Given Design pages open, its Codex agent at work on your ask since 14:30:54, six seconds before the drawing, with no words of its own yet,',
    () {
      final working = Chat(
        id: ChatState.designPages.id,
        name: ChatState.designPages.name,
        project: ChatState.designPages.project,
        projectId: ChatState.designPages.projectId,
        palette: ChatState.designPages.palette,
        folder: ChatState.designPages.folder,
        seed: ChatState.designPages.seed,
        kind: AgentKind.codex,
        state: AgentState.working,
        running: true,
        since: DateTime(2026, 11, 6, 14, 30, 54),
      );
      final dartTest = ToolCall(
        id: 'call-dart-test',
        at: DateTime(2026, 11, 6, 14, 30, 58),
        name: 'exec_command',
        summary: 'dart test',
        callId: 'call-dart-test',
        running: true,
      );
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: chatsWith(working),
          threads: {
            ChatState.designPages.id: [
              YourMessage(
                id: 'ask',
                at: DateTime(2026, 11, 6, 14, 30, 54),
                text: 'Run the tests.',
              ),
            ],
          },
        );
      });

      testWidgets(
        'when its thread brings its call of dart test since 14:30:58, '
        "then the line reads the call's command alone, with no tool's name, and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [dartTest]);
          await deliver(tester);

          expect(lineReads(tester), ['dart test', '6 s']);
        },
      );

      testWidgets(
        'when its card names its call of dart test since 14:30:58, before its thread has it, '
        "then the line still reads Working… and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.chats = chatsWith(
            working.copyWith(
              command: 'dart test',
              commandSince: DateTime(2026, 11, 6, 14, 30, 58),
            ),
          );
          await deliver(tester);

          expect(lineReads(tester), ['Working…', '6 s']);
        },
      );

      testWidgets(
        'when its call of dart test ends, as its execution comes, before its card says it ended, '
        "then the line still reads the call's command, its next step not yet come, and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [dartTest]);
          backend.chats = chatsWith(
            working.copyWith(
              command: 'dart test',
              commandSince: DateTime(2026, 11, 6, 14, 30, 58),
            ),
          );
          await deliver(tester);

          backend.write(
            ChatState.designPages.id,
            [
              ToolCall(
                id: 'execution-dart-test',
                at: DateTime(2026, 11, 6, 14, 30, 59),
                name: 'command',
                summary: 'dart test',
              ),
            ],
            gone: ['call-dart-test'],
          );
          await deliver(tester);

          expect(lineReads(tester), ['dart test', '6 s']);
        },
      );

      testWidgets(
        'when its thread brings its call of dart test, and its newest progress note says Running the tests, '
        "then the line reads the agent's words alone and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [dartTest]);
          backend.chats = chatsWith(
            working.copyWith(status: 'Running the tests'),
          );
          await deliver(tester);

          expect(lineReads(tester), ['Running the tests…', '6 s']);
        },
      );

      testWidgets(
        'when its call of dart test ends, as its execution comes, and a thinking of 14:30:59 comes after it, '
        "then the line reads Thinking… and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [dartTest]);
          await deliver(tester);

          backend.write(
            ChatState.designPages.id,
            [
              ToolCall(
                id: 'execution-dart-test',
                at: DateTime(2026, 11, 6, 14, 30, 59),
                name: 'command',
                summary: 'dart test',
              ),
              Thinking(id: 'thinking', at: DateTime(2026, 11, 6, 14, 30, 59)),
            ],
            gone: ['call-dart-test'],
          );
          await deliver(tester);

          expect(lineReads(tester), ['Thinking…', '6 s']);
        },
      );

      testWidgets(
        'when its call of dart test ends, as its execution comes, and its call of dart analyze comes after it, '
        "then the line reads dart analyze and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [dartTest]);
          await deliver(tester);

          backend.write(
            ChatState.designPages.id,
            [
              ToolCall(
                id: 'execution-dart-test',
                at: DateTime(2026, 11, 6, 14, 30, 59),
                name: 'command',
                summary: 'dart test',
              ),
              ToolCall(
                id: 'call-dart-analyze',
                at: DateTime(2026, 11, 6, 14, 30, 59),
                name: 'exec_command',
                summary: 'dart analyze',
                callId: 'call-dart-analyze',
                running: true,
              ),
            ],
            gone: ['call-dart-test'],
          );
          await deliver(tester);

          expect(lineReads(tester), ['dart analyze', '6 s']);
        },
      );

      testWidgets(
        'when its call of dart test ends, leaving dart test running, the server keeping the call ended until its record lands, '
        "then the line still reads dart test, its next step not yet come, and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [dartTest]);
          await deliver(tester);

          backend.write(ChatState.designPages.id, [dartTest.ended]);
          await deliver(tester);

          expect(lineReads(tester), ['dart test', '6 s']);
        },
      );

      testWidgets(
        'when its call of dart test ends, leaving dart test running, its call of dart analyze comes after it, and the record of dart test lands last, no step of its own, '
        "then the line reads dart analyze and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [dartTest]);
          await deliver(tester);
          backend.write(ChatState.designPages.id, [
            dartTest.ended,
            ToolCall(
              id: 'call-dart-analyze',
              at: DateTime(2026, 11, 6, 14, 30, 59),
              name: 'exec_command',
              summary: 'dart analyze',
              callId: 'call-dart-analyze',
              running: true,
            ),
          ]);
          await deliver(tester);

          backend.write(
            ChatState.designPages.id,
            [
              ToolCall(
                id: 'execution-dart-test',
                at: DateTime(2026, 11, 6, 14, 30, 59),
                name: 'command',
                summary: 'dart test',
                noStep: true,
              ),
            ],
            gone: ['call-dart-test'],
          );
          await deliver(tester);

          expect(lineReads(tester), ['dart analyze', '6 s']);
        },
      );

      testWidgets(
        'when its call of dart test ends, leaving dart test running, a thinking of 14:30:59 comes after it, and the record of dart test lands last, no step of its own, '
        "then the line reads Thinking… and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [dartTest]);
          await deliver(tester);
          backend.write(ChatState.designPages.id, [
            dartTest.ended,
            Thinking(id: 'thinking', at: DateTime(2026, 11, 6, 14, 30, 59)),
          ]);
          await deliver(tester);

          backend.write(
            ChatState.designPages.id,
            [
              ToolCall(
                id: 'execution-dart-test',
                at: DateTime(2026, 11, 6, 14, 30, 59),
                name: 'command',
                summary: 'dart test',
                noStep: true,
              ),
            ],
            gone: ['call-dart-test'],
          );
          await deliver(tester);

          expect(lineReads(tester), ['Thinking…', '6 s']);
        },
      );

      testWidgets(
        'when its thread brings a poll of dart test, which it left running, its card naming dart test since 14:30:58, '
        "then the line reads dart test, the command the poll waits on, never the poll's script, and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [
            ToolCall(
              id: 'call-poll',
              at: DateTime(2026, 11, 6, 14, 30, 59),
              name: 'exec',
              summary:
                  'const r = await tools.write_stdin({session_id: 9292, yield_time_ms: 15000});',
              callId: 'call-poll',
              running: true,
              noStep: true,
            ),
          ]);
          backend.chats = chatsWith(
            working.copyWith(
              command: 'dart test',
              commandSince: DateTime(2026, 11, 6, 14, 30, 58),
            ),
          );
          await deliver(tester);

          expect(lineReads(tester), ['dart test', '6 s']);
        },
      );

      testWidgets(
        'when its call of dart test ends, leaving dart test running, and the record of dart test lands before any other step, standing for the call, '
        "then the line still reads dart test and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [dartTest]);
          await deliver(tester);
          backend.write(ChatState.designPages.id, [dartTest.ended]);
          await deliver(tester);

          backend.write(
            ChatState.designPages.id,
            [
              ToolCall(
                id: 'execution-dart-test',
                at: DateTime(2026, 11, 6, 14, 30, 59),
                name: 'command',
                summary: 'dart test',
              ),
            ],
            gone: ['call-dart-test'],
          );
          await deliver(tester);

          expect(lineReads(tester), ['dart test', '6 s']);
        },
      );

      testWidgets(
        'when it left dart test running, then dart analyze, and its thread brings a poll of dart test, its card naming dart analyze, the newest it left running, '
        "then the line reads dart test, the command the poll waits on, and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [
            dartTest.ended,
            ToolCall(
              id: 'call-dart-analyze',
              at: DateTime(2026, 11, 6, 14, 30, 59),
              name: 'exec_command',
              summary: 'dart analyze',
              callId: 'call-dart-analyze',
            ),
            ToolCall(
              id: 'call-poll',
              at: DateTime(2026, 11, 6, 14, 30, 59),
              name: 'exec',
              summary:
                  'const r = await tools.write_stdin({session_id: 9292, yield_time_ms: 15000});',
              callId: 'call-poll',
              running: true,
              noStep: true,
              waitsOn: 'dart test',
            ),
          ]);
          backend.chats = chatsWith(
            working.copyWith(
              command: 'dart analyze',
              commandSince: DateTime(2026, 11, 6, 14, 30, 59),
            ),
          );
          await deliver(tester);

          expect(lineReads(tester), ['dart test', '6 s']);
        },
      );

      testWidgets(
        'when it left dart test running, then dart analyze, polls dart test, its card naming dart analyze, the newest it left running, and the record of dart analyze lands in its call\'s place, no step of its own as the poll came after the call, '
        "then the line still reads dart test, the command the poll waits on, and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [
            dartTest.ended,
            ToolCall(
              id: 'call-dart-analyze',
              at: DateTime(2026, 11, 6, 14, 30, 59),
              name: 'exec_command',
              summary: 'dart analyze',
              callId: 'call-dart-analyze',
            ),
            ToolCall(
              id: 'call-poll',
              at: DateTime(2026, 11, 6, 14, 30, 59),
              name: 'exec',
              summary:
                  'const r = await tools.write_stdin({session_id: 9292, yield_time_ms: 15000});',
              callId: 'call-poll',
              running: true,
              noStep: true,
              waitsOn: 'dart test',
            ),
          ]);
          backend.chats = chatsWith(
            working.copyWith(
              command: 'dart analyze',
              commandSince: DateTime(2026, 11, 6, 14, 30, 59),
            ),
          );
          await deliver(tester);

          backend.write(
            ChatState.designPages.id,
            [
              ToolCall(
                id: 'execution-dart-analyze',
                at: DateTime(2026, 11, 6, 14, 31),
                name: 'command',
                summary: 'dart analyze',
                noStep: true,
              ),
            ],
            gone: ['call-dart-analyze'],
          );
          await deliver(tester);

          expect(lineReads(tester), ['dart test', '6 s']);
        },
      );

      testWidgets(
        'when its thread brings a poll of dart test, which it left running, then the record of another command it left running, no step of its own, '
        "then the line still reads dart test, the command the poll waits on, and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [
            ToolCall(
              id: 'call-poll',
              at: DateTime(2026, 11, 6, 14, 30, 59),
              name: 'exec',
              summary:
                  'const r = await tools.write_stdin({session_id: 9292, yield_time_ms: 15000});',
              callId: 'call-poll',
              running: true,
              noStep: true,
              waitsOn: 'dart test',
            ),
            ToolCall(
              id: 'execution-sleep',
              at: DateTime(2026, 11, 6, 14, 30, 59),
              name: 'command',
              summary: 'sleep 5',
              noStep: true,
            ),
          ]);
          await deliver(tester);

          expect(lineReads(tester), ['dart test', '6 s']);
        },
      );

      testWidgets(
        'when its thread brings its change to its state\'s Lists, "Projects view drawn", in place of its call of ruddr state, with no words of its own, '
        "then the line reads the change as its run does, Updated Lists, Projects view drawn, and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [
            StateChange(
              id: 'state-lists',
              at: DateTime(2026, 11, 6, 14, 30, 59),
              block: 'lists',
              line: 'Projects view drawn',
            ),
          ]);
          await deliver(tester);

          expect(lineReads(tester), [
            'Updated Lists',
            'Projects view drawn',
            '6 s',
          ]);
        },
      );

      testWidgets(
        'when its thread brings its message to reviewer, "Review the Projects view", in place of its call of ruddr agent send, with no words of its own, '
        "then the line reads the message as its run does, To reviewer, Review the Projects view, and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);

          backend.write(ChatState.designPages.id, [
            TeamCall(
              id: 'to-reviewer',
              at: DateTime(2026, 11, 6, 14, 30, 59),
              kind: TeamCallKind.sent,
              text: 'Review the Projects view',
              toName: 'reviewer',
            ),
          ]);
          await deliver(tester);

          expect(lineReads(tester), [
            'To reviewer',
            'Review the Projects view',
            '6 s',
          ]);
        },
      );

      testWidgets(
        'when its call of dart test ends, as its execution comes, its newest progress note saying Running the tests, '
        "then the line still reads the agent's words alone and the turn's 6 s.",
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, ChatState.designPages.id);
          backend.write(ChatState.designPages.id, [dartTest]);
          backend.chats = chatsWith(
            working.copyWith(status: 'Running the tests'),
          );
          await deliver(tester);

          backend.write(
            ChatState.designPages.id,
            [
              ToolCall(
                id: 'execution-dart-test',
                at: DateTime(2026, 11, 6, 14, 30, 59),
                name: 'command',
                summary: 'dart test',
              ),
            ],
            gone: ['call-dart-test'],
          );
          await deliver(tester);

          expect(lineReads(tester), ['Running the tests…', '6 s']);
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open, its Codex agent at work again since 14:30:59, as hc tells it, its call of dart test of 14:30:58 ended before then, with no words of its own, '
    'when the chat is shown, '
    "then the line reads Working…, its first step since not yet come, and the 1 s since it went back to work.",
    (tester) async {
      final backend = FakeBackend(
        chats: chatsWith(
          Chat(
            id: ChatState.designPages.id,
            name: ChatState.designPages.name,
            project: ChatState.designPages.project,
            projectId: ChatState.designPages.projectId,
            palette: ChatState.designPages.palette,
            folder: ChatState.designPages.folder,
            seed: ChatState.designPages.seed,
            kind: AgentKind.codex,
            state: AgentState.working,
            running: true,
            since: DateTime(2026, 11, 6, 14, 30, 59),
          ),
        ),
        threads: {
          ChatState.designPages.id: [
            YourMessage(
              id: 'ask',
              at: DateTime(2026, 11, 6, 14, 30, 54),
              text: 'Run the tests.',
            ),
            ToolCall(
              id: 'execution-dart-test',
              at: DateTime(2026, 11, 6, 14, 30, 58),
              name: 'command',
              summary: 'dart test',
            ),
          ],
        },
      );

      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      expect(lineReads(tester), ['Working…', '1 s']);
    },
  );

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

    testWidgets(
      'when its row says pausing, its turn still running, on a server that stops it at its step, '
      'then the line says Ending its step, then pausing (handbrake/p1 A).',
      (tester) async {
        backend.pauseAllTold = const PauseAllTold();
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(drawing.copyWith(pausing: true));
        await deliver(tester);

        expect(onLine('Ending its step, then pausing…'), findsOneWidget);
      },
    );

    testWidgets(
      "when its project's rename pauses it, its turn still running, on a server that stops your own pauses at a step, "
      'then the line says Ending its turn, then pausing (SPEC §21, One agent, 1).',
      (tester) async {
        backend.pauseAllTold = const PauseAllTold();
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend
          ..projects = _kestrelRenaming
          ..chats = chatsWith(drawing.copyWith(pausing: true));
        await deliver(tester);

        expect(onLine('Ending its turn, then pausing…'), findsOneWidget);
      },
    );

    testWidgets(
      'when its archive pauses it, its turn still running, on a server that stops your own pauses at a step, '
      'then the line says Ending its turn, then pausing (SPEC §21, One agent, 1).',
      (tester) async {
        backend.pauseAllTold = const PauseAllTold();
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(
          drawing.copyWith(
            pausing: true,
            archivedAt: DateTime(2026, 11, 6, 14, 31),
          ),
        );
        await deliver(tester);

        expect(onLine('Ending its turn, then pausing…'), findsOneWidget);
      },
    );

    testWidgets(
      'when Pause all pauses it as its project is renamed, its turn still running, on a server that stops it at its step, '
      'then the line says Ending its step, then pausing (handbrake/p1 A).',
      (tester) async {
        backend.pauseAllTold = const PauseAllTold();
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend
          ..projects = _kestrelRenaming
          ..chats = chatsWith(
            drawing.copyWith(pausing: true, inPauseAll: true),
          );
        await deliver(tester);

        expect(onLine('Ending its step, then pausing…'), findsOneWidget);
      },
    );

    testWidgets(
      'when its row says pausing, its turn open as its machine tells it, at rest though, and hc reports it idle before its transcript ends that turn, '
      'then its time alone ends the line, with no Stop (S379).',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(
          drawing.copyWith(
            state: AgentState.idle,
            pausing: true,
            machineAtWork: false,
            machineTurnOpen: true,
          ),
        );
        await deliver(tester);

        expect(lineStop, findsNothing);
        expect(
          tester.getRect(onLine('6 s')).right,
          moreOrLessEquals(tester.getRect(find.byType(LiveLine)).right),
        );
      },
    );

    testWidgets(
      'when its row says pausing, its turn open since 14:30:54 as its machine tells it, at rest though, and hc reports it idle at 14:30:59 before its transcript ends that turn, '
      "then the line counts that turn from 14:30:54, 6 s, not from hc's idle report (S404).",
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(
          drawing.copyWith(
            state: AgentState.idle,
            since: DateTime(2026, 11, 6, 14, 30, 59),
            pausing: true,
            machineAtWork: false,
            machineTurnOpen: true,
            turnSince: DateTime(2026, 11, 6, 14, 30, 54),
          ),
        );
        await deliver(tester);

        expect(lineReads(tester), ['Ending its turn, then pausing…', '6 s']);
      },
    );

    testWidgets(
      'when its next turn, on your queued message, opens at 14:30:58 as its machine tells it, while hc still says it works since 14:30:54, '
      'then the line counts that turn alone, 2 s (S404).',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(
          drawing.copyWith(
            machineAtWork: true,
            machineTurnOpen: true,
            turnSince: DateTime(2026, 11, 6, 14, 30, 58),
          ),
        );
        await deliver(tester);

        expect(lineReads(tester), ['Drawing the Projects view…', '2 s']);
      },
    );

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

    testWidgets(
      'when its turn ends with its row saying pausing, its turn closed as its machine tells it, '
      'then the line stays whole, saying Pausing.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(
          drawing.copyWith(
            state: AgentState.idle,
            pausing: true,
            machineTurnOpen: false,
          ),
        );
        await deliver(tester);
        await tester.pump(motionLimit);

        expect((openOf(tester), onLine('Pausing').evaluate().length), (1.0, 1));
      },
    );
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
                files: [path],
                callId: 'toolu-write',
                running: true,
              ),
            ],
          },
        );
      });

      testWidgets(
        'when its chat opens, '
        "then the line reads live_line.dart and ruddr_flutter/lib/src/shell, with no tool's name.",
        (tester) async {
          await pumpApp(tester, backend: backend);

          await showChat(tester, FileState.designPages.id);

          expect(wordsOf(tester, 'live_line.dart'), [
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

        expect(findTip(path), findsOneWidget);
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

        expect(findTip(path), findsOneWidget);
        expect(find.text(path, findRichText: true), findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given Design pages open in its folder, its agent's card naming ruddr_flutter/lib/src/shell/live_line.dart by its whole path since 14:29:48, before its thread has the call, "
    'when its chat opens, '
    'then the line reads Working…, naming no file until its thread has the call.',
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

      expect(lineReads(tester).first, 'Working…');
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

      await tester.tap(find.text('Design pages · kestrel'));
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
