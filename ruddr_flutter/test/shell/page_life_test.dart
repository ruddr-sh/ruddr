import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_life.dart' show AgentPageLife;
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/widgets/window_shots.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_pane_test.dart' show ruleClicked, sendNote;
import 'projects_rail_test.dart' show showView, viewLink;

// A page's view in the side panel has one life (pages.md, *One controller
// for each page view*; patches/c1, A145): a new version loads beside the
// one shown and takes its place once painted, where you are; a view kept
// while its chat is away keeps what the window drew of it, and goes with
// it; and a live page's view shows what the window drew of it as it went
// until it paints, as an agent's does.

/// The decisions page's v2, at its From the card state.
final v2AtTheCard = 'http://page.test/p1/v2/${PagesPage.file}#d-card';

/// Which of [web]'s views the window shows, in the order it made them, and
/// how many times it built each: 'v1 built once', or 'v2 built twice'.
String inSightOf(FakePageWeb web) => [
  for (final view in web.inSight)
    'v${web.surfaces.indexOf(view) + 1} built ${timesOf(view.mounts)}',
].join(', ');

/// How many times, in words.
String timesOf(int count) => switch (count) {
  1 => 'once',
  2 => 'twice',
  _ => '$count times',
};

/// Starts the app with the decisions page in Design pages' panel at its
/// From the card state, scrolled [down].
Future<FakeBackend> openAtTheCard(
  WidgetTester tester,
  FakePageWeb web, {
  required double down,
}) async {
  final backend = PagesPage.backend();
  await startWithPage(tester, backend, web);
  await openPageIn(tester);
  web.shown
    ..scrollBy(down)
    ..tell(const PageAt(address: '#d-card', name: 'From the card'));
  await letPageSettle(tester);
  return backend;
}

/// Where the window draws what it drew of a page as it went, against the
/// place it stands in, the page's, wherever that is in this frame: across
/// it, within a pixel of each of its edges, else at what share of its
/// width; or nothing of it.
String drawnOfThePage(WidgetTester tester) {
  final shown = find.byType(WindowShotView);
  if (shown.evaluate().isEmpty) return 'nothing of what it drew';
  final place = tester.getRect(shown);
  final drawnAt = MatrixUtils.transformRect(
    tester.renderObject<RenderBox>(shown).getTransformTo(null),
    tester.widget<WindowShotView>(shown).shot.rect,
  );
  final edges = [
    drawnAt.left - place.left,
    drawnAt.top - place.top,
    drawnAt.right - place.right,
    drawnAt.bottom - place.bottom,
  ];
  return edges.every((edge) => edge.abs() < 1)
      ? "across the page's place"
      : 'at ${(drawnAt.width / place.width).toStringAsFixed(2)} of its width';
}

/// What the window draws of [web]'s views, the first under the others:
/// `v2 under v1`, or `v2 under v1 fading` as v1 fades out over v2 (L260).
String viewsOf(WidgetTester tester, FakePageWeb web) => [
  for (final (view, opacity) in viewsDrawn(tester, web))
    opacity == 1 ? view : '$view fading',
].join(' under ');

/// [frames] with each run of the same one as one.
List<String> runsOf(List<String> frames) => [
  for (final (index, frame) in frames.indexed)
    if (index == 0 || frames[index - 1] != frame) frame,
];

