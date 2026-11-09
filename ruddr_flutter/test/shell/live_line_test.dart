import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// Finds [text] on the line of what the agent does now.
Finder onLine(String text) =>
    find.descendant(of: find.byType(LiveLine), matching: find.text(text));

/// Finds [text] in the open chat's thread.
Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

/// Finds [text] on a line of a run in the open chat's thread.
Finder inRun(String text) =>
    find.descendant(of: find.byType(InfoLine), matching: find.text(text));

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
        tester.getRect(onLine('Drawing the Projects view')).top,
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
      final line = tester.getRect(onLine('Drawing the Projects view'));

      backend.chats = chatsWith(
        drawing.copyWith(status: 'Capturing the Projects view'),
      );
      await deliver(tester);

      final now = onLine('Capturing the Projects view');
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
        'then the line leads with the terminal\'s glyph.', (tester) async {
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
        find.descendant(
          of: find.byType(LiveLine),
          matching: findGlyph(Glyphs.terminal),
        ),
        findsOneWidget,
      );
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
          'then the call is no line of the thread.', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.write(ChatState.designPages.id, [dartTest]);
        await deliver(tester);

        expect(inRun('dart test'), findsNothing);
      });

      testWidgets('when the agent\'s state says it runs the call before the '
          'transcript brings it, '
          'then the call is no line of the thread.', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.chats = chatsWith(runningIt);
        await deliver(tester);
        backend.write(ChatState.designPages.id, [dartTest]);
        await deliver(tester);

        expect(inRun('dart test'), findsNothing);
      });

      testWidgets('when the call ends, '
          'then it joins the thread as one line.', (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);
        backend.write(ChatState.designPages.id, [dartTest]);
        backend.chats = chatsWith(runningIt);
        await deliver(tester);

        backend.endCall(ChatState.designPages.id, 'toolu-dart-test');
        backend.chats = chatsWith(drawing);
        await deliver(tester);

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
      'then the line says Working.', (tester) async {
    await pumpApp(
      tester,
      backend: FakeBackend(chats: chatsWith(ChatState.designPages)),
    );

    await showChat(tester, ChatState.designPages.id);

    expect(onLine('Working'), findsOneWidget);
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
      tester.getRect(onLine('Drawing the Projects view')).bottom,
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
}
