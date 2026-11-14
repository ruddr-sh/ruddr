import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/shell/pause_all.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:ruddr_flutter/src/widgets/hold_button.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_all_fixtures.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Pause all and Resume all, in the app (A86; shell.md, *A handbrake, not a
// button*; the shell page's pausewait, pausing and paused states): a
// one-second hold pulls each, which fills as it is held; while an agent is
// blocked, what blocks it opens instead; else the sheet of its steps, which
// folds once every agent has stopped; then the bar says when and what it
// paused, and each chat it holds brings itself back alone.

/// A server that refuses Pause all as blocked, whatever the rows say, as one
/// whose member's Allow? hasn't reached you.
class RefusingPauseAll extends FakeBackend {
  RefusingPauseAll(List<Chat> chats, Clock clock)
    : super(chats: chats, projects: Projects.all, clock: clock);

  @override
  Future<void> pauseAll({bool now = false}) async {
    pauseAlls.add(now);
    throw const Refused('nothing paused: answer it first · chat 31 is blocked');
  }
}

/// What a connection dropped before the server's answer reads as.
class LostAnswer implements Exception {
  const LostAnswer();
}

/// A server that pauses as asked, and whose answer is lost on its way.
class LosingPauseAll extends FakeBackend {
  LosingPauseAll(List<Chat> chats, Clock clock)
    : super(chats: chats, projects: Projects.all, clock: clock);

  @override
  Future<void> pauseAll({bool now = false}) async {
    await super.pauseAll(now: now);
    throw const LostAnswer();
  }
}

/// A server that takes Pause now and interrupts nothing yet.
class LatePauseNow extends FakeBackend {
  LatePauseNow(List<Chat> chats, Clock clock)
    : super(chats: chats, projects: Projects.all, clock: clock);

  @override
  Future<void> pauseAll({bool now = false}) async {
    if (now) {
      pauseAlls.add(now);
      return;
    }
    await super.pauseAll(now: now);
  }
}

/// A server that takes Resume all and brings no agent back yet.
class LateResumeAll extends FakeBackend {
  LateResumeAll(List<Chat> chats, Clock clock)
    : super(chats: chats, projects: Projects.all, clock: clock);

  @override
  Future<List<ChatId>> resumeAll() async {
    resumeAlls++;
    return const [];
  }
}

/// Starts the app on the desktop, at the drawing's size, on [chats].
Future<FakeBackend> showOnDesktop(
  WidgetTester tester,
  List<Chat> chats, {
  FakeBackend Function(List<Chat> chats, Clock clock)? backend,
}) async {
  setDesktopDrawingSize(tester);
  return showPauseAll(tester, chats, backend: backend);
}

/// What the phone's foot says once Pause all paused every agent.
Finder get footSays => find.descendant(
  of: find.byType(MachineFoot),
  matching: find.text('Paused at 18:42 · 16 agents in 8 chats'),
);

/// The fold that opens what the phone's foot says of Pause all.
Finder get footFold =>
    find.ancestor(of: footSays, matching: find.byType(Fold)).first;

/// The button of the open sheet that reads [label].
Button sheetButton(WidgetTester tester, String label) => tester.widget<Button>(
  find.descendant(
    of: pausingSheet,
    matching: find.byWidgetPredicate(
      (widget) => widget is Button && widget.label == label,
    ),
  ),
);

void main() {
  group('Given every agent at rest,', () {
    testWidgets('when Pause all is pressed and held half its second, '
        'then it fills as it is held, linearly, half full.', (tester) async {
      await showOnDesktop(tester, PauseAllPage.atRest);
      final pause = holdButton('Pause all');

      final press = await pressOn(tester, pause);
      await tester.pump();
      final moves = moving(tester);
      await tester.pump(Motion.holdFor ~/ 2);
      final fill = fillOf(tester, pause);
      await press.up();

      expect(
        (moves: moves, half: (fill - 0.5).abs() < 0.02),
        (moves: true, half: true),
      );
    });

    testWidgets('when Pause all is held its whole second, '
        "then Pause all is pulled, each turn's end awaited.", (tester) async {
      final backend = await showOnDesktop(tester, PauseAllPage.atRest);

      await pullHold(tester, holdButton('Pause all'));

      expect(backend.pauseAlls, [false]);
    });

    testWidgets('when Pause all is held its whole second, '
        'then the bar says when and what it paused.', (tester) async {
      await showOnDesktop(tester, PauseAllPage.atRest);

      await pullHold(tester, holdButton('Pause all'));

      expect(barSays('Paused at 18:42 · 16 agents in 8 chats'), findsOneWidget);
    });

    testWidgets('when Pause all is held its whole second, '
        'then no sheet opens, even for a frame, as no turn is waited for.', (
      tester,
    ) async {
      await showOnDesktop(tester, PauseAllPage.atRest);

      final press = await pressOn(tester, holdButton('Pause all'));
      await tester.pump(Motion.holdFor);
      await press.up();
      var shown = false;
      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 50));
        shown = shown || pausingSheet.evaluate().isNotEmpty;
      }

      expect(shown, isFalse);
    });

    testWidgets('when Pause all is let go half its second in, '
        'then nothing is pulled, as the second passes.', (tester) async {
      final backend = await showOnDesktop(tester, PauseAllPage.atRest);

      final press = await pressOn(tester, holdButton('Pause all'));
      await tester.pump(Motion.holdFor ~/ 2);
      await press.up();
      await tester.pump(Motion.holdFor);

      expect(backend.pauseAlls, isEmpty);
    });

    testWidgets('when Pause all is clicked, '
        'then it says Hold to pause.', (tester) async {
      await showOnDesktop(tester, PauseAllPage.atRest);

      await tester.tap(holdButton('Pause all'), kind: PointerDeviceKind.mouse);
      await tester.pump();

      expect(holdSays(tester, holdButton('Pause all')), 'Hold to pause');
    });

    testWidgets("when Pause all is clicked and its hint's time passes, "
        'then it says Pause all again.', (tester) async {
      await showOnDesktop(tester, PauseAllPage.atRest);

      await tester.tap(holdButton('Pause all'), kind: PointerDeviceKind.mouse);
      await tester.pump(HoldButton.hintFor);

      expect(holdSays(tester, holdButton('Pause all')), 'Pause all');
    });
  });

  group('Given reduced motion and every agent at rest,', () {
    testWidgets('when Pause all is pressed and a frame passes, '
        'then its fill is whole, and nothing moves.', (tester) async {
      setReducedMotion(tester);
      await showOnDesktop(tester, PauseAllPage.atRest);
      final pause = holdButton('Pause all');

      final press = await pressOn(tester, pause);
      await tester.pump();
      final fill = fillOf(tester, pause);
      final moves = moving(tester);
      await press.up();

      expect((fill: fill, moves: moves), (fill: 1.0, moves: false));
    });

    testWidgets('when Pause all is held its whole second, '
        'then Pause all is pulled.', (tester) async {
      setReducedMotion(tester);
      final backend = await showOnDesktop(tester, PauseAllPage.atRest);

      await pullHold(tester, holdButton('Pause all'));

      expect(backend.pauseAlls, [false]);
    });
  });

  testWidgets(
    "Given every agent at rest but Search's coordinator, compacting, "
    'when Pause all is held its whole second, '
    "then its sheet opens, Search's step saying it compacts before it pauses.",
    (tester) async {
      await showOnDesktop(tester, PauseAllPage.compacting);

      await pullHold(tester, holdButton('Pause all'));

      expect(
        sheetRows(tester).first,
        startsWith('Search · Larch | Compacting'),
      );
    },
  );

  group('Given Retry fix waiting for your Allow? of its push,', () {
    testWidgets('when Pause all is held its whole second, '
        "then what blocks it opens, listing Retry fix's Allow?.", (
      tester,
    ) async {
      await showOnDesktop(tester, PauseAllPage.blocked);

      await pullHold(tester, holdButton('Pause all'));

      expect(
        find.descendant(
          of: pauseWaits,
          matching: find.text('git push origin fix/sync-retry'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when Pause all is held its whole second, '
        'then nothing is asked of the server, and no chat pauses.', (
      tester,
    ) async {
      final backend = await showOnDesktop(tester, PauseAllPage.blocked);

      await pullHold(tester, holdButton('Pause all'));

      expect(
        (
          asked: backend.pauseAlls.length,
          held: backend.chats.where((chat) => chat.inPauseAll).length,
        ),
        (asked: 0, held: 0),
      );
    });

    testWidgets("when Pause all is held and the Allow?'s row clicked, "
        'then Retry fix opens, and what blocks Pause all folds away.', (
      tester,
    ) async {
      await showOnDesktop(tester, PauseAllPage.blocked);
      await pullHold(tester, holdButton('Pause all'));

      await tester.tap(
        find.descendant(of: pauseWaits, matching: find.byType(NeedRow)),
      );
      await settle(tester);

      expect(
        (
          chat: inChatArea('Retry fix').evaluate().isNotEmpty,
          waits: pauseWaits.evaluate().length,
        ),
        (chat: true, waits: 0),
      );
    });

    testWidgets(
      'when Pause all is held, the Allow? answered and half a short motion passes, '
      'then what blocks Pause all is folding away, neither whole nor gone.',
      (tester) async {
        final backend = await showOnDesktop(tester, PauseAllPage.blocked);
        await pullHold(tester, holdButton('Pause all'));

        backend.chats = PauseAllPage.atRest;
        await deliver(tester);
        await tester.pump();
        await tester.pump(midMotion);
        final grown = grownOf(tester, pauseWaits);

        expect(grown, inExclusiveRange(0, 1));
      },
    );

    testWidgets('when Pause all is held and the Allow? answered, '
        "then what blocks Pause all is gone within motion.md's limit.", (
      tester,
    ) async {
      final backend = await showOnDesktop(tester, PauseAllPage.blocked);
      await pullHold(tester, holdButton('Pause all'));

      backend.chats = PauseAllPage.atRest;
      await deliver(tester);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(pauseWaits, findsNothing);
    });

    testWidgets('when Pause all is held its whole second, '
        'then it says an agent is blocked on you, and nothing has paused.', (
      tester,
    ) async {
      await showOnDesktop(tester, PauseAllPage.blocked);

      await pullHold(tester, holdButton('Pause all'));

      expect(
        find.descendant(
          of: pauseWaits,
          matching: find.text(
            'An agent is blocked on you. Answer it first; nothing has paused.',
          ),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets(
    "Given reduced motion and Retry fix waiting for your Allow? of its push, "
    'when Pause all is held, the Allow? answered and a frame passes, '
    'then what blocks Pause all is gone at once.',
    (tester) async {
      setReducedMotion(tester);
      final backend = await showOnDesktop(tester, PauseAllPage.blocked);
      await pullHold(tester, holdButton('Pause all'));

      backend.chats = PauseAllPage.atRest;
      await deliver(tester);
      await tester.pump();

      expect(pauseWaits, findsNothing);
    },
  );

  testWidgets(
    'Given every agent at rest, on a server that pauses them and loses its answer, '
    'when Pause all is held its whole second, '
    'then the loss is reported, and what blocks Pause all stays shut.',
    (tester) async {
      await showOnDesktop(
        tester,
        PauseAllPage.atRest,
        backend: LosingPauseAll.new,
      );

      await pullHold(tester, holdButton('Pause all'));
      final reported = tester.takeException();

      expect(
        (lost: reported is LostAnswer, waits: pauseWaits.evaluate().length),
        (lost: true, waits: 0),
      );
    },
  );

  testWidgets(
    'Given every agent running, five at work, on a server that refuses Pause all as blocked while the app sees no agent blocked, '
    'when Pause all is held its whole second, '
    'then no sheet opens, and what blocks it does.',
    (tester) async {
      await showOnDesktop(
        tester,
        PauseAllPage.running,
        backend: RefusingPauseAll.new,
      );

      await pullHold(tester, holdButton('Pause all'));
      await opens(tester);

      expect(
        (
          sheet: pausingSheet.evaluate().length,
          waits: pauseWaits.evaluate().length,
        ),
        (sheet: 0, waits: 1),
      );
    },
  );

  group('Given every agent running, five at work,', () {
    testWidgets(
      'when Pause all is held its whole second, '
      'then its sheet lists each chat as its coordinator with its members under it, by project, each with its step and how long its session has run.',
      (tester) async {
        await showOnDesktop(tester, PauseAllPage.running);

        await pullHold(tester, holdButton('Pause all'));

        expect(sheetRows(tester), [
          'Search · Larch | ✓ Stopped | 2h 40m',
          'prototyper | Ending its turn, then pausing | 1h 15m',
          'implementer | ✓ Stopped | 1h 50m',
          'reviewer | ✓ Stopped | 35m',
          'Home · Larch | ✓ Stopped | 1d 3h',
          'Observações · field_notebook | ✓ Stopped | 2h 10m',
          'Contagens · field_notebook | ✓ Stopped | 4h 20m',
          'implementer | Ending its turn, then pausing | 3h 5m',
          'reviewer | Ending its turn, then pausing | 25m',
          'Cadernos · field_notebook | ✓ Stopped | 5h 30m',
          'Design pages · herdr | ✓ Stopped | 6h 15m',
          'Triage · Basalt upkeep | ✓ Stopped | 7h 40m',
          'triager | Ending its turn, then pausing | 3h 20m',
          'Retry fix · pebble_sync | ✓ Stopped | 3h 30m',
          'tester | Ending its turn, then pausing | 1h 10m',
          'implementer | ✓ Stopped | 2h 45m',
        ]);
      },
    );

    testWidgets('when Pause all is held its whole second, '
        'then its sheet says what it pauses, and the turns it waits for.', (
      tester,
    ) async {
      await showOnDesktop(tester, PauseAllPage.running);

      await pullHold(tester, holdButton('Pause all'));

      expect(
        find.descendant(
          of: pausingSheet,
          matching: find.text(
            '16 agents in 8 chats. 5 turns are still running, and each agent '
            'stops once its turn ends.',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when Pause all is held its whole second, '
        'then the bar says how many of its agents have stopped.', (
      tester,
    ) async {
      await showOnDesktop(tester, PauseAllPage.running);

      await pullHold(tester, holdButton('Pause all'));

      expect(barSays('Pausing · 11 of 16 stopped'), findsOneWidget);
    });

    testWidgets('when Pause all is held and the turns it waits for end, '
        "then its sheet is gone within motion.md's limit.", (tester) async {
      final backend = await showOnDesktop(tester, PauseAllPage.running);
      await pullHold(tester, holdButton('Pause all'));

      backend.turnsEnd();
      await deliver(tester);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(pausingSheet, findsNothing);
    });

    testWidgets('when Pause all is held and the turns it waits for end, '
        'then the bar says when and what it paused.', (tester) async {
      final backend = await showOnDesktop(tester, PauseAllPage.running);
      await pullHold(tester, holdButton('Pause all'));

      backend.turnsEnd();
      await deliver(tester);
      await settle(tester);

      expect(barSays('Paused at 18:42 · 16 agents in 8 chats'), findsOneWidget);
    });

    testWidgets('when Pause all is held and Cancel clicked, '
        'then Resume all is asked once.', (tester) async {
      final backend = await showOnDesktop(tester, PauseAllPage.running);
      await pullHold(tester, holdButton('Pause all'));

      await tester.tap(
        find.descendant(of: pausingSheet, matching: find.text('Cancel')),
      );
      await opens(tester);

      expect(backend.resumeAlls, 1);
    });

    testWidgets('when Pause all is held and Cancel clicked, '
        'then no agent is held by Pause all or paused any more.', (
      tester,
    ) async {
      final backend = await showOnDesktop(tester, PauseAllPage.running);
      await pullHold(tester, holdButton('Pause all'));

      await tester.tap(
        find.descendant(of: pausingSheet, matching: find.text('Cancel')),
      );
      await opens(tester);

      expect(
        backend.chats.where((chat) => chat.inPauseAll || chat.paused),
        isEmpty,
      );
    });

    testWidgets(
      "when Pause all is held, its sheet put away with Escape, and the bar's Pausing clicked, "
      'then its sheet opens again.',
      (tester) async {
        await showOnDesktop(tester, PauseAllPage.running);
        await pullHold(tester, holdButton('Pause all'));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await opens(tester);

        await tester.tap(barSays('Pausing · 11 of 16 stopped'));
        await opens(tester);

        expect(pausingSheet, findsOneWidget);
      },
    );

    testWidgets(
      "when Pause all is held, the tester's turn asks for your Allow? and Pause now is clicked, "
      'then Pause now is refused as blocked, reported, and can be clicked again.',
      (tester) async {
        final backend = await showOnDesktop(tester, PauseAllPage.running);
        await pullHold(tester, holdButton('Pause all'));
        backend.chats = [
          for (final chat in backend.chats)
            chat.id == const ChatId(31)
                ? chat.copyWith(approvals: ChatState.retryFix.approvals)
                : chat,
        ];
        await deliver(tester);

        await tester.tap(
          find.descendant(of: pausingSheet, matching: find.text('Pause now')),
        );
        await opens(tester);
        final refusal = tester.takeException();

        expect(
          (
            refused: refusal is Refused,
            again: sheetButton(tester, 'Pause now').onPressed != null,
          ),
          (refused: true, again: true),
        );
      },
    );

    testWidgets('when Pause all is held and Pause now clicked, '
        'then Pause all is asked again, now.', (tester) async {
      final backend = await showOnDesktop(tester, PauseAllPage.running);
      await pullHold(tester, holdButton('Pause all'));

      await tester.tap(
        find.descendant(of: pausingSheet, matching: find.text('Pause now')),
      );
      await opens(tester);

      expect(backend.pauseAlls, [false, true]);
    });

    testWidgets(
      'when Pause all is held and Pause now clicked, on a server that interrupts nothing yet, '
      'then Pause now is spent.',
      (tester) async {
        await showOnDesktop(
          tester,
          PauseAllPage.running,
          backend: LatePauseNow.new,
        );
        await pullHold(tester, holdButton('Pause all'));

        await tester.tap(
          find.descendant(of: pausingSheet, matching: find.text('Pause now')),
        );
        await opens(tester);

        expect(sheetButton(tester, 'Pause now').onPressed, isNull);
      },
    );
  });

  group(
    "Given Pause all held while Search's coordinator compacts, every other agent at rest, its sheet open,",
    () {
      testWidgets('when the compaction ends and half a short motion passes, '
          'then its sheet is folding away, neither whole nor gone.', (
        tester,
      ) async {
        final backend = await showOnDesktop(tester, PauseAllPage.compacting);
        await pullHold(tester, holdButton('Pause all'));

        backend.turnsEnd();
        await deliver(tester);
        await tester.pump();
        await tester.pump(midMotion);
        final grown = grownOf(tester, pausingSheet);

        expect(grown, inExclusiveRange(0, 1));
      });

      testWidgets('when the compaction ends, '
          "then its sheet is gone within motion.md's limit.", (tester) async {
        final backend = await showOnDesktop(tester, PauseAllPage.compacting);
        await pullHold(tester, holdButton('Pause all'));

        backend.turnsEnd();
        await deliver(tester);
        await tester.pump();
        await tester.pump(motionLimit);
        await tester.pump();

        expect(pausingSheet, findsNothing);
      });
    },
  );

  testWidgets(
    "Given reduced motion and Pause all held while Search's coordinator compacts, its sheet open, "
    'when the compaction ends and a frame passes, '
    'then its sheet is gone at once.',
    (tester) async {
      setReducedMotion(tester);
      final backend = await showOnDesktop(tester, PauseAllPage.compacting);
      await pullHold(tester, holdButton('Pause all'));

      backend.turnsEnd();
      await deliver(tester);
      await tester.pump();

      expect(pausingSheet, findsNothing);
    },
  );

  group('Given Search open, every agent at rest,', () {
    testWidgets(
      'when Pause all pauses every agent and half a short motion passes, '
      'then the line over its composer is opening, neither shut nor whole.',
      (tester) async {
        final backend = await showOnDesktop(tester, PauseAllPage.atRest);
        await showChat(tester, ChatState.search.id);

        backend.chats = PauseAllPage.paused;
        await deliver(tester);
        await tester.pump(midMotion);
        final open = openOf(tester, find.byType(PausedWithAll));

        expect(open, inExclusiveRange(0, 1));
      },
    );

    testWidgets('when Pause all pauses every agent, '
        "then the line over its composer is whole within motion.md's limit.", (
      tester,
    ) async {
      final backend = await showOnDesktop(tester, PauseAllPage.atRest);
      await showChat(tester, ChatState.search.id);

      backend.chats = PauseAllPage.paused;
      await deliver(tester);
      final moved = await settle(tester);

      expect(
        (
          inTime: moved <= motionLimit,
          open: openOf(tester, find.byType(PausedWithAll)),
        ),
        (inTime: true, open: 1.0),
      );
    });
  });

  testWidgets('Given reduced motion and Search open, every agent at rest, '
      'when Pause all pauses every agent and a frame passes, '
      'then the line over its composer is whole at once.', (tester) async {
    setReducedMotion(tester);
    final backend = await showOnDesktop(tester, PauseAllPage.atRest);
    await showChat(tester, ChatState.search.id);

    backend.chats = PauseAllPage.paused;
    await deliver(tester);
    await tester.pump();

    expect(openOf(tester, find.byType(PausedWithAll)), 1.0);
  });

  group('Given every agent paused by Pause all,', () {
    testWidgets('when Resume all is held its whole second, '
        'then Resume all is asked once.', (tester) async {
      final backend = await showOnDesktop(tester, PauseAllPage.paused);

      await pullHold(tester, holdButton('Resume all'));

      expect(backend.resumeAlls, 1);
    });

    testWidgets('when Resume all is held its whole second, '
        'then the bar has Pause all again, as every agent is back.', (
      tester,
    ) async {
      await showOnDesktop(tester, PauseAllPage.paused);

      await pullHold(tester, holdButton('Resume all'));
      await settle(tester);

      expect(holdButton('Pause all'), findsOneWidget);
    });

    testWidgets('when Search opens, '
        'then its header has no Pause or Resume.', (tester) async {
      await showOnDesktop(tester, PauseAllPage.paused);

      await showChat(tester, ChatState.search.id);

      expect(
        find.bySemanticsLabel(RegExp(r'^(Pause|Resume) Search')),
        findsNothing,
      );
    });

    testWidgets('when Search opens, '
        'then over its composer it says it paused with everything else.', (
      tester,
    ) async {
      await showOnDesktop(tester, PauseAllPage.paused);

      await showChat(tester, ChatState.search.id);

      expect(find.text('Paused with everything else.'), findsOneWidget);
    });

    testWidgets('when Search opens and Resume this chat is clicked, '
        'then Search alone is asked to resume.', (tester) async {
      final backend = await showOnDesktop(tester, PauseAllPage.paused);
      await showChat(tester, ChatState.search.id);

      await tester.tap(find.text('Resume this chat'));
      await settle(tester);

      expect(backend.resumes, [ChatState.search.id]);
    });

    testWidgets('when the rail lists its chats, '
        'then each avatar there is faded and still.', (tester) async {
      await showOnDesktop(tester, PauseAllPage.paused);

      await settle(tester);

      final avatars = tester.widgetList<Avatar>(
        find.descendant(
          of: find.byType(ChatList),
          matching: find.byType(Avatar),
        ),
      );
      expect(
        (
          all: avatars.isNotEmpty,
          faded: avatars.every((avatar) => avatar.dim && !avatar.working),
        ),
        (all: true, faded: true),
      );
    });
  });

  testWidgets(
    'Given every agent paused by Pause all, and Resume all pulled on a server that brings none back yet, '
    'when Search comes back, '
    'then the bar says Resuming · 1 of 16 back.',
    (tester) async {
      final backend = await showOnDesktop(
        tester,
        PauseAllPage.paused,
        backend: LateResumeAll.new,
      );
      await pullHold(tester, holdButton('Resume all'));

      backend.chats = [
        for (final chat in PauseAllPage.paused)
          chat.id == ChatState.search.id
              ? chat.copyWith(agentId: 't8', pausedAt: null, inPauseAll: false)
              : chat,
      ];
      await deliver(tester);

      expect(barSays('Resuming · 1 of 16 back'), findsOneWidget);
    },
  );

  testWidgets(
    'Given the phone, every agent at rest, '
    'when Home shows, '
    "then Pause all ends its foot, as tall as the machine's line beside it.",
    (tester) async {
      setPhoneDrawingSize(tester);

      await showPauseAll(tester, PauseAllPage.atRest);

      final foot = find.byType(MachineFoot);
      final button = tester.getRect(
        find.descendant(of: foot, matching: holdButton('Pause all')),
      );
      final line = tester.getRect(
        find.descendant(of: foot, matching: machineLine),
      );
      expect(
        (
          after: button.left > line.right,
          tall: button.height,
          ends: button.right <= tester.getRect(foot).right,
        ),
        (after: true, tall: line.height, ends: true),
      );
    },
  );

  testWidgets(
    'Given a phone 320 px wide, every agent at rest, '
    'when Home shows, '
    "then the machine's figures at its foot stand whole beside Pause all, nothing overflowing.",
    (tester) async {
      setWindowSize(tester, const Size(320, 700));

      await showPauseAll(tester, PauseAllPage.atRest);

      expect(tester.takeException(), isNull);
    },
  );

  group(
    "Given the phone, Search's coordinator compacting, every other agent at rest,",
    () {
      testWidgets(
        'when Pause all is held its whole second and half a short motion passes once its sheet shows, '
        'then its sheet is rising, below where it stands risen.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await showPauseAll(tester, PauseAllPage.compacting);

          await holdUntilShows(
            tester,
            holdButton('Pause all'),
            pausingSheet,
            kind: PointerDeviceKind.touch,
          );
          await tester.pump(midMotion);
          final rising = tester.getRect(pausingSheet).top;
          await settle(tester);
          final risen = tester.getRect(pausingSheet).top;

          expect(rising, greaterThan(risen));
        },
      );

      testWidgets('when Pause all is held its whole second, '
          "then its sheet stands risen within motion.md's limit.", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await showPauseAll(tester, PauseAllPage.compacting);

        await holdUntilShows(
          tester,
          holdButton('Pause all'),
          pausingSheet,
          kind: PointerDeviceKind.touch,
        );
        final moved = await settle(tester);

        expect(
          (inTime: moved <= motionLimit, sheet: pausingSheet.evaluate().length),
          (inTime: true, sheet: 1),
        );
      });

      testWidgets(
        "when Home shows and Pause all is held in its touch room above what it draws, "
        'then Pause all is pulled.',
        (tester) async {
          setPhoneDrawingSize(tester);
          final backend = await showPauseAll(tester, PauseAllPage.compacting);

          final above = await holdAboveDrawn(tester, holdButton('Pause all'));

          expect(
            (outside: above, pulls: backend.pauseAlls.length),
            (outside: true, pulls: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion and the phone, Search's coordinator compacting, every other agent at rest, "
    'when Pause all is held its whole second and its sheet shows, '
    'then its sheet stands risen at once.',
    (tester) async {
      setReducedMotion(tester);
      setPhoneDrawingSize(tester);
      await showPauseAll(tester, PauseAllPage.compacting);

      await holdUntilShows(
        tester,
        holdButton('Pause all'),
        pausingSheet,
        kind: PointerDeviceKind.touch,
      );
      final shown = tester.getRect(pausingSheet).top;
      await settle(tester);
      final risen = tester.getRect(pausingSheet).top;

      expect(shown, risen);
    },
  );

  testWidgets('Given the phone, every agent paused by Pause all, '
      'when Resume all is held in its touch room above what it draws, '
      'then Resume all is asked once.', (tester) async {
    setPhoneDrawingSize(tester);
    final backend = await showPauseAll(tester, PauseAllPage.paused);
    await settle(tester);

    final above = await holdAboveDrawn(tester, holdButton('Resume all'));

    expect(
      (outside: above, asked: backend.resumeAlls),
      (outside: true, asked: 1),
    );
  });

  group('Given the phone, every agent at rest,', () {
    testWidgets(
      'when Pause all pauses every agent and half a short motion passes, '
      'then what its foot says of it is opening over the machine, neither shut nor whole.',
      (tester) async {
        setPhoneDrawingSize(tester);
        final backend = await showPauseAll(tester, PauseAllPage.atRest);
        await settle(tester);

        backend.chats = PauseAllPage.paused;
        await deliver(tester);
        await tester.pump(midMotion);
        final midway = tester.getSize(footFold).height;
        await settle(tester);
        final whole = tester.getSize(footFold).height;

        expect(midway, inExclusiveRange(0, whole));
      },
    );

    testWidgets('when Pause all pauses every agent, '
        "then what its foot says of it is whole within motion.md's limit.", (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      final backend = await showPauseAll(tester, PauseAllPage.atRest);
      await settle(tester);

      backend.chats = PauseAllPage.paused;
      await deliver(tester);
      final moved = await settle(tester);

      expect(
        (inTime: moved <= motionLimit, open: openOf(tester, footSays)),
        (inTime: true, open: 1.0),
      );
    });
  });

  testWidgets('Given reduced motion and the phone, every agent at rest, '
      'when Pause all pauses every agent and a frame passes, '
      'then what its foot says of it is whole at once.', (tester) async {
    setReducedMotion(tester);
    setPhoneDrawingSize(tester);
    final backend = await showPauseAll(tester, PauseAllPage.atRest);
    await settle(tester);

    backend.chats = PauseAllPage.paused;
    await deliver(tester);
    await tester.pump();

    expect(openOf(tester, footSays), 1.0);
  });

  testWidgets('Given the phone, every agent running, five at work, '
      'when Pause all is held its whole second, '
      "then each member's name on its sheet shows whole, beside its step.", (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await showPauseAll(tester, PauseAllPage.running);

    await pullHold(
      tester,
      holdButton('Pause all'),
      kind: PointerDeviceKind.touch,
    );

    // Each member's name, as often as the sheet lists it, and whether each
    // shows whole.
    final whole = {
      for (final name in [
        'prototyper',
        'implementer',
        'reviewer',
        'triager',
        'tester',
      ])
        name: [
          for (final words in tester.renderObjectList<RenderParagraph>(
            find.descendant(
              of: find.descendant(of: pausingSheet, matching: find.text(name)),
              matching: find.byType(RichText),
            ),
          ))
            words.getMaxIntrinsicWidth(double.infinity) <= words.size.width,
        ],
    };
    expect(whole, {
      'prototyper': [true],
      'implementer': [true, true, true],
      'reviewer': [true, true],
      'triager': [true],
      'tester': [true],
    });
  });

  group('Given the phone, every agent paused by Pause all,', () {
    testWidgets(
      'when Home shows, '
      "then its foot says when and what it paused, over the machine's line.",
      (tester) async {
        setPhoneDrawingSize(tester);

        await showPauseAll(tester, PauseAllPage.paused);
        await settle(tester);

        final foot = find.byType(MachineFoot);
        final words = tester.getRect(
          find.descendant(
            of: foot,
            matching: find.text('Paused at 18:42 · 16 agents in 8 chats'),
          ),
        );
        final line = tester.getRect(
          find.descendant(of: foot, matching: machineLine),
        );
        expect(words.bottom <= line.top, isTrue);
      },
    );

    testWidgets('when Home shows, '
        "then Resume all ends its foot.", (tester) async {
      setPhoneDrawingSize(tester);

      await showPauseAll(tester, PauseAllPage.paused);
      await settle(tester);

      expect(
        find.descendant(
          of: find.byType(MachineFoot),
          matching: holdButton('Resume all'),
        ),
        findsOneWidget,
      );
    });
  });
}