void main() {
  readsSemantics();

  group(
    "Given the decisions page in Design pages' panel at its From the card state, 340 px down, its views loading in 300 ms,",
    () {
      late FakePageWeb web;

      setUp(() {
        web = FakePageWeb()..loadTakes = const Duration(milliseconds: 300);
      });

      testWidgets(
        'when v2 is published and half its load passes, '
        "then the window shows v1's view, built once, v2 loading in another beside it.",
        (tester) async {
          final backend = await openAtTheCard(tester, web, down: 340);
          final semantics = tester.ensureSemantics();

          backend.publishPage(PagesPage.id, PagesPage.v2);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 150));
          final shown = (
            shows: inSightOf(web),
            beside: [for (final view in web.surfaces.skip(1)) ...view.loads],
          );
          semantics.dispose();
          await letPageSettle(tester);

          expect(
            (shows: shown.shows, beside: shown.beside.join()),
            (shows: 'v1 built once', beside: v2AtTheCard),
          );
        },
      );

      testWidgets(
        'when v2 is published and loads, '
        "then each frame draws the page 340 px down, v2's view in v1's place in the end, built once.",
        (tester) async {
          final backend = await openAtTheCard(tester, web, down: 340);
          final semantics = tester.ensureSemantics();

          backend.publishPage(PagesPage.id, PagesPage.v2);
          final frames = await eachFrame(
            tester,
            const Duration(milliseconds: 600),
            () => [for (final view in web.inSight) view.drawnAt].join(' and '),
          );
          final shown = (
            shows: inSightOf(web),
            at: '${web.inSight.single.loads.last}',
          );
          semantics.dispose();

          expect(
            (
              frames: frames.toSet().join(', '),
              shows: shown.shows,
              at: shown.at,
              v1: web.surfaces.first.disposed ? 'let go' : 'kept',
            ),
            (
              frames: '340.0',
              shows: 'v2 built once',
              at: v2AtTheCard,
              v1: 'let go',
            ),
          );
        },
      );
    },
  );

  group(
    "Given the decisions page in Design pages' panel at its From the card state, 340 px down, and v2 published, its view loaded beside v1's and waiting to paint,",
    () {
      late FakePageWeb web;
      late FakeBackend backend;
      late FakePageSurface v1;
      late FakePageSurface v2;

      setUp(() {
        web = FakePageWeb();
      });

      Future<void> v2WaitsToPaint(WidgetTester tester) async {
        backend = await openAtTheCard(tester, web, down: 340);
        web.paintWaits = true;
        backend.publishPage(PagesPage.id, PagesPage.v2);
        // As soon as it waits: what the window draws of it waits a while.
        for (var frame = 0; frame < 20; frame++) {
          await tester.pump();
          if (web.surfaces.length == 2 && web.shown.waitsToPaint) break;
        }
        [v1, v2] = web.surfaces;
      }

      testWidgets('when v1 is scrolled 260 px further down before v2 paints, '
          "then v2's view takes v1's place 600 px down.", (tester) async {
        await v2WaitsToPaint(tester);
        final semantics = tester.ensureSemantics();

        v1.scrollBy(260);
        await tester.pump();
        v2.paint();
        await letPageSettle(tester);
        final shown = (shows: inSightOf(web), at: v2.drawnAt);
        semantics.dispose();

        expect(shown, (shows: 'v2 built once', at: 600.0));
      });

      testWidgets('when v1 is taken to its Try it state before v2 paints, '
          "then v2's view takes v1's place at its Try it state.", (
        tester,
      ) async {
        await v2WaitsToPaint(tester);

        await v1.go('#d-tryit');
        await tester.pump();
        v2.paint();
        await letPageSettle(tester);

        expect(
          (
            v1: v1.disposed ? 'let go' : 'kept',
            at: v2.wentTo.lastOrNull?.address ?? '#${v2.loads.last.fragment}',
          ),
          (v1: 'let go', at: '#d-tryit'),
        );
      });

      testWidgets('when v1 is loaded anew at its own start before v2 paints, '
          "then v2's view takes v1's place at its own start.", (tester) async {
        await v2WaitsToPaint(tester);

        await v1.load(v1.loads.last.removeFragment());
        await tester.pump();
        v2.paint();
        await letPageSettle(tester);

        expect(
          (
            v1: v1.disposed ? 'let go' : 'kept',
            loads: v2.loads.map((url) => url.fragment).join(', then '),
          ),
          (v1: 'let go', loads: 'd-card, then '),
        );
      });

      testWidgets('when Search opens, '
          "then v1's view and v2's are both suspended.", (tester) async {
        await v2WaitsToPaint(tester);

        openChat(tester, ChatState.search.id);
        await tester.pump();
        final paused = (v1: v1.paused, v2: v2.paused);
        v2.paint();
        await letPageSettle(tester);

        expect(paused, (v1: true, v2: true));
      });

      testWidgets(
        'when an element of v1 is clicked to note, v2 paints, and the note is sent, '
        "then the note is on v1's element, in v1.",
        (tester) async {
          await v2WaitsToPaint(tester);

          v1.tell(ruleClicked());
          await tester.pump();
          v2.paint();
          await letPageSettle(tester);
          await sendNote(tester, 'Say what the card holds.');

          final (_, note) = backend.pageNotes.single;
          expect(
            (version: note.version, on: note.text, at: note.address),
            (version: 1, on: PagesPage.ruleText, at: '#d-card'),
          );
        },
      );

      testWidgets('when Note is turned on before v2 paints, '
          "then v2's view takes v1's place with Note on.", (tester) async {
        await v2WaitsToPaint(tester);

        await tester.tap(noteButton);
        await tester.pump();
        v2.paint();
        await letPageSettle(tester);

        expect(
          (v1: v1.disposed ? 'let go' : 'kept', noting: v2.notings.last),
          (v1: 'let go', noting: true),
        );
      });

      testWidgets(
        'when Threads opens before v2 paints, '
        "then v2's view takes v1's place with its own scrollbar hidden, the margin's alone showing.",
        (tester) async {
          await v2WaitsToPaint(tester);

          await tester.tap(threadsButton);
          await tester.pump();
          v2.paint();
          await letPageSettle(tester);

          expect(
            (
              v1: v1.disposed ? 'let go' : 'kept',
              ownBar: v2.ownBars.lastOrNull,
            ),
            (v1: 'let go', ownBar: false),
          );
        },
      );
    },
  );

  group(
    "Given the decisions page in Cadernos' panel, 1200 px down, then in the panels of Search, Observações, Retry fix, Design pages, Home and Contagens, its views painting a while after they show again, as WebView2 does, and Triage open,",
    () {
      late FakePageWeb web;

      setUp(() {
        web = FakePageWeb()..paintsLate = true;
      });

      Future<void> leave(WidgetTester tester) async {
        await startWithPage(tester, PagesPage.backend(), web);
        await showChat(tester, ChatState.cadernos.id);
        await openPageIn(tester);
        web.shown.scrollBy(1200);
        await letPageSettle(tester);
        for (final chat in [
          ChatState.search,
          ChatState.observacoes,
          ChatState.retryFix,
          ChatState.designPages,
          ChatState.home,
          ChatState.contagens,
        ]) {
          await showChat(tester, chat.id);
          await openPageIn(tester);
        }
        await showChat(tester, ChatState.triage.id);
        await letPageSettle(tester);
      }

      testWidgets(
        'when Contagens opens again, '
        'then its first frame draws what the window drew of the page as it went.',
        (tester) async {
          await leave(tester);

          openChat(tester, ChatState.contagens.id);
          await tester.pump();
          final drawn = find.byType(WindowShotView).evaluate().length;
          web.shown.paint();
          await letPageSettle(tester);

          expect(drawn, 1);
        },
      );

      testWidgets(
        'when Contagens opens again and its view paints, '
        "then what the window drew of the page goes, the page's pane not built again for it.",
        (tester) async {
          await leave(tester);
          openChat(tester, ChatState.contagens.id);
          await letPageSettle(tester);

          final rebuilt = <Widget>[];
          debugOnRebuildDirtyWidget = (element, _) =>
              rebuilt.add(element.widget);
          web.shown.paint();
          await letPageSettle(tester);
          debugOnRebuildDirtyWidget = null;

          expect(
            (
              drawn: find.byType(WindowShotView).evaluate().length,
              panes: rebuilt.whereType<PagePane>().length,
            ),
            (drawn: 0, panes: 0),
          );
        },
      );

      testWidgets(
        'when Cadernos opens again, '
        'then its first frame draws nothing the window drew of the page, which went with its view.',
        (tester) async {
          await leave(tester);

          openChat(tester, ChatState.cadernos.id);
          await tester.pump();
          final drawn = find.byType(WindowShotView).evaluate().length;
          await letPageSettle(tester);

          expect(
            (
              drawn: drawn,
              view: web.surfaces.first.disposed ? 'let go' : 'kept',
            ),
            (drawn: 0, view: 'let go'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the decisions page opened in the panels of Cadernos, Search, Observações, Retry fix, Design pages and Home, whose views are kept, and in Contagens', which shows it, "
    'when you leave Contagens for Triage, '
    'then the page is served to the last six views alone, and no more to the one that went (A740, A811).',
    (tester) async {
      final web = FakePageWeb();
      await startWithPage(tester, PagesPage.backend(), web);
      for (final chat in [
        ChatState.cadernos,
        ChatState.search,
        ChatState.observacoes,
        ChatState.retryFix,
        ChatState.designPages,
        ChatState.home,
        ChatState.contagens,
      ]) {
        await showChat(tester, chat.id);
        await openPageIn(tester);
      }
      final before = web.openPages.length;

      await showChat(tester, ChatState.triage.id);
      await letPageSettle(tester);

      expect(
        (before: before, after: web.openPages.length),
        (before: 7, after: 6),
      );
    },
  );

  group(
    "Given the artifact's web page in Design pages' panel, its view painting a while after it shows again, as WebView2 does, "
    'and Search open,',
    () {
      late FakePageWeb web;

      setUp(() {
        web = siteWeb()..sitePaintsLate = true;
      });

      Future<void> leave(WidgetTester tester) async {
        await startWithPage(
          tester,
          artifactBackend(),
          web,
          overrides: [OpenedLinks().override],
        );
        await tester.tap(artifactLine);
        await letPageSettle(tester);
        await showChat(tester, ChatState.search.id);
        await settle(tester);
      }

      /// What the window draws in the web page's place now.
      String drawn() {
        if (find.byType(WindowShotView).evaluate().isNotEmpty) {
          return 'what the window drew';
        }
        final view = inWebPage(find.byType(Image));
        return web.shownSite.draws && view.evaluate().isNotEmpty
            ? 'its view'
            : 'nothing';
      }

      testWidgets(
        'when Design pages opens again, '
        'then each frame until its view paints draws what the window drew of the web page as it went.',
        (tester) async {
          await leave(tester);

          openChat(tester, PagesPage.chat.id);
          await tester.pump();
          final frames = [
            drawn(),
            ...await eachFrame(
              tester,
              const Duration(milliseconds: 100),
              drawn,
            ),
          ];
          web.shownSite.paint();
          await letPageSettle(tester);

          expect(frames.toSet().join(', '), 'what the window drew');
        },
      );

      testWidgets(
        'when Design pages opens again and its view paints, '
        'then its view draws the web page, what the window drew of it gone.',
        (tester) async {
          await leave(tester);

          openChat(tester, PagesPage.chat.id);
          await tester.pump();
          web.shownSite.paint();
          await tester.pump();
          await tester.pump();

          expect(drawn(), 'its view');
        },
      );
    },
  );

  testWidgets(
    "Given the artifact's web page in Design pages' panel, its view painting a while after it shows again, as WebView2 does, and Projects shown, "
    'when you click Chats, '
    'then each frame until its view paints draws what the window drew of the web page as it went (A812).',
    (tester) async {
      final web = siteWeb()..sitePaintsLate = true;
      await startWithPage(
        tester,
        artifactBackend(),
        web,
        overrides: [OpenedLinks().override],
      );
      await tester.tap(artifactLine);
      await letPageSettle(tester);
      await showView(tester, 'Projects');
      await letPageSettle(tester);
      int drawn() => find.byType(WindowShotView).evaluate().length;

      await tester.tap(viewLink('Chats'));
      await tester.pump();
      final frames = [
        drawn(),
        ...await eachFrame(tester, const Duration(milliseconds: 100), drawn),
      ];
      web.shownSite.paint();
      await letPageSettle(tester);

      expect(
        (until: frames.toSet().join(', '), after: drawn()),
        (until: '1', after: 0),
      );
    },
  );

  group(
    "Given the decisions page in Cadernos' panel, in a desktop window, under the app's zoom, its view painting a while after it shows again, as WebView2 does, "
    'and Triage open,',
    () {
      late FakePageWeb web;

      setUp(() {
        web = FakePageWeb()..paintsLate = true;
      });

      testWidgets(
        'when Cadernos opens again, '
        "then each frame until its view paints draws what the window drew of the page across the page's place, within a pixel of each of its edges.",
        (tester) async {
          await startWithPage(
            tester,
            PagesPage.backend(),
            web,
            frame: FakeFrame(),
          );
          await showChat(tester, ChatState.cadernos.id);
          await openPageIn(tester);
          await showChat(tester, ChatState.triage.id);
          await letPageSettle(tester);
          String drawn() => drawnOfThePage(tester);

          openChat(tester, ChatState.cadernos.id);
          await tester.pump();
          final frames = [
            drawn(),
            ...await eachFrame(
              tester,
              const Duration(milliseconds: 100),
              drawn,
            ),
          ];
          web.shown.paint();
          await letPageSettle(tester);

          expect(frames.toSet().join(', '), "across the page's place");
        },
      );
    },
  );

  group("Given the decisions page in Cadernos' panel, 1200 px down, its views loading in 300 ms and standing as they left until they paint, as WebView2's do on Windows, "
      'and Triage open,', () {
    late FakePageWeb web;
    late FakeBackend backend;

    setUp(() {
      web = FakePageWeb()
        ..paintsLate = true
        ..standsAsLeft = true
        ..loadTakes = const Duration(milliseconds: 300);
      backend = PagesPage.backend();
    });

    Future<void> leave(WidgetTester tester) async {
      await startWithPage(tester, backend, web);
      await showChat(tester, ChatState.cadernos.id);
      await openPageIn(tester);
      web.shown.scrollBy(1200);
      await showChat(tester, ChatState.triage.id);
      await letPageSettle(tester);
    }

    /// The page's views in the window, one over the other, and what the window
    /// drew of it, if that stands over them, however far its chat has faded in.
    String drawn(WidgetTester tester) => [
      for (final (view, _) in viewsDrawn(tester, web)) view,
      for (final _ in find.byType(WindowShotView).evaluate()) 'a picture',
    ].join(' under ');

    testWidgets(
      'when Cadernos opens again, '
      'then each frame, its first and the one its view paints in included, draws that view alone, nothing over it (A812).',
      (tester) async {
        await leave(tester);

        openChat(tester, ChatState.cadernos.id);
        await tester.pump();
        final frames = [
          drawn(tester),
          ...await eachFrame(
            tester,
            const Duration(milliseconds: 100),
            () => drawn(tester),
          ),
        ];
        web.shown.paint();
        await tester.pump();
        frames.add(drawn(tester));
        await letPageSettle(tester);

        expect(runsOf(frames), ['v1']);
      },
    );

    testWidgets(
      'when v2 is published and Cadernos opens again, '
      "then it draws v1's view from its first frame until v2's, loaded under it, has taken its place, no frame without the page (A812).",
      (tester) async {
        await leave(tester);
        backend.publishPage(PagesPage.id, PagesPage.v2);
        await letPageSettle(tester);

        openChat(tester, ChatState.cadernos.id);
        await tester.pump();
        final frames = [
          drawn(tester),
          ...await eachFrame(
            tester,
            const Duration(milliseconds: 700),
            () => drawn(tester),
          ),
        ];
        await letPageSettle(tester);

        expect(
          (
            first: frames.first.split(' under ').last,
            without: frames.where((frame) => frame.isEmpty).length,
            last: frames.last,
          ),
          (first: 'v1', without: 0, last: 'v2'),
        );
      },
    );
  });

  testWidgets(
    "Given the artifact's web page open from Design pages on the phone, its view painting a while after it shows again, as WebView2 does, and Search open over it, "
    'when Design pages opens again, '
    'then each frame until its view paints draws what the window drew of the web page as it went (A521).',
    (tester) async {
      final web = siteWeb()..sitePaintsLate = true;
      await startPhoneWithPage(
        tester,
        artifactBackend(),
        web,
        overrides: [OpenedLinks().override],
      );
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(artifactLine);
      await letPageSettle(tester);
      await showChat(tester, ChatState.search.id);
      await letPageSettle(tester);
      int drawn() => find.byType(WindowShotView).evaluate().length;

      openChat(tester, PagesPage.chat.id);
      await tester.pump();
      final frames = [
        drawn(),
        ...await eachFrame(tester, const Duration(milliseconds: 100), drawn),
      ];
      web.shownSite.paint();
      await letPageSettle(tester);

      expect(
        (until: frames.toSet().join(', '), after: drawn()),
        (until: '1', after: 0),
      );
    },
  );

  group(
    "Given the decisions page open from Cadernos on the phone, under the phone's zoom, its view painting a while after it shows again, as WebView2 does, "
    'and Triage open,',
    () {
      late FakePageWeb web;

      setUp(() {
        web = FakePageWeb()..paintsLate = true;
      });

      testWidgets(
        'when Cadernos opens again, '
        "then each frame until its view paints draws what the window drew of the page across the page's place, within a pixel of each of its edges.",
        (tester) async {
          await startPhoneWithPage(tester, PagesPage.backend(), web);
          await showChat(tester, ChatState.cadernos.id);
          await openPageIn(tester);
          await showChat(tester, ChatState.triage.id);
          await letPageSettle(tester);
          String drawn() => drawnOfThePage(tester);

          openChat(tester, ChatState.cadernos.id);
          await tester.pump();
          final frames = [
            drawn(),
            ...await eachFrame(
              tester,
              const Duration(milliseconds: 100),
              drawn,
            ),
          ];
          web.shown.paint();
          await letPageSettle(tester);

          expect(frames.toSet().join(', '), "across the page's place");
        },
      );
    },
  );

  testWidgets(
    "Given the decisions page in Design pages' panel at its From the card state, 340 px down, its views loading in 300 ms, "
    'when v2 is published and loads while you look, '
    "then v1's view goes in the frame v2's takes its place, with no fade.",
    (tester) async {
      final web = FakePageWeb()..loadTakes = const Duration(milliseconds: 300);
      final backend = await openAtTheCard(tester, web, down: 340);

      backend.publishPage(PagesPage.id, PagesPage.v2);
      await tester.pump();
      final frames = await eachFrame(
        tester,
        const Duration(milliseconds: 700),
        () => viewsOf(tester, web),
      );

      expect(runsOf(frames), ['v2 under v1', 'v2']);
    },
  );

  group(
    "Given a file's page whose views load in 300 ms, something beside it that follows where your note is, on its line 3,",
    () {
      const layer = PageLayer(
        notes: [LayerNote.onLines('n1', (first: 3, last: 3))],
        follows: true,
      );
      late FakePageWeb web;

      setUp(
        () => web = FakePageWeb()
          ..loadTakes = const Duration(milliseconds: 300)
          ..linePlaces[(first: 3, last: 3)] = const Rect.fromLTWH(
            0,
            96,
            700,
            23,
          ),
      );

      /// The page's life, a paragraph more over the note in v2, on lines 3 and
      /// 4: made in the test, whose clock its streams go by.
      AgentPageLife lifeOf(FakePageWeb web) {
        final life = AgentPageLife.at(
          web,
          web.pageRoot(PagesPage.id),
          onLines: true,
          stands: (lines, _) => (first: lines.first + 2, last: lines.last + 2),
        );
        addTearDown(life.dispose);
        return life;
      }

      /// What [life] tells from now on, in turn: each version as it shows, and
      /// where the note is.
      List<String> heardOf(AgentPageLife life) {
        final heard = <String>[];
        final hears = life.events.listen((event) {
          if (event case PagePlaces(:final notes)) {
            heard.add('n1 at ${notes['n1']?.top}');
          }
        });
        addTearDown(hears.cancel);
        var shown = life.shown;
        life.addListener(() {
          if (life.shown == shown) return;
          shown = life.shown;
          heard.add('v$shown shows');
        });
        return heard;
      }

      testWidgets('when it loads, '
          'then it tells where the note is before it shows (A742).', (
        tester,
      ) async {
        final life = lifeOf(web);
        final heard = heardOf(life);

        life
          ..opensWith(layer)
          ..show((version: 1, file: 'threads.md.html'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();

        expect(heard, ['n1 at 96.0', 'v1 shows']);
      });

      testWidgets('when v2 comes with a paragraph over the note, '
          'then the app hears where the note is in v2 as v2 shows (A742).', (
        tester,
      ) async {
        final life = lifeOf(web)..show((version: 1, file: 'threads.md.html'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        await life.layer(layer);
        web.linePlaces
          ..clear()
          ..[(first: 5, last: 5)] = const Rect.fromLTWH(0, 154, 700, 23);
        await tester.pump();
        final heard = heardOf(life);

        life.show((version: 2, file: 'threads.md.html'));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();

        expect(heard, ['v2 shows', 'n1 at 154.0']);
      });

      testWidgets(
        "when v2 shows and its pane, away as it came, puts the layer v2 took already, "
        'then the pane hears where the note is, and v2 is asked no more than once (A742).',
        (tester) async {
          final life = lifeOf(web)..show((version: 1, file: 'threads.md.html'));
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump();
          await life.layer(layer);
          web.linePlaces
            ..clear()
            ..[(first: 5, last: 5)] = const Rect.fromLTWH(0, 154, 700, 23);
          life.show((version: 2, file: 'threads.md.html'));
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump();
          final heard = heardOf(life);

          await life.layer(
            const PageLayer(
              notes: [LayerNote.onLines('n1', (first: 5, last: 5))],
              follows: true,
            ),
          );
          await tester.pump();

          expect(heard, ['n1 at 154.0']);
          expect(web.shown.layers, hasLength(1));
        },
      );
    },
  );

  group(
    "Given the decisions page in Cadernos' panel, its views loading in 300 ms, and Triage open,",
    () {
      late FakePageWeb web;
      late FakeBackend backend;

      setUp(() {
        web = FakePageWeb()..loadTakes = const Duration(milliseconds: 300);
        backend = PagesPage.backend();
      });

      testWidgets(
        'when v2 is published while Triage is open, and Cadernos opens again, '
        "then v1's view, faded in with its chat, fades out over v2's once v2's has painted, and is let go once the fade ends (A811).",
        (tester) async {
          await startWithPage(tester, backend, web);
          await showChat(tester, ChatState.cadernos.id);
          await openPageIn(tester);
          await showChat(tester, ChatState.triage.id);
          await letPageSettle(tester);

          backend.publishPage(PagesPage.id, PagesPage.v2);
          await tester.pump();
          openChat(tester, ChatState.cadernos.id);
          await tester.pump();
          final frames = await eachFrame(
            tester,
            const Duration(milliseconds: 900),
            () => viewsOf(tester, web),
          );

          expect(
            (
              frames: runsOf(frames).join(', then '),
              v1: web.surfaces.first.disposed ? 'let go' : 'kept',
            ),
            (
              frames:
                  'v2 fading under v1 fading, then v2 under v1, then v2 under v1 fading, then v2',
              v1: 'let go',
            ),
          );
        },
      );
    },
  );
}
