import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import 'attention_test.dart' show threadButton;
import 'chat_list_test.dart' show listedOrder;
import 'interrupted_test.dart'
    show at, chats, designPagesRow, onLine, panelButton, rowLine;
import 'pause_held_test.dart' show heldLineSaying;
import 'pause_test.dart' show lineSaying, pauseIn;

// After a restart (A180; startup/p2 A; startup.md, *The agents after a
// restart*; design page 41, section 4): an agent the restart stopped in its
// turn stays paused, with the restart's interruption, and goes on from
// there by itself, shown wherever an interrupted chat shows; one at rest
// stays paused, as any paused chat. The page draws it at 14:35.

/// The avatar on Design pages' row in the list.
Avatar designPagesAvatar(WidgetTester tester) => tester.widget<Avatar>(
  find.descendant(of: designPagesRow, matching: find.byType(Avatar)),
);

/// The line in the open chat's thread that reads [what] first.
Finder threadLine(String what) => find.byWidgetPredicate(
  (widget) => widget is InfoLineRow && widget.what == what,
);

/// A head of Pause all's panel, by its words.
Finder panelHead(String words) =>
    find.descendant(of: pausingSheet, matching: find.text(words));

void main() {
  group(
    "Given Design pages stopped in its turn by WSL's restart, paused at 14:33 and going on by itself at 14:36, the clock at 14:35,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            FakeBackend(
              chats: chats,
              projects: Projects.all,
              clock: drawingClock(at(14, 35)),
            )..restartPaused(
              ChatState.designPages.id,
              at: at(14, 33),
              why: 'WSL restarted',
              interruption: Interruption(
                cause: InterruptionCause.restart,
                since: at(14, 33),
                nextTryAt: at(14, 36),
              ),
            );
      });

      testWidgets('when the window shows, '
          'then its row reads Resumes at 14:36.', (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(at(14, 35)),
        );
        await deliver(tester);

        expect(rowLine('Resumes at 14:36'), findsOneWidget);
      });

      testWidgets('when the window shows, '
          "then its row's avatar wears the gray dot, unfaded.", (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(at(14, 35)),
        );
        await deliver(tester);

        final avatar = designPagesAvatar(tester);
        expect((avatar.mark, avatar.dim), (AvatarMark.interrupted, false));
      });

      testWidgets(
        'when the window shows, '
        'then its row stands last, with the paused, below the chats at rest, as any paused chat.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);

          expect(listedOrder(tester).last, 'Design pages · kestrel');
        },
      );

      testWidgets('when the window shows, '
          'then the status bar says 1 resumes at 14:36.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(at(14, 35)),
        );
        await deliver(tester);

        expect(barSays('1 resumes at 14:36'), findsOneWidget);
      });

      testWidgets(
        "when the bar's words are clicked, "
        "then Pause all's panel lists it under Stopped by a restart, going on at 14:36.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);

          await tester.tap(
            barSays('1 resumes at 14:36'),
            kind: PointerDeviceKind.mouse,
          );
          await opens(tester);

          expect(panelHead('Stopped by a restart'), findsOneWidget);
          expect(sheetRows(tester), [
            'Design pages · kestrel | resumes at 14:36',
          ]);
        },
      );

      testWidgets(
        "when the bar's words are clicked and the panel's Resume all now, "
        'then Ruddr tries it now, and none other.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);
          await tester.tap(
            barSays('1 resumes at 14:36'),
            kind: PointerDeviceKind.mouse,
          );
          await opens(tester);

          await tester.tap(
            panelButton('Resume all now'),
            kind: PointerDeviceKind.mouse,
          );
          await deliver(tester);

          expect(backend.triedByResumeAll, [ChatState.designPages.id]);
        },
      );

      testWidgets(
        'when its chat opens, '
        'then its thread ends on its pause, Paused at 14:33 · WSL restarted, over its line reading Resumes at 14:36.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);

          await showChat(tester, ChatState.designPages.id);

          expect(
            (
              pause: lineSaying(tester, 'Paused at 14:33').detail?.text,
              line: onLine('Resumes at 14:36').evaluate().length,
              over:
                  tester.getRect(threadLine('Paused at 14:33')).bottom <=
                  tester.getRect(onLine('Resumes at 14:36')).top,
            ),
            (pause: '· WSL restarted', line: 1, over: true),
          );
        },
      );

      testWidgets('when its chat opens, '
          'then its header keeps Resume.', (tester) async {
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(at(14, 35)),
        );
        await deliver(tester);

        await showChat(tester, ChatState.designPages.id);

        expect(
          (pauseIn(tester).label, pauseIn(tester).glyph),
          ('Resume Design pages', Glyphs.resume),
        );
      });

      testWidgets(
        'when you write to it, '
        "then your message waits for its agent, which resumes for it, as any paused chat's does.",
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);
          await showChat(tester, ChatState.designPages.id);

          await sendFromComposer(tester, 'Go on with the Projects view.');
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(backend.woken, [ChatState.designPages.id]);
          expect(
            heldLineSaying(
              "Resuming Design pages. This is sent once it's ready. · ",
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Design pages paused at 14:33 by WSL's restart while at rest, the clock at 14:35,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            FakeBackend(
              chats: chats,
              projects: Projects.all,
              clock: drawingClock(at(14, 35)),
            )..restartPaused(
              ChatState.designPages.id,
              at: at(14, 33),
              why: 'WSL restarted',
            );
      });

      testWidgets(
        'when the window shows, '
        'then its row reads paused, as any paused chat: its latest message, its avatar faded with no dot.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);

          final avatar = designPagesAvatar(tester);
          expect(
            (
              latest: rowLine('Drawing the Projects view.').evaluate().length,
              mark: avatar.mark,
              dim: avatar.dim,
            ),
            (latest: 1, mark: null, dim: true),
          );
        },
      );

      testWidgets(
        'when the window shows, '
        'then its row stands last, below the chats at rest, as any paused chat.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);

          expect(listedOrder(tester).last, 'Design pages · kestrel');
        },
      );

      testWidgets('when the window shows, '
          'then the status bar counts nothing that resumes.', (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(at(14, 35)),
        );
        await deliver(tester);

        expect(
          (
            resumes: find.textContaining('resumes at').evaluate().length,
            interrupted: find.textContaining('interrupted').evaluate().length,
          ),
          (resumes: 0, interrupted: 0),
        );
      });
    },
  );

  group(
    "Given Design pages stopped in its turn by WSL's restart, going on by itself at 14:36, and Search at capacity, its next try at 14:40, the clock at 14:35,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            FakeBackend(
                chats: chats,
                projects: Projects.all,
                clock: drawingClock(at(14, 35)),
              )
              ..restartPaused(
                ChatState.designPages.id,
                at: at(14, 33),
                why: 'WSL restarted',
                interruption: Interruption(
                  cause: InterruptionCause.restart,
                  since: at(14, 33),
                  nextTryAt: at(14, 36),
                ),
              )
              ..endsShort(
                ChatState.search.id,
                Interruption(
                  cause: InterruptionCause.capacity,
                  since: at(14, 30),
                  nextTryAt: at(14, 40),
                ),
              );
      });

      testWidgets('when the window shows, '
          'then the status bar says 2 interrupted, next try 14:36.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(at(14, 35)),
        );
        await deliver(tester);

        expect(barSays('2 interrupted · next try 14:36'), findsOneWidget);
      });

      testWidgets(
        "when the bar's count is clicked, "
        "then Pause all's panel lists Search under Claude is at capacity, then Design pages under Stopped by a restart.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);

          await tester.tap(
            barSays('2 interrupted · next try 14:36'),
            kind: PointerDeviceKind.mouse,
          );
          await opens(tester);

          expect(
            tester.getRect(panelHead('Claude is at capacity')).top,
            lessThan(tester.getRect(panelHead('Stopped by a restart')).top),
          );
          expect(sheetRows(tester), [
            'Search · Larch | trying again at 14:40',
            'Design pages · kestrel | resumes at 14:36',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages and Search stopped in their turns by WSL's restart, going on by themselves at 14:36 and 14:37, the clock at 14:35, "
    'when the window shows, '
    'then the status bar says 2 resume at 14:36.',
    (tester) async {
      final backend =
          FakeBackend(
              chats: chats,
              projects: Projects.all,
              clock: drawingClock(at(14, 35)),
            )
            ..restartPaused(
              ChatState.designPages.id,
              at: at(14, 33),
              why: 'WSL restarted',
              interruption: Interruption(
                cause: InterruptionCause.restart,
                since: at(14, 33),
                nextTryAt: at(14, 36),
              ),
            )
            ..restartPaused(
              ChatState.search.id,
              at: at(14, 33),
              why: 'WSL restarted',
              interruption: Interruption(
                cause: InterruptionCause.restart,
                since: at(14, 33),
                nextTryAt: at(14, 37),
              ),
            );
      setDesktopDrawingSize(tester);

      await pumpApp(tester, backend: backend, clock: drawingClock(at(14, 35)));
      await deliver(tester);

      expect(barSays('2 resume at 14:36'), findsOneWidget);
    },
  );

  group(
    "Given Design pages in Claude's usage-limit wait for Main's 5 hours until 15:10, which WSL's restart at 14:33 paused and kept, the clock at 14:35,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            FakeBackend(
              chats: chats,
              projects: Projects.all,
              clock: drawingClock(at(14, 35)),
            )..restartPaused(
              ChatState.designPages.id,
              at: at(14, 33),
              why: 'WSL restarted',
              interruption: Interruption(
                cause: InterruptionCause.usageLimit,
                since: at(14, 0),
                nextTryAt: at(15, 11),
                window: UsageWindowKind.fiveHours,
                waitsFor: LimitWait.itsReset,
                waitsOn: 'Main',
                waitsUntil: at(15, 10),
              ),
            );
      });

      testWidgets(
        'when the window shows, '
        "then its row says it resumes at 15:11, its avatar wearing the gray dot, as before the restart.",
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);

          expect(
            (
              time: find
                  .descendant(
                    of: designPagesRow,
                    matching: find.text('resumes 15:11'),
                  )
                  .evaluate()
                  .length,
              mark: designPagesAvatar(tester).mark,
            ),
            (time: 1, mark: AvatarMark.interrupted),
          );
        },
      );

      testWidgets(
        'when the window shows, '
        'then the status bar counts it among the interrupted, its next try 15:11.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);

          expect(barSays('1 interrupted · next try 15:11'), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given Design pages' lost connection since 8:30, which WSL's restart at 14:33 paused and kept, Ruddr giving up on it there past its 6 hours, the clock at 14:35,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            FakeBackend(
              chats: chats,
              projects: Projects.all,
              clock: drawingClock(at(14, 35)),
            )..restartPaused(
              ChatState.designPages.id,
              at: at(14, 33),
              why: 'WSL restarted',
              interruption: Interruption(
                cause: InterruptionCause.connection,
                since: at(8, 30),
                attempt: 28,
                waitsForYouSince: at(14, 33),
              ),
            );
      });

      testWidgets(
        'when the window shows, '
        'then its row reads that it stopped, its connection lost for 6 hours, as any chat Ruddr gave up on.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);

          expect(
            rowLine('Stopped · Lost connection for 6 hours'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the window shows, '
        "then its row's avatar stands unfaded as any chat Ruddr gave up on.",
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);

          expect(designPagesAvatar(tester).dim, isFalse);
        },
      );

      testWidgets(
        'when its chat opens, '
        'then its card offers Resume and no Open its terminal, as the restart took its terminal.',
        (tester) async {
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(at(14, 35)),
          );
          await deliver(tester);

          await showChat(tester, ChatState.designPages.id);

          expect(threadButton('Resume'), findsOneWidget);
          expect(threadButton('Open its terminal'), findsNothing);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages stopped in its turn by WSL's restart at 23:58, going on by itself at Saturday's 00:01, the clock at 23:59 on Friday, its Interrupted panel open, "
    'when midnight passes, '
    'then its row there says it resumes at 00:01, no longer naming the day.',
    (tester) async {
      final backend =
          FakeBackend(
            chats: chats,
            projects: Projects.all,
            clock: drawingClock(at(23, 59)),
          )..restartPaused(
            ChatState.designPages.id,
            at: at(23, 58),
            why: 'WSL restarted',
            interruption: Interruption(
              cause: InterruptionCause.restart,
              since: at(23, 58),
              nextTryAt: DateTime(2026, 11, 7, 0, 1),
            ),
          );
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend, clock: drawingClock(at(23, 59)));
      await deliver(tester);
      await tester.tap(
        barSays('1 resumes at Sat 00:01'),
        kind: PointerDeviceKind.mouse,
      );
      await opens(tester);

      await tester.pump(const Duration(minutes: 1, seconds: 1));
      await tester.pump();

      expect(sheetRows(tester), ['Design pages · kestrel | resumes at 00:01']);
    },
  );

  testWidgets(
    "Given Search's reviewer stopped in its turn by WSL's restart at 14:33, going on by itself at 14:36, the clock at 14:35, "
    'when Search opens, '
    "then its thread has no line of the reviewer's pause.",
    (tester) async {
      final backend =
          FakeBackend(chats: TeamState.atRest, clock: drawingClock(at(14, 35)))
            ..restartPaused(
              PauseOneState.reviewer.id,
              at: at(14, 33),
              why: 'WSL restarted',
              interruption: Interruption(
                cause: InterruptionCause.restart,
                since: at(14, 33),
                nextTryAt: at(14, 36),
              ),
            );
      await pumpApp(tester, backend: backend, clock: drawingClock(at(14, 35)));
      await deliver(tester);

      await showChat(tester, ChatState.search.id);

      expect(
        find.byWidgetPredicate(
          (widget) => widget is InfoLineRow && widget.what.startsWith('Paused'),
        ),
        findsNothing,
      );
    },
  );
}
