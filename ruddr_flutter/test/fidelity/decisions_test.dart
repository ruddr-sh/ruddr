import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decision_field.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show clickHistory, clickInHistory;
import '../support/decisions_view.dart' show typeInFind;
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';

/// The card state's backend with [release], Observações's release check as
/// it stands, and Observações's thread with its card; with its [view] when
/// given, once you approved it, and your approval's line after the card.
FakeBackend releaseBackend(Decision release, {DecisionView? view}) =>
    DecisionsPage.backend(
      decisions: DecisionsPage.decisionsWith(release),
      views: {release.id: ?view},
      threads: {
        ChatState.observacoes.id: [
          DecisionsPage.releaseCheckCard,
          if (view != null)
            DecisionLine(
              id: 'decision:32:n1',
              at: DecisionsPage.releaseApproval.at,
              decision: release.id,
              entry: DecisionsPage.releaseApproval,
            ),
        ],
      },
    );

/// Opens [decision] in the side panel, as its row does, expanded when
/// asked, waits out what it moves, and decodes the captures it shows, which
/// a test decodes only when asked.
Future<void> showDecision(
  WidgetTester tester,
  DecisionId decision, {
  bool expanded = false,
}) async {
  openDecision(tester, decision, expanded: expanded);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await decodeCaptures(tester);
}

