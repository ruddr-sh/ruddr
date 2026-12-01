import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/widgets/jump_button.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'thread_view_test.dart' show bash, expectAtThreadEnd, messages;

/// The button to the latest, by its double chevron.
final toTheLatest = findGlyph(Glyphs.chevronsDown);

/// How opaque the button to the latest is drawn.
double buttonShown(WidgetTester tester) => opacityOf(tester, toTheLatest);

/// How opaque the button's dot is drawn, through the button's own fade.
double dotShown(WidgetTester tester) {
  final accent = Palette.of(tester.element(toTheLatest)).accent;
  return opacityOf(
    tester,
    find.descendant(
      of: find.ancestor(of: toTheLatest, matching: find.byType(JumpButton)),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).color == accent,
      ),
    ),
  );
}

/// How far the open chat's thread is scrolled up from its end.
double scrolledUp(WidgetTester tester) {
  final position = tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(ThreadView),
          matching: find.byType(Scrollable),
        ),
      )
      .position;
  return position.pixels - position.minScrollExtent;
}

/// Drags the open chat's thread [by] up from where it is, and lets it rest.
Future<void> scrollUp(WidgetTester tester, double by) async {
  await tester.drag(find.byType(ThreadView), Offset(0, by));
  await settle(tester);
}

/// Search with its agent asking [approval].
List<Chat> searchAsking(Approval approval) => [
  for (final chat in ChatState.atRest)
    chat.id == ChatState.search.id
        ? chat.copyWith(approvals: [approval])
        : chat,
];

