import 'dart:async';

import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/attention.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/first_click.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/buttons.dart';
import '../support/templates.dart' show buttonSaying;

/// A backend whose answers never come back, as one the server is still
/// taking.
class HeldAnswers extends FakeBackend {
  HeldAnswers({super.chats, super.threads});

  @override
  Future<ApprovalEnd?> answer(
    ChatId chat,
    Approval approval, {
    required bool allow,
  }) {
    answered.add((approval.id, allow));
    return Completer<ApprovalEnd?>().future;
  }
}

/// A backend that refuses each answer, as the server does one it can't
/// take, in [refusal]'s words.
class RefusingAnswers extends FakeBackend {
  RefusingAnswers({super.chats, super.threads});

  static const refusal = Refused('The agent asks no more.');

  var tries = 0;

  @override
  Future<ApprovalEnd?> answer(
    ChatId chat,
    Approval approval, {
    required bool allow,
  }) async {
    tries++;
    throw refusal;
  }
}

/// A backend whose answers fail, as when the server can't be reached.
class FailingAnswers extends FakeBackend {
  FailingAnswers({super.chats, super.threads});

  var tries = 0;

  @override
  Future<ApprovalEnd?> answer(
    ChatId chat,
    Approval approval, {
    required bool allow,
  }) async {
    tries++;
    throw StateError('the server is away');
  }
}

/// Finds [text] in the open chat's thread.
Finder inThread(String text) =>
    find.descendant(of: find.byType(ThreadView), matching: find.text(text));

/// The button labelled [label] in the open chat's thread.
Finder threadButton(String label) => inThread(label);