/// Decodes every capture on show, so that the window draws them, and waits
/// out their fading in.
Future<void> decodeCaptures(WidgetTester tester) async {
  final images = [
    for (final element in find.byType(Image).evaluate())
      ((element.widget as Image).image, element),
  ];
  await tester.runAsync(
    () => Future.wait([
      for (final (image, element) in images) precacheImage(image, element),
    ]),
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Draws a state of the decisions page in [brightness]: the window as a
/// desktop drawing at the card state's time, on [backend], [chat] open and
/// [decision] in the side panel, given the window when [expanded], with any
/// other [overrides].
Future<void> drawDecision(
  WidgetTester tester,
  Brightness brightness, {
  required FakeBackend backend,
  required ChatId chat,
  required DecisionId decision,
  bool expanded = false,
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(DecisionsPage.drawnAt),
    overrides: overrides,
  );
  await showChat(tester, chat);
  await showDecision(tester, decision, expanded: expanded);
}

/// Scrolls the side panel's decision to its end, as the page's built
/// drawing is shot to show its commits, and waits out what it moves.
Future<void> scrollPanelToItsEnd(WidgetTester tester) async {
  await tester.drag(
    find
        .descendant(
          of: find.byType(DecisionPane),
          matching: find.byType(Scrollable),
        )
        .first,
    const Offset(0, -2000),
  );
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Scrolls the side panel's decision to its thread, as the page's thread
/// and settled drawings rest there, and waits out what it moves.
Future<void> scrollPanelToThread(WidgetTester tester) async {
  await tester.ensureVisible(
    find.descendant(
      of: find.byType(DecisionPane),
      matching: find.byType(DecisionThread),
    ),
  );
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Ticks P3's 1 and 2 and writes your words in its field, as the page's
/// several drawing has them, and waits out what they move.
Future<void> tickOneAndTwoWithWords(WidgetTester tester) async {
  Finder inPane(Finder finder) =>
      find.descendant(of: find.byType(DecisionPane), matching: finder);
  await tester.tap(inPane(find.text('Captures and the live view in the app')));
  await tester.tap(inPane(find.text('The B harness in Larch')));
  await tester.enterText(
    find.descendant(
      of: find.byType(DecisionFoot),
      matching: find.byType(EditableText),
    ),
    'Not yet for the rfw spike.',
  );
  // The field gives up its cursor, as the page draws it.
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Draws [chat] in [brightness], as a desktop drawing at the card state's
/// time, on [backend], with nothing in the side panel.
Future<void> drawChat(
  WidgetTester tester,
  Brightness brightness, {
  required FakeBackend backend,
  required ChatId chat,
}) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(DecisionsPage.drawnAt),
  );
  await readDecisions(tester);
  await showChat(tester, chat);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Draws [project]'s Decisions view in [brightness], as a desktop drawing
/// at the view state's time, or [at], on the view state's backend.
Future<void> drawView(
  WidgetTester tester,
  Brightness brightness, {
  required ProjectId project,
  DateTime? at,
}) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: DecisionsView.backend(
      finds: {('thread', Projects.kestrel.id): DecisionsView.threadFound},
    ),
    frame: FakeFrame(),
    clock: drawingClock(at ?? DecisionsView.drawnAt),
  );
  await readDecisions(tester);
  await showProject(tester, project, page: ProjectPage.decisions);
}

/// Types `thread` in the view's Find, as the find drawing has it, lets what
/// it finds come back, and leaves the field, as the drawing's caret stands
/// still.
Future<void> findThread(WidgetTester tester) async {
  await typeInFind(tester, 'thread');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// A backend with P8 patched to v2 since the v1 you had seen, its thread as
/// the thread state draws it, v1 kept, and Design pages' thread with its
/// card and lines, as the history state has them.
FakeBackend p8AtV2Backend() => DecisionsPage.backend(
  decisions: DecisionsPage.decisionsWith(p8PatchedSinceV1),
  views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
  versions: DecisionsPage.p8Versions,
  threads: {DecisionsPage.designPages.id: DecisionsPage.designPagesThread},
);

/// P8 patched to v2, which you had seen, as the expanded state has it.
final p8Patched = DecisionsPage.p8.copyWith(latestVersion: 2, seenVersion: 2);

/// P8 patched to v2 since the v1 you had seen, as the thread state has it.
final p8PatchedSinceV1 = DecisionsPage.p8.copyWith(
  latestVersion: 2,
  seenVersion: 1,
);

/// P8 settled on A, its v2 seen, its row naming A as chosen.
final p8Settled = DecisionsPage.p8.copyWith(
  state: DecisionState.settled,
  latestVersion: 2,
  seenVersion: 2,
  chosen: const [TitledOption('A', 'Docked, with Expand')],
);

/// A backend with P8 settled on your answer of A, v1 kept, and Design pages'
/// thread as the settled state has it.
FakeBackend p8SettledBackend() => DecisionsPage.backend(
  decisions: DecisionsPage.decisionsWith(p8Settled),
  views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
  versions: DecisionsPage.p8Versions,
  threads: {
    DecisionsPage.designPages.id: DecisionsPage.designPagesSettledThread,
  },
);

/// Opens Design pages' run under P8's card, which rests on the
/// coordinator's words on the settle, as the settled drawing lists its
/// lines, and waits out what it moves.
Future<void> openSettledRun(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ThreadView),
      matching: find.text(
        "Settled P8 on A. B's captures are gone, and the implementer builds "
        'A next.',
      ),
    ),
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  testWidgets('Given the card drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread,
        },
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );

    final size = await captureWindow(tester, 'card.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the card drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread,
        },
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );

    final size = await captureWindow(tester, 'card.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the expanded drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8Patched),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
        },
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
      expanded: true,
    );

    final size = await captureWindow(tester, 'expanded.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the expanded drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8Patched),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
        },
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
      expanded: true,
    );

    final size = await captureWindow(tester, 'expanded.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the several drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        threads: {DecisionsPage.brief.id: DecisionsPage.briefThread},
      ),
      chat: DecisionsPage.brief.id,
      decision: DecisionsPage.p3.id,
    );
    await tickOneAndTwoWithWords(tester);

    final size = await captureWindow(tester, 'several.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the several drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        threads: {DecisionsPage.brief.id: DecisionsPage.briefThread},
      ),
      chat: DecisionsPage.brief.id,
      decision: DecisionsPage.p3.id,
    );
    await tickOneAndTwoWithWords(tester);

    final size = await captureWindow(tester, 'several.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the embeds drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.p10),
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p10.id,
    );

    final size = await captureWindow(tester, 'embeds.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the embeds drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.p10),
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p10.id,
    );

    final size = await captureWindow(tester, 'embeds.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the goes drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.p17),
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p17.id,
    );

    final size = await captureWindow(tester, 'goes.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the goes drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.p17),
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p17.id,
    );

    final size = await captureWindow(tester, 'goes.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the settled drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8Settled),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesSettledThread,
        },
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );
    await scrollPanelToThread(tester);

    final size = await captureWindow(tester, 'settled.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the settled drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8Settled),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesSettledThread,
        },
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );
    await scrollPanelToThread(tester);

    final size = await captureWindow(tester, 'settled.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given the settled drawing in the light theme, the run under its card open, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.light,
        backend: p8SettledBackend(),
        chat: DecisionsPage.designPages.id,
        decision: DecisionsPage.p8.id,
      );
      await scrollPanelToThread(tester);
      await openSettledRun(tester);

      final size = await captureWindow(tester, 'settled-run.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the settled drawing in the dark theme, the run under its card open, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.dark,
        backend: p8SettledBackend(),
        chat: DecisionsPage.designPages.id,
        decision: DecisionsPage.p8.id,
      );
      await scrollPanelToThread(tester);
      await openSettledRun(tester);

      final size = await captureWindow(tester, 'settled-run.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' chat once P8 settled on your answer of A, its card shrunk to its question and Settled, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawChat(
        tester,
        Brightness.light,
        backend: p8SettledBackend(),
        chat: DecisionsPage.designPages.id,
      );

      final size = await captureWindow(tester, 'settled-card.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' chat once P8 settled on your answer of A, its card shrunk to its question and Settled, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawChat(
        tester,
        Brightness.dark,
        backend: p8SettledBackend(),
        chat: DecisionsPage.designPages.id,
      );

      final size = await captureWindow(tester, 'settled-card.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' chat on the phone once P8 settled on your answer of A, its card shrunk to its question and Settled, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: p8SettledBackend(),
        clock: drawingClock(DecisionsPage.drawnAt),
      );
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.designPages.id);

      final size = await captureWindow(tester, 'settled-card.phone.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given Design pages' chat on the phone once P8 settled on your answer of A, its card shrunk to its question and Settled, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: p8SettledBackend(),
        clock: drawingClock(DecisionsPage.drawnAt),
      );
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.designPages.id);

      final size = await captureWindow(tester, 'settled-card.phone.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    "Given Observações's chat once its list's check is done, its card shrunk to its question and Done, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawChat(
        tester,
        Brightness.light,
        backend: DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
          ),
          threads: {
            ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
          },
        ),
        chat: ChatState.observacoes.id,
      );

      final size = await captureWindow(tester, 'check-done.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's chat once its list's check is done, its card shrunk to its question and Done, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawChat(
        tester,
        Brightness.dark,
        backend: DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
          ),
          threads: {
            ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
          },
        ),
        chat: ChatState.observacoes.id,
      );

      final size = await captureWindow(tester, 'check-done.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P8's history once it settled on your answer of A, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.light,
        backend: p8SettledBackend(),
        chat: DecisionsPage.designPages.id,
        decision: DecisionsPage.p8.id,
      );
      await clickHistory(tester);

      final size = await captureWindow(tester, 'history-settled.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P8's history once it settled on your answer of A, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.dark,
        backend: p8SettledBackend(),
        chat: DecisionsPage.designPages.id,
        decision: DecisionsPage.p8.id,
      );
      await clickHistory(tester);

      final size = await captureWindow(tester, 'history-settled.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given the thread drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8PatchedSinceV1),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
        },
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );
    await scrollPanelToThread(tester);

    final size = await captureWindow(tester, 'thread.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the thread drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8PatchedSinceV1),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
        },
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );
    await scrollPanelToThread(tester);

    final size = await captureWindow(tester, 'thread.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given the thread drawing at the top of its decision, A marked changed, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.light,
        backend: DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(p8PatchedSinceV1),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
          threads: {
            DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
          },
        ),
        chat: DecisionsPage.designPages.id,
        decision: DecisionsPage.p8.id,
      );

      final size = await captureWindow(tester, 'thread-top.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the thread drawing at the top of its decision, A marked changed, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.dark,
        backend: DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(p8PatchedSinceV1),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
          threads: {
            DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
          },
        ),
        chat: DecisionsPage.designPages.id,
        decision: DecisionsPage.p8.id,
      );

      final size = await captureWindow(tester, 'thread-top.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the expanded drawing with its thread shown, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.light,
        backend: DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(p8Patched),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        ),
        chat: DecisionsPage.designPages.id,
        decision: DecisionsPage.p8.id,
        expanded: true,
      );
      await tester.tap(find.text('Thread · 2'));
      await tester.pump();
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'expanded-thread.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the expanded drawing with its thread shown, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.dark,
        backend: DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(p8Patched),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        ),
        chat: DecisionsPage.designPages.id,
        decision: DecisionsPage.p8.id,
        expanded: true,
      );
      await tester.tap(find.text('Thread · 2'));
      await tester.pump();
      await tester.pump(motionLimit);

      final size = await captureWindow(tester, 'expanded-thread.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given Observações's check card drawing in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawChat(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        threads: {
          ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
        },
      ),
      chat: ChatState.observacoes.id,
    );

    final size = await captureWindow(tester, 'check.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Observações's check card drawing in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawChat(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        threads: {
          ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
        },
      ),
      chat: ChatState.observacoes.id,
    );

    final size = await captureWindow(tester, 'check.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given Observações's release, a check asking for a go, its card and the side panel showing it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.light,
        backend: releaseBackend(DecisionsPage.releaseCheck),
        chat: ChatState.observacoes.id,
        decision: DecisionsPage.releaseCheck.id,
      );

      final size = await captureWindow(tester, 'check-approve.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check asking for a go, its card and the side panel showing it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.dark,
        backend: releaseBackend(DecisionsPage.releaseCheck),
        chat: ChatState.observacoes.id,
        decision: DecisionsPage.releaseCheck.id,
      );

      final size = await captureWindow(tester, 'check-approve.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check asking for a go, approved at 14:41 and waiting on Observações, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.light,
        backend: releaseBackend(
          DecisionsPage.releaseApproved,
          view: DecisionsPage.releaseApprovedView,
        ),
        chat: ChatState.observacoes.id,
        decision: DecisionsPage.releaseCheck.id,
      );

      final size = await captureWindow(tester, 'check-approved.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check asking for a go, approved at 14:41 and waiting on Observações, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.dark,
        backend: releaseBackend(
          DecisionsPage.releaseApproved,
          view: DecisionsPage.releaseApprovedView,
        ),
        chat: ChatState.observacoes.id,
        decision: DecisionsPage.releaseCheck.id,
      );

      final size = await captureWindow(tester, 'check-approved.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check asking for a go, approved at 14:41 and settled at 14:44, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.light,
        backend: releaseBackend(
          DecisionsPage.releaseCheck.copyWith(state: DecisionState.settled),
          view: DecisionsPage.releaseCheckSettledView,
        ),
        chat: ChatState.observacoes.id,
        decision: DecisionsPage.releaseCheck.id,
      );

      final size = await captureWindow(tester, 'check-approve-settled.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Observações's release, a check asking for a go, approved at 14:41 and settled at 14:44, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.dark,
        backend: releaseBackend(
          DecisionsPage.releaseCheck.copyWith(state: DecisionState.settled),
          view: DecisionsPage.releaseCheckSettledView,
        ),
        chat: ChatState.observacoes.id,
        decision: DecisionsPage.releaseCheck.id,
      );

      final size = await captureWindow(tester, 'check-approve-settled.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given the built drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawView(
      tester,
      Brightness.light,
      project: Projects.larch.id,
      at: DecisionsPage.drawnAt,
    );
    await showDecision(tester, DecisionsPage.rows.id);

    final size = await captureWindow(tester, 'built.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the built drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawView(
      tester,
      Brightness.dark,
      project: Projects.larch.id,
      at: DecisionsPage.drawnAt,
    );
    await showDecision(tester, DecisionsPage.rows.id);

    final size = await captureWindow(tester, 'built.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the history drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: p8AtV2Backend(),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );
    await clickHistory(tester);

    final size = await captureWindow(tester, 'history.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the history drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: p8AtV2Backend(),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );
    await clickHistory(tester);

    final size = await captureWindow(tester, 'history.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given P8's v1 shown from its history in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: p8AtV2Backend(),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );
    await clickHistory(tester);
    await clickInHistory(tester, 'Show v1');

    final size = await captureWindow(tester, 'show.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given P8's v1 shown from its history in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: p8AtV2Backend(),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );
    await clickHistory(tester);
    await clickInHistory(tester, 'Show v1');

    final size = await captureWindow(tester, 'show.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given kestrel's Decisions view drawing in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawView(tester, Brightness.light, project: Projects.kestrel.id);

    final size = await captureWindow(tester, 'view.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given kestrel's Decisions view drawing in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawView(tester, Brightness.dark, project: Projects.kestrel.id);

    final size = await captureWindow(tester, 'view.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the find drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawView(tester, Brightness.light, project: Projects.kestrel.id);
    await findThread(tester);

    final size = await captureWindow(tester, 'find.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the find drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawView(tester, Brightness.dark, project: Projects.kestrel.id);
    await findThread(tester);

    final size = await captureWindow(tester, 'find.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given the built drawing scrolled to its commits in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.light,
        backend: DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(DecisionsPage.rows),
        ),
        chat: ChatState.search.id,
        decision: DecisionsPage.rows.id,
      );
      await scrollPanelToItsEnd(tester);

      final size = await captureWindow(tester, 'commits.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the built drawing scrolled to its commits in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.dark,
        backend: DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(DecisionsPage.rows),
        ),
        chat: ChatState.search.id,
        decision: DecisionsPage.rows.id,
      );
      await scrollPanelToItsEnd(tester);

      final size = await captureWindow(tester, 'commits.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Home with the decisions drawing on the phone in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(),
        clock: drawingClock(DecisionsPage.drawnAt),
      );
      await readDecisions(tester);

      final size = await captureWindow(tester, 'decisions-home.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given Home with the decisions drawing on the phone in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(),
        clock: drawingClock(DecisionsPage.drawnAt),
      );
      await readDecisions(tester);

      final size = await captureWindow(tester, 'decisions-home.dark');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given the card drawing in the light theme, with another build installed, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.light,
        backend: DecisionsPage.backend(
          threads: {
            DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread,
          },
        ),
        chat: DecisionsPage.designPages.id,
        decision: DecisionsPage.p8.id,
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );

      final size = await captureWindow(tester, 'reopen-card.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the card drawing in the dark theme, with another build installed, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.dark,
        backend: DecisionsPage.backend(
          threads: {
            DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread,
          },
        ),
        chat: DecisionsPage.designPages.id,
        decision: DecisionsPage.p8.id,
        overrides: runningBuild('b1', install: FakeInstall(build: 'b2')),
      );

      final size = await captureWindow(tester, 'reopen-card.dark');

      expect(size, desktopDrawing);
    },
  );
}