void main() {
  group('Given Search open on a long thread,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: messages(40)},
      ),
    );

    testWidgets('when it opens at its end, '
        'then the button to the latest stays hidden.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      expect(buttonShown(tester), 0);
    });

    testWidgets('when you scroll up from its end, '
        'then the button to the latest shows.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await scrollUp(tester, 900);

      expect(buttonShown(tester), 1);
    });

    testWidgets('when you scroll up and tap the button to the latest, '
        'then the latest ends the view.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await scrollUp(tester, 900);
      await tester.tap(toTheLatest);
      await settle(tester);

      expectAtThreadEnd(tester, 'Message 40');
    });

    testWidgets('when you scroll up and tap the button to the latest, '
        'then the button fades away.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await scrollUp(tester, 900);
      await tester.tap(toTheLatest);
      await settle(tester);

      expect(buttonShown(tester), 0);
    });

    testWidgets('when you scroll up, '
        'then the button to the latest starts fading in.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.drag(find.byType(ThreadView), const Offset(0, 900));
      await tester.pump();
      await tester.pump(midMotion);

      expect(buttonShown(tester), inExclusiveRange(0, 1));
    });

    testWidgets('when you scroll up, '
        'then within the limit the button to the latest shows whole.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.drag(find.byType(ThreadView), const Offset(0, 900));
      // The frame that draws the scroll is where what it shows starts.
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(buttonShown(tester), 1);
    });

    testWidgets('when you scroll up and tap the button to the latest, '
        'then the thread starts gliding to its end.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await scrollUp(tester, 900);
      await tester.tap(toTheLatest);
      await tester.pump();
      await tester.pump(midMotion);

      expect(scrolledUp(tester), inExclusiveRange(0, 900));
    });

    testWidgets('when you scroll up and tap the button to the latest, '
        'then within the limit the thread rests at its end.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await scrollUp(tester, 900);
      await tester.tap(toTheLatest);
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(scrolledUp(tester), 0);
    });

    testWidgets('when you scroll up, tap the button to the latest '
        'and scroll up again before it ends, '
        'then the button shows again.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await scrollUp(tester, 900);
      await tester.tap(toTheLatest);
      await tester.pump();
      await scrollUp(tester, 600);

      expect(buttonShown(tester), 1);
    });

    testWidgets('when you scroll up far and tap the button to the latest, '
        'then at the next frame it is within a view of its end.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      final view = tester.getSize(find.byType(ThreadView)).height;

      await scrollUp(tester, 3 * view);
      await tester.tap(toTheLatest);
      await tester.pump();

      expect(scrolledUp(tester), lessThan(view));
    });
  });

  group('Given Search open on a long thread, scrolled up,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: messages(40)},
      ),
    );

    testWidgets('when the agent\'s message arrives below, '
        'then the button to the latest shows its dot.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await scrollUp(tester, 900);

      backend.write(ChatState.search.id, [
        AgentMessage(
          id: 'reply',
          at: DateTime(2026, 11, 6, 14, 31),
          text: 'B it is, then.',
        ),
      ]);
      await deliver(tester);
      await settle(tester);

      expect(dotShown(tester), 1);
    });

    testWidgets('when another agent\'s mail arrives below, '
        'then the button to the latest shows its dot.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await scrollUp(tester, 900);

      backend.write(ChatState.search.id, [
        FromAgent(
          id: 'report',
          at: DateTime(2026, 11, 6, 14, 31),
          text: 'done: B captured at both widths.',
          terminal: 't11',
          name: 'prototyper',
        ),
      ]);
      await deliver(tester);
      await settle(tester);

      expect(dotShown(tester), 1);
    });

    testWidgets('when its agent asks an Allow?, '
        'then the button to the latest shows its dot.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await scrollUp(tester, 900);

      backend.chats = searchAsking(
        Approval(
          id: 'tests',
          summary: 'flutter test',
          requestedAt: DateTime(2026, 11, 6, 14, 31),
        ),
      );
      await deliver(tester);
      await settle(tester);

      expect(dotShown(tester), 1);
    });

    testWidgets('when the agent\'s call arrives below, '
        'then the button to the latest shows without its dot.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await scrollUp(tester, 900);

      backend.write(ChatState.search.id, [bash('ls', 'cmdr agent ls')]);
      await deliver(tester);
      await settle(tester);

      expect(buttonShown(tester), 1);
      expect(dotShown(tester), 0);
    });

    testWidgets('when the agent\'s progress note arrives below, '
        'then the button to the latest shows without its dot.', (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await scrollUp(tester, 900);

      backend.write(ChatState.search.id, [
        AgentMessage(
          id: 'note',
          at: DateTime(2026, 11, 6, 14, 31),
          text: 'I’ll run the tests next.',
          progress: true,
        ),
      ]);
      await deliver(tester);
      await settle(tester);

      expect(buttonShown(tester), 1);
      expect(dotShown(tester), 0);
    });
  });

  group('Given Search open on a long thread, scrolled up, '
      'the agent\'s message waiting below,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: messages(40)},
      ),
    );

    final reply = AgentMessage(
      id: 'reply',
      at: DateTime(2026, 11, 6, 14, 31),
      text: 'B it is, then.',
    );

    /// Opens Search, scrolls it up, and lets [message] arrive below.
    Future<void> arriveBelow(WidgetTester tester, ThreadItem message) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await scrollUp(tester, 900);
      backend.write(ChatState.search.id, [message]);
      await deliver(tester);
      await settle(tester);
    }

    testWidgets('when you tap the button to the latest, '
        'then the message ends the view.', (tester) async {
      await arriveBelow(tester, reply);

      await tester.tap(toTheLatest);
      await settle(tester);

      expectAtThreadEnd(tester, reply.text);
    });

    testWidgets('when you tap the button to the latest and scroll up again, '
        'then the button shows without its dot.', (tester) async {
      await arriveBelow(tester, reply);

      await tester.tap(toTheLatest);
      await settle(tester);
      await scrollUp(tester, 900);

      expect(buttonShown(tester), 1);
      expect(dotShown(tester), 0);
    });
  });

  group('Given reduced motion and Search open on a long thread,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: messages(40)},
      ),
    );

    testWidgets('when you scroll up, '
        'then the next frame shows the button to the latest whole.', (
      tester,
    ) async {
      setReducedMotion(tester);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await tester.drag(find.byType(ThreadView), const Offset(0, 900));
      await tester.pump();

      expect(buttonShown(tester), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('when you scroll up and tap the button to the latest, '
        'then the next frame rests the thread at its end.', (tester) async {
      setReducedMotion(tester);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await scrollUp(tester, 900);
      await tester.tap(toTheLatest);
      await tester.pump();

      expect(scrolledUp(tester), 0);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
