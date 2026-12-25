import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/still_bars.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewGroup;
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show ChatAvatar;
import 'package:ruddr_flutter/src/shell/chat_pages.dart'
    show ChatPagesList, pagesStyleProvider;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageHeadTitle;
import 'package:ruddr_flutter/src/shell/project_work.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/avatars.dart';
import '../support/calls.dart' show containerOf;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/decisions_view.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'new_project_test.dart' show risesOver, stillIn;
import 'projects_rail_test.dart' show projectView;
import '../support/keys.dart' show findTip;

// A132 (design page 26, loading/p1 B, p2 A, p3 A; loading.md): a view with
// nothing yet shows Ruddr's face in its middle once it has waited half a
// second, working, and what it read fades in as the face goes; while the
// server can't be reached, the window's foot says so, painted, and the
// face stands still over "Waiting for the server"; a reading that failed
// says why, and reads again on a click, unless trying again can't change
// it.

/// Ruddr's own face, where what a view reads will stand.
Finder get ruddrFace => find.descendant(
  of: find.byType(OnItsWayFace),
  matching: find.byWidgetPredicate(
    (widget) => widget is Avatar && widget.seed == WaitFace.ruddrSeed,
  ),
);

/// [words] under the face where what a view reads will stand.
Finder faceSays(String words) =>
    find.descendant(of: find.byType(OnItsWayFace), matching: find.text(words));

/// Holds kestrel's work on its way, for as long as the test runs, made in its
/// own zone, where its frames run.
Completer<void> holdWork(FakeBackend backend) {
  final held = Completer<void>();
  addTearDown(() => held.isCompleted ? null : held.complete());
  backend.workHeld = held.future;
  return held;
}

/// Clicks Code in kestrel's views, and lets [time] pass.
Future<void> clickCode(WidgetTester tester, Duration time) async {
  await tester.tap(projectView('Code'));
  await tester.pump();
  await tester.pump(time);
}

/// The status bar's ground, as it is painted.
Color statusBarGround(WidgetTester tester) => tester
    .widget<Container>(
      find
          .descendant(
            of: find.byType(StatusBar),
            matching: find.byType(Container),
          )
          .first,
    )
    .color!;

/// Opens [page] beside the chat, as its card does, and lets [time] pass.
Future<void> openPageHeld(
  WidgetTester tester,
  PageId page,
  Duration time,
) async {
  containerOf(tester).read(sidePanelProvider.notifier).openPage(page);
  await tester.pump();
  await tester.pump(time);
}

