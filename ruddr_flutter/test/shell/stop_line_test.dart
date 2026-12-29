import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/attention.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/stops.dart';

// A stop that's over stands in its chat as one line, the server's, on every
// window (S747; chat.md): one that watched it folds its card into that line,
// one that opens the chat after reads the same, and neither keeps a copy of
// its own. A server from before it leaves the window's copy as it was
// (attention_test).

/// The open chat's pieces from top to bottom: each message by its words, and
/// each information line by its own, with its time.
List<String> threadShown(WidgetTester tester) {
  final thread = find.byType(ThreadView);
  final shown = <(double, String)>[
    for (final element
        in find
            .descendant(of: thread, matching: find.byType(InfoLineRow))
            .evaluate())
      if (element.widget case final InfoLineRow line)
        (
          tester.getTopLeft(find.byElementPredicate((it) => it == element)).dy,
          [line.what, ?line.when].join(' | '),
        ),
    for (final words in const ['Draw the Projects view.', 'Go on.'])
      for (final element
          in find
              .descendant(
                of: thread,
                matching: find.text(words, findRichText: true),
              )
              .evaluate()
              .take(1))
        (
          tester.getTopLeft(find.byElementPredicate((it) => it == element)).dy,
          words,
        ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, words) in shown) words];
}

/// How many of the open chat's pieces are cards of a stop, with their
/// buttons.
int cardsShown() => find
    .descendant(
      of: find.byType(AttentionPiece),
      matching: find.text('Open its terminal'),
    )
    .evaluate()
    .length;

/// Design pages' agent, Claude, stopped on an error at 14:30, as a server
/// that keeps its stops tells it.
Chat stoppedAt1430() => designPagesStopped(
  AgentStop.error,
  screen: errorScreen,
).copyWith(stoppedAt: at(14, 30));

/// Design pages' agent, Claude, ended by its own `/exit` at 14:30, its row
/// saying so while hc lists its terminal.
Chat exitedAt1430() => designPagesStopped(
  AgentStop.exited,
  screen: exitScreen,
).copyWith(stoppedAt: at(14, 30));

/// hc lists Design pages' terminal no more, whose row says no stop then.
void letsGo(FakeBackend backend) => backend.chats = [
  for (final chat in backend.chats)
    chat.id == ChatState.designPages.id ? ChatState.designPages : chat,
];

/// Your "Go on." at 14:40, which had the agent go on.
final goOn = YourMessage(id: 'go-on', at: at(14, 40), text: 'Go on.');

/// [backend]'s Design pages go on at 14:40 on your "Go on.".
void goesOn(FakeBackend backend) {
  backend
    ..write(ChatState.designPages.id, [goOn])
    ..chats = [
      for (final chat in backend.chats)
        chat.id == ChatState.designPages.id ? ChatState.designPages : chat,
    ];
}