/// How far the piece whose card or line holds [text] shows, as it opens or
/// folds: the fold nearest it.
double shownOf(WidgetTester tester, String text) => tester
    .getSize(
      find
          .ancestor(
            of: inThread(text),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .height;

/// How much of the piece that holds [text] shows as it opens or folds, of
/// all of it.
double openedOf(WidgetTester tester, String text) {
  final fold = find
      .ancestor(of: inThread(text), matching: find.bySubtype<SizeTransition>())
      .first;
  final whole = find.descendant(of: fold, matching: find.byType(Container));
  return tester.getSize(fold).height / tester.getSize(whole.first).height;
}

/// What the information lines of the open chat say, top to bottom, each as
/// its parts.
List<String> linesShown(WidgetTester tester) {
  final lines = find.descendant(
    of: find.byType(ThreadView),
    matching: find.byType(InfoLineRow),
  );
  final tops = {
    for (final element in lines.evaluate())
      element.widget as InfoLineRow: tester
          .getTopLeft(find.byElementPredicate((each) => each == element))
          .dy,
  };
  return [
    for (final line
        in tops.keys.toList()..sort((a, b) => tops[a]!.compareTo(tops[b]!)))
      [line.what, ?line.detail?.text, ?line.when].join(' | '),
  ];
}

/// Opens [chat] and waits for its view to arrive.
Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

const errorScreen = '⏺ API Error: 500 Internal server error';

void main() {
  testWidgets('Given Retry fix open while its hook\'s Allow? waits, '
      'when the thread shows, '
      'then its card asks Allow? for Bash to run the push.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    );
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock.fixed(FailedState.askedAt),
    );
    await showChat(tester, ChatState.retryFix.id);

    expect(inThread('ALLOW?'), findsOneWidget);
    expect(inThread('Bash'), findsOneWidget);
    expect(inThread('git push origin fix/sync-retry'), findsOneWidget);
    expect(inThread('14:30 · in Needs you'), findsOneWidget);
  });

  testWidgets("Given Retry fix open while its hook's Allow? waits, "
      'when it shows, '
      'then Allow stays golden, as what answers what waits on you.', (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    );
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock.fixed(FailedState.askedAt),
    );

    await showChat(tester, ChatState.retryFix.id);

    final allow = buttonSaying('Allow');
    expect(faceOf(tester, allow), goldFace(paletteOf(tester, allow)));
  });

  testWidgets('Given Retry fix open while its hook\'s Allow? waits, '
      'when you tap Allow, '
      'then the push is allowed.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    );
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock.fixed(FailedState.askedAt),
    );
    await showChat(tester, ChatState.retryFix.id);

    await tester.tap(threadButton('Allow'));
    await tester.pump();

    expect(backend.answered, [('push', true)]);
  });

  testWidgets('Given Retry fix open while its hook\'s Allow? waits, '
      'when you tap Deny, '
      'then the push is denied.', (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    );
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock.fixed(FailedState.askedAt),
    );
    await showChat(tester, ChatState.retryFix.id);

    await tester.tap(threadButton('Deny'));
    await tester.pump();

    expect(backend.answered, [('push', false)]);
  });

  testWidgets('Given Retry fix open while its hook\'s Allow? waits, '
      'when you allow it, '
      'then midway its card is folding away as its line opens.', (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    );
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock.fixed(FailedState.askedAt),
    );
    await showChat(tester, ChatState.retryFix.id);
    final open = shownOf(tester, 'git push origin fix/sync-retry');

    await tester.tap(threadButton('Allow'));
    await deliver(tester);
    await tester.pump(midMotion);

    expect(shownOf(tester, '14:30 · in Needs you'), inExclusiveRange(0, open));
    expect(openedOf(tester, 'Allowed'), inExclusiveRange(0, 1));
  });

  testWidgets(
    'Given Retry fix open while its hook\'s Allow? waits, '
    'when you allow it, '
    'then within motion.md\'s limit its card is gone, and its line says Allowed, the push and 14:30.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.asking),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock.fixed(FailedState.askedAt),
      );
      await showChat(tester, ChatState.retryFix.id);

      await tester.tap(threadButton('Allow'));
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(inThread('14:30 · in Needs you'), findsNothing);
      expect(linesShown(tester), [
        'Allowed | git push origin fix/sync-retry | 14:30',
      ]);
    },
  );

  testWidgets(
    'Given Retry fix\'s Allow? whose answer the server is still taking, '
    'when you tap Allow again, '
    'then it goes once.',
    (tester) async {
      final backend = HeldAnswers(
        chats: FailedState.atRest(FailedState.asking),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock.fixed(FailedState.askedAt),
      );
      await showChat(tester, ChatState.retryFix.id);
      await tester.tap(threadButton('Allow'));
      await tester.pump();

      await tester.tap(threadButton('Allow'));
      await tester.pump();

      expect(backend.answered, [('push', true)]);
    },
  );

  testWidgets('Given Retry fix\'s Allow? and a server that can\'t be reached, '
      'when you tap Allow, '
      'then the failure is reported.', (tester) async {
    final backend = FailingAnswers(
      chats: FailedState.atRest(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    );
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock.fixed(FailedState.askedAt),
    );
    await showChat(tester, ChatState.retryFix.id);

    await tester.tap(threadButton('Allow'));
    await tester.pump();

    expect(tester.takeException(), isA<StateError>());
  });

  testWidgets('Given Retry fix\'s Allow? and a server that refuses its answer, '
      'when you tap Allow, '
      'then Allow can be tapped again half a second later (A426, L639).', (
    tester,
  ) async {
    final backend = RefusingAnswers(
      chats: FailedState.atRest(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    );
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock.fixed(FailedState.askedAt),
    );
    await showChat(tester, ChatState.retryFix.id);
    await tester.tap(threadButton('Allow'));
    await tester.pump();
    tester.takeException();

    await tester.pump(Clicks.within);
    await tester.tap(threadButton('Allow'));
    await tester.pump();
    tester.takeException();

    expect(backend.tries, 2);
  });

  testWidgets(
    'Given Retry fix open as its hook\'s Allow? goes unanswered for 58 minutes and Claude shows its own dialog, '
    'when the thread shows, '
    'then its lines say the push had no answer, and that Claude showed its own dialog at 15:28.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.asking),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      var now = FailedState.askedAt;
      await pumpApp(tester, backend: backend, clock: Clock(() => now));
      await showChat(tester, ChatState.retryFix.id);

      now = FailedState.drawnAt;
      backend.chats = FailedState.atRest(FailedState.blocked);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(linesShown(tester), [
        'No answer | git push origin fix/sync-retry | 14:30',
        'Claude showed its own dialog | 15:28',
      ]);
    },
  );

  testWidgets(
    'Given Retry fix open as its hook\'s Allow? goes unanswered for 58 minutes and Claude shows its own dialog, '
    'when the thread shows, '
    'then its card says it is blocked at Claude\'s own dialog, and shows the dialog.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.asking),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      var now = FailedState.askedAt;
      await pumpApp(tester, backend: backend, clock: Clock(() => now));
      await showChat(tester, ChatState.retryFix.id);

      now = FailedState.drawnAt;
      backend.chats = FailedState.atRest(FailedState.blocked);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(inThread("Blocked at Claude's own dialog"), findsOneWidget);
      expect(
        tester
            .widget<RichText>(
              find.descendant(
                of: find.byType(AttentionPiece),
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is RichText &&
                      widget.text.toPlainText().contains('Do you want'),
                ),
              ),
            )
            .text
            .toPlainText(),
        FailedState.dialog,
      );
    },
  );

  testWidgets(
    'Given Retry fix open as its hook\'s Allow? goes unanswered for 58 minutes and Claude shows its own dialog, '
    'when you tap Allow, '
    'then the dialog\'s Allow? is allowed.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.asking),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      var now = FailedState.askedAt;
      await pumpApp(tester, backend: backend, clock: Clock(() => now));
      await showChat(tester, ChatState.retryFix.id);
      now = FailedState.drawnAt;
      backend.chats = FailedState.atRest(FailedState.blocked);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await tester.tap(threadButton('Allow'));
      await tester.pump();

      expect(backend.answered, [('dialog', true)]);
    },
  );

  testWidgets(
    'Given Retry fix open as its hook\'s Allow? goes unanswered for 58 minutes and Claude shows its own dialog, '
    'when you tap Allow, '
    'then within motion.md\'s limit its card and the line above it are gone, and its own line says Allowed at 15:28.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.asking),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      var now = FailedState.askedAt;
      await pumpApp(tester, backend: backend, clock: Clock(() => now));
      await showChat(tester, ChatState.retryFix.id);
      now = FailedState.drawnAt;
      backend.chats = FailedState.atRest(FailedState.blocked);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await tester.tap(threadButton('Allow'));
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(inThread("Blocked at Claude's own dialog"), findsNothing);
      expect(linesShown(tester), [
        'No answer | git push origin fix/sync-retry | 14:30',
        'Allowed | git push origin fix/sync-retry | 15:28',
      ]);
    },
  );

  testWidgets(
    'Given Retry fix open as its hook\'s Allow? goes unanswered for 58 minutes and Claude shows its own dialog, '
    'when you open Search and come back, '
    'then its lines and card are as they were.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.asking),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      var now = FailedState.askedAt;
      await pumpApp(tester, backend: backend, clock: Clock(() => now));
      await showChat(tester, ChatState.retryFix.id);
      now = FailedState.drawnAt;
      backend.chats = FailedState.atRest(FailedState.blocked);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      openChat(tester, ChatState.search.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      openChat(tester, ChatState.retryFix.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(linesShown(tester), [
        'No answer | git push origin fix/sync-retry | 14:30',
        'Claude showed its own dialog | 15:28',
      ]);
      expect(inThread("Blocked at Claude's own dialog"), findsOneWidget);
    },
  );

  testWidgets(
    'Given Retry fix open as its hook\'s Allow? goes unanswered for 58 minutes and Claude shows its own dialog, '
    'when you tap Open its terminal, '
    'then the agent\'s screen shows in place of the chat.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.asking),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      var now = FailedState.askedAt;
      await pumpApp(tester, backend: backend, clock: Clock(() => now));
      await showChat(tester, ChatState.retryFix.id);
      now = FailedState.drawnAt;
      backend.chats = FailedState.atRest(FailedState.blocked);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await tester.tap(threadButton('Open its terminal'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(find.byType(ScreenView), findsOneWidget);
      expect(find.byType(ThreadView), findsNothing);
    },
  );

  testWidgets(
    'Given Retry fix\'s Allow? waiting while no chat is open, '
    'when its hook gives up, Claude shows its own dialog and you open Retry fix, '
    'then its lines say the push had no answer, and that Claude showed its own dialog at 15:28.',
    (tester) async {
      var now = FailedState.askedAt;
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.asking),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      await pumpApp(tester, backend: backend, clock: Clock(() => now));
      now = FailedState.drawnAt;
      backend.chats = FailedState.atRest(FailedState.blocked);
      await deliver(tester);

      openChat(tester, ChatState.retryFix.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(linesShown(tester), [
        'No answer | git push origin fix/sync-retry | 14:30',
        'Claude showed its own dialog | 15:28',
      ]);
    },
  );

  testWidgets(
    'Given Retry fix\'s Allow? that you allowed at 14:30, '
    'when Claude shows its own dialog at 15:28, '
    'then its lines say the push was allowed at 14:30, and that Claude showed its own dialog at 15:28.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.asking),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      var now = FailedState.askedAt;
      await pumpApp(tester, backend: backend, clock: Clock(() => now));
      await showChat(tester, ChatState.retryFix.id);
      await tester.tap(threadButton('Allow'));
      await deliver(tester);

      now = FailedState.drawnAt;
      backend.chats = FailedState.atRest(FailedState.blocked);
      await deliver(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(linesShown(tester), [
        'Allowed | git push origin fix/sync-retry | 14:30',
        'Claude showed its own dialog | 15:28',
      ]);
    },
  );

  testWidgets(
    'Given Retry fix\'s Allow? allowed, and the agent\'s reply after it, '
    'when you open Search and come back, '
    'then its line stays above the reply.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.asking),
        threads: {ChatState.retryFix.id: FailedState.thread},
      );
      await pumpApp(
        tester,
        backend: backend,
        clock: Clock.fixed(FailedState.askedAt),
      );
      await showChat(tester, ChatState.retryFix.id);
      await tester.tap(threadButton('Allow'));
      await deliver(tester);
      backend.write(ChatState.retryFix.id, [
        AgentMessage(
          id: 'retry-2',
          at: DateTime(2026, 11, 6, 14, 35),
          text: 'Pushed. The PR is open as a draft.',
        ),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);

      openChat(tester, ChatState.search.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();
      openChat(tester, ChatState.retryFix.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        tester.getTopLeft(inThread('Allowed')).dy,
        lessThan(
          tester.getTopLeft(inThread('Pushed. The PR is open as a draft.')).dy,
        ),
      );
    },
  );

  testWidgets(
    'Given Claude\'s own dialog with no Allow? of its hook before it, '
    'when Retry fix opens, '
    'then its line says Claude showed its own dialog, at 15:28.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: FailedState.atRest(FailedState.blocked),
          threads: {ChatState.retryFix.id: FailedState.thread},
        ),
        clock: Clock.fixed(FailedState.drawnAt),
      );

      openChat(tester, ChatState.retryFix.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(linesShown(tester), ["Claude showed its own dialog | 15:28"]);
    },
  );

  testWidgets('Given Search open with its agent stopped on an error, '
      'when the thread shows, '
      'then its card says Stopped on an error and shows the screen.', (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: [
        ChatState.retryFix,
        Chat(
          id: ChatState.search.id,
          name: ChatState.search.name,
          project: ChatState.search.project,
          folder: ChatState.search.folder,
          seed: ChatState.search.seed,
          latest: ChatState.search.latest,
          latestAt: ChatState.search.latestAt,
          agentId: 't9',
          state: AgentState.stopped,
          stop: AgentStop.error,
          word: 'error',
          since: FailedState.askedAt,
          attention: errorScreen,
        ),
      ],
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);

    expect(inThread('Stopped on an error'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AttentionPiece),
        matching: find.text(errorScreen, findRichText: true),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Given Search open with its agent stopped on an error, '
      'when the thread shows, '
      'then its card offers Open its terminal and nothing to allow.', (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: [
        ChatState.retryFix,
        Chat(
          id: ChatState.search.id,
          name: ChatState.search.name,
          project: ChatState.search.project,
          folder: ChatState.search.folder,
          seed: ChatState.search.seed,
          latest: ChatState.search.latest,
          latestAt: ChatState.search.latestAt,
          agentId: 't9',
          state: AgentState.stopped,
          stop: AgentStop.error,
          word: 'error',
          since: FailedState.askedAt,
          attention: errorScreen,
        ),
      ],
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);

    expect(threadButton('Open its terminal'), findsOneWidget);
    expect(threadButton('Allow'), findsNothing);
    expect(threadButton('Deny'), findsNothing);
  });

  testWidgets('Given Search open with its agent stopped on an error, '
      'when its agent runs again, '
      'then within motion.md\'s limit the card has folded into its line.', (
    tester,
  ) async {
    final backend = FakeBackend(
      chats: [
        ChatState.retryFix,
        Chat(
          id: ChatState.search.id,
          name: ChatState.search.name,
          project: ChatState.search.project,
          folder: ChatState.search.folder,
          seed: ChatState.search.seed,
          latest: ChatState.search.latest,
          latestAt: ChatState.search.latestAt,
          agentId: 't9',
          state: AgentState.stopped,
          stop: AgentStop.error,
          word: 'error',
          since: FailedState.askedAt,
          attention: errorScreen,
        ),
      ],
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);

    backend.chats = [ChatState.retryFix, ChatState.search];
    await deliver(tester);
    final moved = await settle(tester);

    expect(moved, lessThanOrEqualTo(motionLimit));
    expect(inThread('14:30 · in Needs you'), findsNothing);
    expect(linesShown(tester).last, 'Stopped on an error | 14:30');
  });
}