void main() {
  readsSemantics();

  group(
    "Given Projects open on kestrel's Overview on the desktop, the server holding kestrel's work,",
    () {
      testWidgets('when Code is clicked and 400 ms pass, '
          'then no face shows.', (tester) async {
        final backend = CodeWork.backend();
        holdWork(backend);
        await startOnKestrel(tester, backend);

        await clickCode(tester, const Duration(milliseconds: 400));

        expect(ruddrFace, findsNothing);
      });

      testWidgets(
        'when Code is clicked and 600 ms pass, '
        "then Ruddr's face stands in its middle, working, over \"Reading kestrel's work…\".",
        (tester) async {
          final backend = CodeWork.backend();
          holdWork(backend);
          await startOnKestrel(tester, backend);

          await clickCode(tester, const Duration(milliseconds: 600));

          expect(
            (
              says: faceSays("Reading kestrel's work…").evaluate().length,
              working: tester.widget<Avatar>(ruddrFace).working,
              middle:
                  (tester.getCenter(ruddrFace).dx -
                          tester.getCenter(find.byType(ProjectWork)).dx)
                      .abs() <
                  1,
            ),
            (says: 1, working: true, middle: true),
          );
        },
      );

      testWidgets(
        'when Code is clicked, its face comes in, the work comes and half the rise passes, '
        "then its face has risen from its middle, fading, as Optimizer's row rises in under it, part shown, less than its rise below its place.",
        (tester) async {
          final backend = CodeWork.backend();
          final held = holdWork(backend);
          await startOnKestrel(tester, backend);
          await clickCode(tester, const Duration(milliseconds: 600));
          await tester.pump(motionLimit);
          final stood = tester.getCenter(ruddrFace);

          held.complete();
          await deliver(tester);
          await tester.pump(Motion.full.long ~/ 2);
          final row = find.descendant(
            of: find.byType(ProjectWork),
            matching: find.text('Optimizer'),
          );
          final face = (
            shows: opacityOf(tester, ruddrFace),
            at: tester.getCenter(ruddrFace),
          );
          final coming = (
            shows: opacityOf(tester, row),
            top: tester.getTopLeft(row).dy,
          );
          await tester.pump(Motion.full.long);
          final rests = tester.getTopLeft(row).dy;

          expect(
            (
              faceRisen: face.at.dy < stood.dy,
              faceFading: face.shows > 0 && face.shows < 1,
              rowFading: coming.shows > 0 && coming.shows < 1,
              rowBelow: coming.top > rests && coming.top - rests < historyRise,
            ),
            (
              faceRisen: true,
              faceFading: true,
              rowFading: true,
              rowBelow: true,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Projects open on kestrel's Overview on the desktop, the server holding kestrel's work, and the server lost, "
    'when Code is clicked and 600 ms pass, '
    "then Ruddr's face stands still over \"Waiting for the server\".",
    (tester) async {
      final backend = CodeWork.backend();
      holdWork(backend);
      await startOnKestrel(tester, backend);
      backend.loseServer(after: const Duration(seconds: 3));
      await deliver(tester);

      await clickCode(tester, const Duration(milliseconds: 600));
      final rises = await risesOver(tester, ruddrFace);

      expect(
        (
          says: faceSays('Waiting for the server').evaluate().length,
          still: stillIn(rises),
          working: tester.widget<Avatar>(ruddrFace).working,
        ),
        (says: 1, still: true, working: false),
      );
    },
  );

  testWidgets(
    "Given Projects open on kestrel's Overview on the desktop under reduced motion, the server holding kestrel's work, "
    'when Code is clicked and 600 ms pass, '
    "then Ruddr's face holds still in its ring.",
    (tester) async {
      setReducedMotion(tester);
      final backend = CodeWork.backend();
      holdWork(backend);
      await startOnKestrel(tester, backend);

      await clickCode(tester, const Duration(milliseconds: 600));
      final rises = await risesOver(tester, ruddrFace);

      expect(
        (stillIn(rises), opacityOf(tester, inkRingOn(tester, ruddrFace))),
        (true, 1.0),
      );
    },
  );

  testWidgets(
    "Given Projects open on kestrel's Overview on the desktop, its window out of focus, the server holding kestrel's work, "
    'when Code is clicked and 600 ms pass, '
    "then Ruddr's face holds still in its ring.",
    (tester) async {
      addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
      final backend = CodeWork.backend();
      holdWork(backend);
      await startOnKestrel(tester, backend);
      await moveAppTo(tester, AppLifecycleState.inactive);

      await clickCode(tester, const Duration(milliseconds: 600));
      final rises = await risesOver(tester, ruddrFace);

      expect(
        (stillIn(rises), opacityOf(tester, inkRingOn(tester, ruddrFace))),
        (true, 1.0),
      );
    },
  );

  group(
    "Given Projects open on kestrel's Overview on the desktop, the server's read of kestrel's work failing for no answer in 20 s,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = CodeWork.backend()
          ..workFailure = TimeoutException(
            'reviews.work',
            const Duration(seconds: 20),
          );
      });

      testWidgets(
        'when Code is clicked, '
        "then it says \"Couldn't read kestrel's work\" and that the server didn't answer in 20 s.",
        (tester) async {
          await startOnKestrel(tester, backend);

          await clickCode(tester, motionLimit);

          expect(
            (
              failed: faceSays(
                "Couldn't read kestrel's work",
              ).evaluate().length,
              why: faceSays(
                "The server didn't answer in 20 s",
              ).evaluate().length,
            ),
            (failed: 1, why: 1),
          );
        },
      );

      testWidgets(
        "when Code is clicked, the server answers again, and \"Couldn't read kestrel's work\" is clicked, "
        "then Optimizer's row shows.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await clickCode(tester, motionLimit);

          backend.workFailure = null;
          await tester.tap(faceSays("Couldn't read kestrel's work"));
          await deliver(tester);
          await settle(tester);

          expect(
            find.descendant(
              of: find.byType(ProjectWork),
              matching: find.text('Optimizer'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given Projects open on kestrel's Overview on the desktop, the server refusing kestrel's work for a project it doesn't have, "
    'when Code is clicked, '
    'then it says why, with no Try again.',
    (tester) async {
      final backend = CodeWork.backend()
        ..workFailure = const Refused('no project 7');
      await startOnKestrel(tester, backend);

      await clickCode(tester, motionLimit);

      expect(
        (
          why: faceSays('no project 7').evaluate().length,
          again: findTip('Try again').evaluate().length,
        ),
        (why: 1, again: 0),
      );
    },
  );

  testWidgets(
    "Given Projects open on kestrel's Overview on the desktop, kestrel a folder in no git repository, with no work, "
    'when Code is clicked, '
    'then its Work says kestrel has no changes to show, being no repository, with no Try again (S212).',
    (tester) async {
      final backend = CodeWork.backend(
        work: const [],
        projects: Projects.allKestrelInNoRepository,
      );
      await startOnKestrel(tester, backend);

      await clickCode(tester, motionLimit);

      expect(
        (
          why: faceSays(
            "kestrel isn't a git repository, so Work has no changes to show",
          ).evaluate().length,
          again: findTip('Try again').evaluate().length,
        ),
        (why: 1, again: 0),
      );
    },
  );

  testWidgets(
    "Given Projects open on kestrel's Overview on the desktop, kestrel a folder in no git repository, the server holding its work, "
    'when Code is clicked and 600 ms pass, '
    'then its Work says it is reading it, and nothing yet of having no changes to show (S283).',
    (tester) async {
      final backend = CodeWork.backend(
        work: const [],
        projects: Projects.allKestrelInNoRepository,
      );
      holdWork(backend);
      await startOnKestrel(tester, backend);

      await clickCode(tester, const Duration(milliseconds: 600));

      expect(
        (
          reading: faceSays("Reading kestrel's work…").evaluate().length,
          why: faceSays(
            "kestrel isn't a git repository, so Work has no changes to show",
          ).evaluate().length,
        ),
        (reading: 1, why: 0),
      );
    },
  );

  testWidgets(
    "Given Projects open on kestrel's Overview on the desktop, kestrel a folder in no git repository, "
    "and its work Optimizer's review of the branch pebble-sync of basalt, another repository, "
    'when Code is clicked, '
    'then its Work shows that row, and says nothing of having no changes to show (S283).',
    (tester) async {
      final backend = CodeWork.backend(
        work: [
          WorkRow(
            key: 'branch:44',
            kind: WorkKind.chat,
            chat: CodeWork.optimizer.id,
            page: const PageId(44),
            faces: [CodeWork.optimizer.id],
            folders: const [WorkFolder(name: 'basalt', branch: 'pebble-sync')],
            files: 3,
            added: 120,
            removed: 8,
            at: DateTime(2026, 11, 19, 15, 30),
            group: ReviewGroup.toReview,
          ),
        ],
        projects: Projects.allKestrelInNoRepository,
      );
      await startOnKestrel(tester, backend);

      await clickCode(tester, motionLimit);

      expect(
        (
          row: find.text('basalt · pebble-sync').evaluate().length,
          why: faceSays(
            "kestrel isn't a git repository, so Work has no changes to show",
          ).evaluate().length,
        ),
        (row: 1, why: 0),
      );
    },
  );

  group(
    'Given the window on the desktop, the server lost at 15:42, its next try in 3 s,',
    () {
      testWidgets(
        'when it shows, '
        "then the status bar is painted, and at its start says it can't reach the server since 15:42, trying again in 3 s.",
        (tester) async {
          final backend = CodeWork.backend();
          await startOnKestrel(tester, backend);

          backend.loseServer(after: const Duration(seconds: 3));
          await deliver(tester);

          final palette = Palette.of(tester.element(find.byType(StatusBar)));
          expect(
            (
              says: find
                  .descendant(
                    of: find.byType(StatusBar),
                    matching: find.text("Can't reach the server"),
                  )
                  .evaluate()
                  .length,
              when: find
                  .descendant(
                    of: find.byType(StatusBar),
                    matching: find.text('since 15:42 · trying again in 3 s'),
                  )
                  .evaluate()
                  .length,
              ground: statusBarGround(tester),
            ),
            (
              says: 1,
              when: 1,
              ground: unreachedPaint(palette, palette.surface).ground,
            ),
          );
        },
      );

      testWidgets("when \"Can't reach the server\" is clicked, "
          'then every stream waiting to open again is asked to, at once.', (
        tester,
      ) async {
        final backend = CodeWork.backend();
        await startOnKestrel(tester, backend);
        backend.loseServer(after: const Duration(seconds: 3));
        await deliver(tester);
        await tester.pump(motionLimit);

        await tester.tap(find.text("Can't reach the server"));
        await tester.pump();

        expect(backend.tryNows, 1);
      });

      testWidgets('when the server is heard again, '
          'then the status bar says nothing of it, on its own ground.', (
        tester,
      ) async {
        final backend = CodeWork.backend();
        await startOnKestrel(tester, backend);
        backend.loseServer(after: const Duration(seconds: 3));
        await deliver(tester);

        backend.reachServer();
        await deliver(tester);

        final palette = Palette.of(tester.element(find.byType(StatusBar)));
        expect(
          (
            says: find.text("Can't reach the server").evaluate().length,
            ground: statusBarGround(tester),
          ),
          (says: 0, ground: palette.surface),
        );
      });
    },
  );

  group('Given Home on the phone, the server lost, its next try in 3 s,', () {
    testWidgets('when it shows, '
        "then its foot says it can't reach your server, trying again in 3 s.", (
      tester,
    ) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        clock: drawingClock(),
      );
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);

      backend.loseServer(after: const Duration(seconds: 3));
      await deliver(tester);

      expect(
        (
          says: find
              .descendant(
                of: find.byType(MachineFoot),
                matching: find.text("Can't reach your server"),
              )
              .evaluate()
              .length,
          when: find
              .descendant(
                of: find.byType(MachineFoot),
                matching: find.text('trying again in 3 s'),
              )
              .evaluate()
              .length,
        ),
        (says: 1, when: 1),
      );
    });

    testWidgets("when \"Can't reach your server\" is tapped, "
        'then every stream waiting to open again is asked to, at once.', (
      tester,
    ) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        clock: drawingClock(),
      );
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      backend.loseServer(after: const Duration(seconds: 3));
      await deliver(tester);

      await tester.tap(find.text("Can't reach your server"));
      await tester.pump();

      expect(backend.tryNows, 1);
    });
  });

  testWidgets(
    'Given Home on the phone, its server at a Tailscale address, the server lost, its next try in 3 s, '
    'when it shows, '
    'then its foot says Tailscale may be off, trying again in 3 s.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        clock: drawingClock(),
      );
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backend,
        overrides: [
          serverAddressProvider.overrideWithValue(
            Uri.parse('http://pc.tailnet.ts.net:8740/'),
          ),
        ],
      );

      backend.loseServer(after: const Duration(seconds: 3));
      await deliver(tester);

      expect(
        find.descendant(
          of: find.byType(MachineFoot),
          matching: find.text('Tailscale may be off · trying again in 3 s'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given kestrel's Decisions view on the desktop, the server holding the decisions, "
    'when 2 s pass, '
    'then no frame says nothing waits on you.',
    (tester) async {
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      final backend = DecisionsView.backend(decisions: const [])
        ..decisionsHeld = held.future;
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      final said = await eachFrame(
        tester,
        const Duration(seconds: 2),
        () => inView(find.text('Nothing waits on you')).evaluate().length,
      );

      expect(said.toSet(), {0});
    },
  );

  testWidgets(
    "Given Projects open on kestrel on the phone, the server holding kestrel's work, "
    'when Code is tapped and 600 ms pass, '
    "then Ruddr's face stands under Code's switch, working, over \"Reading kestrel's work…\".",
    (tester) async {
      final backend = CodeWork.backend();
      holdWork(backend);
      await startOnKestrelPhone(tester, backend);

      await clickCode(tester, const Duration(milliseconds: 600));

      expect(
        (
          says: faceSays("Reading kestrel's work…").evaluate().length,
          working: tester.widget<Avatar>(ruddrFace).working,
          under:
              tester.getRect(find.byType(CodeSwitch)).bottom <=
              tester.getRect(ruddrFace).top,
        ),
        (says: 1, working: true, under: true),
      );
    },
  );

  testWidgets(
    "Given Projects open on kestrel on the phone, the server holding kestrel's work, and the server lost, "
    'when Code is tapped and 600 ms pass, '
    "then Ruddr's face stands still over \"Waiting for the server\".",
    (tester) async {
      final backend = CodeWork.backend();
      holdWork(backend);
      await startOnKestrelPhone(tester, backend);
      backend.loseServer(after: const Duration(seconds: 3));
      await deliver(tester);

      await clickCode(tester, const Duration(milliseconds: 600));
      final rises = await risesOver(tester, ruddrFace);

      expect(
        (
          says: faceSays('Waiting for the server').evaluate().length,
          still: stillIn(rises),
          working: tester.widget<Avatar>(ruddrFace).working,
        ),
        (says: 1, still: true, working: false),
      );
    },
  );

  testWidgets(
    "Given Projects open on kestrel on the phone, the server's read of kestrel's work failing for no answer in 20 s, "
    "when Code is tapped, the server answers again, and \"Couldn't read kestrel's work\" is tapped, "
    "then Optimizer's row shows.",
    (tester) async {
      final backend = CodeWork.backend()
        ..workFailure = TimeoutException(
          'reviews.work',
          const Duration(seconds: 20),
        );
      await startOnKestrelPhone(tester, backend);

      await clickCode(tester, motionLimit);
      backend.workFailure = null;
      await tester.tap(faceSays("Couldn't read kestrel's work"));
      await deliver(tester);
      await settle(tester);

      expect(
        find.descendant(
          of: find.byType(ProjectWork),
          matching: find.text('Optimizer'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Projects open on kestrel on the phone, the server holding the decisions, "
    'when Decisions is tapped and 2 s pass, '
    'then no frame says nothing waits on you.',
    (tester) async {
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      final backend = CodeWork.backend()..decisionsHeld = held.future;
      await startOnKestrelPhone(tester, backend);

      await tester.tap(projectView('Decisions'));
      final said = await eachFrame(
        tester,
        const Duration(seconds: 2),
        () => inView(find.text('Nothing waits on you')).evaluate().length,
      );

      expect(said.toSet(), {0});
    },
  );

  testWidgets(
    "Given Projects open on kestrel's Overview on the desktop, the pages' style read, the server holding kestrel's kept list, "
    'when Pages is clicked and 600 ms pass, '
    "then Ruddr's face stands in its list over \"Reading the pages…\".",
    (tester) async {
      final held = Completer<void>();
      addTearDown(() => held.isCompleted ? null : held.complete());
      await startOnKestrel(tester, CodeWork.backend()..keptHeld = held.future);
      containerOf(tester).read(pagesStyleProvider(false));
      await deliver(tester);

      await tester.tap(projectView('Pages'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(
        find.descendant(
          of: find.descendant(
            of: find.byType(ChatPagesList),
            matching: find.byType(OnItsWayFace),
          ),
          matching: find.text('Reading the pages…'),
        ),
        findsOneWidget,
      );
    },
  );

  // A page of an archived chat, which no chat's model holds, waits for
  // its own view (A132); one a model holds opens from it (A138).
  group(
    "Given Brief, archived, holding kestrel's Projects page, which no chat's model holds, and the server holding the page's view,",
    () {
      late FakeBackend backend;

      setUp(() {
        final held = Completer<void>();
        addTearDown(() => held.isCompleted ? null : held.complete());
        backend = KestrelPages.backend()
          ..chats = [
            for (final chat in DecisionsPage.chats)
              chat.id == DecisionsPage.brief.id
                  ? chat.copyWith(archivedAt: DateTime(2026, 11, 6, 9))
                  : chat,
          ]
          ..pageViewHeld = held.future;
      });

      testWidgets('when the page opens beside Design pages and 400 ms pass, '
          'then no face stands over it.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await openPageHeld(
          tester,
          KestrelPages.projects.id,
          const Duration(milliseconds: 400),
        );

        expect(inPage(find.byType(OnItsWayFace)), findsNothing);
      });

      testWidgets(
        'when the page opens beside Design pages and 600 ms pass, '
        "then Brief's face stands over it, working, over \"Reading the page…\".",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await openPageHeld(
            tester,
            KestrelPages.projects.id,
            const Duration(milliseconds: 600),
          );

          final face = inPage(find.byType(OnItsWayFace));
          expect(
            (
              says: find
                  .descendant(
                    of: face,
                    matching: find.text('Reading the page…'),
                  )
                  .evaluate()
                  .length,
              whose: tester
                  .widgetList<ChatAvatar>(
                    find.descendant(
                      of: face,
                      matching: find.byType(ChatAvatar),
                    ),
                  )
                  .map(
                    (avatar) =>
                        '${avatar.chat.name}${avatar.moving ?? false ? ', working' : ''}',
                  )
                  .join('; '),
            ),
            (says: 1, whose: 'Brief, working'),
          );
        },
      );

      // Its view's load is a wait like its reading: the face its reading
      // showed stays through it, with no new 500 ms (L308; loading/p4 A).
      testWidgets(
        'when the page opens beside Design pages, its view taking 2 s to load it, 600 ms pass and the server gives its view, '
        "then Brief's face stands over it on each frame of the next second.",
        (tester) async {
          // Held in the test's own zone, so that its view comes as the
          // tester pumps.
          final held = Completer<void>();
          backend.pageViewHeld = held.future;
          await startWithPage(
            tester,
            backend,
            FakePageWeb()..loadTakes = const Duration(seconds: 2),
          );
          await openPageHeld(
            tester,
            KestrelPages.projects.id,
            const Duration(milliseconds: 600),
          );

          held.complete();
          final faces = await eachFrame(
            tester,
            const Duration(seconds: 1),
            () => inPage(find.byType(OnItsWayFace)).evaluate().length,
          );
          // Lets its load end, so that the test leaves no load waiting.
          await tester.pump(const Duration(seconds: 2));

          expect(faces.toSet(), {1});
        },
      );
    },
  );

  // A page's view loading its page is a wait like the others: its agent's
  // face in its middle once it has held 500 ms, and the page as the face
  // goes (L308; loading.md).
  group(
    "Given Design pages holding the decisions page, its view taking 2 s to load it,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend();
      });

      testWidgets(
        'when the page opens beside the chat and 600 ms pass, '
        "then Design pages' face stands over it, working, over \"Reading the page…\".",
        (tester) async {
          await startWithPage(
            tester,
            backend,
            FakePageWeb()..loadTakes = const Duration(seconds: 2),
          );

          await openPageHeld(
            tester,
            PagesPage.id,
            const Duration(milliseconds: 600),
          );

          final face = inPage(find.byType(OnItsWayFace));
          final shown = (
            says: find
                .descendant(of: face, matching: find.text('Reading the page…'))
                .evaluate()
                .length,
            whose: tester
                .widgetList<ChatAvatar>(
                  find.descendant(of: face, matching: find.byType(ChatAvatar)),
                )
                .map(
                  (avatar) =>
                      '${avatar.chat.name}${avatar.moving ?? false ? ', working' : ''}',
                )
                .join('; '),
          );
          // Lets its load end, so that the test leaves no load waiting.
          await tester.pump(const Duration(seconds: 2));

          expect(shown, (says: 1, whose: 'Design pages, working'));
        },
      );

      testWidgets('when the page opens beside the chat and its load ends, '
          'then no face stands over it.', (tester) async {
        await startWithPage(
          tester,
          backend,
          FakePageWeb()..loadTakes = const Duration(seconds: 2),
        );

        await openPageHeld(tester, PagesPage.id, const Duration(seconds: 2));
        await settle(tester);

        expect(inPage(find.byType(OnItsWayFace)), findsNothing);
      });
    },
  );

  testWidgets(
    'Given Design pages holding the decisions page, its view loading it in 300 ms, '
    'when the page opens beside the chat and 2 s pass, '
    'then no frame shows a face over it.',
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(),
        FakePageWeb()..loadTakes = const Duration(milliseconds: 300),
      );

      containerOf(
        tester,
      ).read(sidePanelProvider.notifier).openPage(PagesPage.id);
      final faces = await eachFrame(
        tester,
        const Duration(seconds: 2),
        () => inPage(find.byType(OnItsWayFace)).evaluate().length,
      );

      expect(faces.toSet(), {0});
    },
  );

  group(
    "Given Design pages holding the decisions page, and the server holding the page's own view,",
    () {
      late FakeBackend backend;

      setUp(() {
        final held = Completer<void>();
        addTearDown(() => held.isCompleted ? null : held.complete());
        backend = PagesPage.backend()..pageViewHeld = held.future;
      });

      testWidgets(
        'when the page opens beside the chat and 600 ms pass, '
        'then it stands as still bars where its lines will be, with no face over it (chat-open/p2 A).',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await openPageHeld(
            tester,
            PagesPage.id,
            const Duration(milliseconds: 600),
          );

          expect(
            (
              bars: inPage(find.byType(StillBars)).evaluate().length,
              face: find
                  .descendant(of: thePage, matching: find.byType(OnItsWayFace))
                  .evaluate()
                  .length,
            ),
            (bars: 1, face: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages holding the decisions page, which the server has no view of, '
    'when the page opens beside the chat, '
    "then it says it couldn't read the page, with Try again.",
    (tester) async {
      final backend = PagesPage.backend();
      backend.forgetPageView(PagesPage.id);
      await startWithPage(tester, backend, FakePageWeb());

      await openPageIn(tester);

      expect(
        (
          failed: inPage(find.text("Couldn't read the page")).evaluate().length,
          again: inPage(findTip('Try again')).evaluate().length,
        ),
        (failed: 1, again: 1),
      );
    },
  );

  group(
    "Given Design pages holding the decisions page, and the server holding the pages' rows and the page's own view,",
    () {
      late FakeBackend backend;

      setUp(() {
        final held = Completer<void>();
        addTearDown(() => held.isCompleted ? null : held.complete());
        backend = PagesPage.backend()
          ..pagesHeld = held.future
          ..pageViewHeld = held.future;
      });

      testWidgets(
        "when its card's Open page is clicked and 600 ms pass, "
        "then the page stands as still bars where its lines will be, its bar naming it from its row, its title's tip Design pages, with no face over it (chat-open/p2 A).",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await tester.tap(find.text('Open page'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));

          Finder inBar(String text) => find.descendant(
            of: find.byType(PageHeadTitle),
            matching: find.text(text),
          );
          expect(
            (
              title: inBar('Decisions page').evaluate().length,
              chat: find
                  .descendant(
                    of: find.byType(PageHeadTitle),
                    matching: findTip(
                      'In Design pages · design/decisions/index.html',
                    ),
                  )
                  .evaluate()
                  .length,
              bars: inPage(find.byType(StillBars)).evaluate().length,
              face: find
                  .descendant(of: thePage, matching: find.byType(OnItsWayFace))
                  .evaluate()
                  .length,
            ),
            (title: 1, chat: 1, bars: 1, face: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages holding the decisions page, which the server has no view of, '
    "when the page opens beside the chat, the server comes to have its view, and \"Couldn't read the page\" is clicked, "
    'then the page stands at v1, with no face over it.',
    (tester) async {
      final backend = PagesPage.backend();
      final view = backend.pageViewOf(PagesPage.id)!;
      backend.forgetPageView(PagesPage.id);
      await startWithPage(tester, backend, FakePageWeb());
      await openPageIn(tester);

      backend.tellPage(PagesPage.id, view);
      await deliver(tester);
      await tester.tap(inPage(find.text("Couldn't read the page")));
      await letPageSettle(tester);
      // Its face stays until the page has loaded into its view, then fades
      // out (L308).
      await settle(tester);

      expect(
        (
          version: inPageBar(find.text('v1')).evaluate().length,
          face: inPage(find.byType(OnItsWayFace)).evaluate().length,
        ),
        (version: 1, face: 0),
      );
    },
  );
}