void main() {
  testWidgets(
    'Given Design pages open, its agent stopped on an error at 14:30, '
    'when it goes on at 14:40 on your "Go on.", '
    'then within motion.md\'s limit its card has folded into one line at 14:30, above your message.',
    (tester) async {
      final backend = withDesignPages(stoppedAt1430());
      await showOnDesktop(tester, backend);

      goesOn(backend);
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(cardsShown(), 0);
      expect(threadShown(tester), [
        'Draw the Projects view.',
        'Stopped on an error | 14:30',
        'Go on.',
      ]);
    },
  );

  testWidgets(
    'Given a stop of Design pages\' agent from 14:30 to 14:40, over before this window opened, '
    'when you open the chat, '
    'then its line stands at 14:30, above your message.',
    (tester) async {
      final backend = withDesignPages(stoppedAt1430());
      goesOn(backend);
      await showOnDesktop(tester, backend);

      expect(threadShown(tester), [
        'Draw the Projects view.',
        'Stopped on an error | 14:30',
        'Go on.',
      ]);
    },
  );

  testWidgets(
    'Given Retry fix open, and Design pages\' agent stopped on an error at 14:30, '
    'when it goes on at 14:40 on your "Go on.", and you open Design pages then, '
    'then its line stands at 14:30, above your message.',
    (tester) async {
      final backend = withDesignPages(stoppedAt1430());
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await deliver(tester);
      await showChat(tester, ChatState.retryFix.id);

      goesOn(backend);
      await deliver(tester);
      await settle(tester);
      await showChat(tester, ChatState.designPages.id);

      expect(threadShown(tester), [
        'Draw the Projects view.',
        'Stopped on an error | 14:30',
        'Go on.',
      ]);
    },
  );

  testWidgets(
    'Given Design pages on the phone, its agent stopped on an error at 14:30, '
    'when it goes on at 14:40 on your "Go on.", '
    'then its one line stands at 14:30, above your message.',
    (tester) async {
      final backend = withDesignPages(stoppedAt1430());
      await showOnPhone(tester, backend);

      goesOn(backend);
      await deliver(tester);
      await settle(tester);

      expect(threadShown(tester), [
        'Draw the Projects view.',
        'Stopped on an error | 14:30',
        'Go on.',
      ]);
    },
  );

  testWidgets(
    'Given Design pages open, its agent stopped on an error a second ago, '
    'when it goes on, its stop over at once, which leaves no line, '
    'then its card goes and nothing of it stays.',
    (tester) async {
      final backend = withDesignPages(
        stoppedAt1430(),
        server: (chats, threads) => FakeBackend(
          chats: chats,
          projects: Projects.all,
          threads: threads,
          clock: Clock.fixed(at(14, 30).add(const Duration(seconds: 1))),
        ),
      );
      await showOnDesktop(tester, backend);

      goesOn(backend);
      await deliver(tester);
      await settle(tester);

      expect(cardsShown(), 0);
      expect(threadShown(tester), ['Draw the Projects view.', 'Go on.']);
    },
  );

  testWidgets('Given Design pages open, its agent at rest, '
      'when you end it at 14:30 by its own /exit, hc listing its terminal still, '
      'then its line stands there at once, with no card.', (tester) async {
    final backend = withDesignPages(ChatState.designPages);
    await showOnDesktop(tester, backend);

    backend.endCleanly(exitedAt1430());
    await deliver(tester);
    await settle(tester);

    expect(cardsShown(), 0);
    expect(threadShown(tester), [
      'Draw the Projects view.',
      'Its program exited | 14:30',
    ]);
  });

  testWidgets(
    'Given Design pages open, whose agent you ended at 14:30 by its own /exit, hc listing its terminal still, '
    'when hc lets that terminal go, '
    'then its one line stands there still.',
    (tester) async {
      final backend = withDesignPages(ChatState.designPages);
      await showOnDesktop(tester, backend);
      backend.endCleanly(exitedAt1430());
      await deliver(tester);
      await settle(tester);

      letsGo(backend);
      await deliver(tester);
      await settle(tester);

      expect(cardsShown(), 0);
      expect(threadShown(tester), [
        'Draw the Projects view.',
        'Its program exited | 14:30',
      ]);
    },
  );

  testWidgets(
    'Given Design pages, whose agent you ended at 14:30 by its own /exit before this window opened, hc listing its terminal still, '
    'when you open the chat, '
    'then its line stands there, with no card.',
    (tester) async {
      final backend = withDesignPages(ChatState.designPages)
        ..endCleanly(exitedAt1430());
      await showOnDesktop(tester, backend);

      expect(cardsShown(), 0);
      expect(threadShown(tester), [
        'Draw the Projects view.',
        'Its program exited | 14:30',
      ]);
    },
  );

  testWidgets(
    'Given Design pages, Codex\'s now, whose Claude was blocked at its own dialog at 14:30 before the chat moved, '
    'when you open it, '
    'then that stop\'s line names Claude.',
    (tester) async {
      final backend =
          withDesignPages(ChatState.designPages.copyWith(kind: AgentKind.codex))
            ..write(ChatState.designPages.id, [
              Stopped(
                id: Stopped.idOf(at(14, 30)),
                at: at(14, 30),
                kept: true,
                went: true,
                agent: AgentKind.claude,
                stop: AgentStop.ownDialog,
              ),
            ]);
      await showOnDesktop(tester, backend);

      expect(threadShown(tester), [
        'Draw the Projects view.',
        "Blocked at Claude's own dialog | 14:30",
      ]);
    },
  );

  testWidgets(
    'Given Design pages open, whose agent lost its connection at 8:30 and waits for you since 14:30, Ruddr having given up on it, '
    'when you resume it, '
    'then its chat has the lost connection\'s line alone, and none of the stop.',
    (tester) async {
      final chat = ChatState.designPages.id;
      final backend =
          withDesignPages(ChatState.designPages.copyWith(agentId: 't3'))
            ..connectionFails(
              chat,
              cause: InterruptionCause.connection,
              words: 'API Error: Connection refused',
              at: at(8, 30),
            )
            ..connectionRunEnds(
              chat,
              why: LostConnectionEnd.gaveUp,
              at: at(14, 30),
            )
            ..endsShort(
              chat,
              Interruption(
                cause: InterruptionCause.connection,
                since: at(8, 30),
                attempt: 28,
                waitsForYouSince: at(14, 30),
              ),
            );
      await showOnDesktop(tester, backend);

      await tester.tap(cardButton('Resume'));
      await deliver(tester);
      await settle(tester);

      expect(cardsShown(), 0);
      expect(
        [
          for (final line in threadShown(tester))
            if (line.contains('onnection')) line,
        ],
        ['Lost connection from 08:30 to 14:30'],
      );
    },
  );
}
