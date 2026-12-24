import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/linux_web_kit.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/widgets/tip.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart' show Projects;
import '../support/links.dart';
import '../support/linux_web_kit.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'decision_passing_test.dart' show answerWith, containerOf, p8A;
import 'pages_elsewhere_test.dart' show ubuntu;
import 'up_one_level_test.dart'
    show decisionsList, openP8FromItsCard, openThePageFromItsCard;
import 'waits_for_test.dart' show faceSays;

// Where a Linux has the app draw no pages, a page goes to your browser by
// your click on it, or on what names it, alone (A491; platform.md, *How people
// get it*): its card's button, its row, a link to it, a question of its. As
// the panel goes to one by itself, past what you answered, or stands it again
// as the window opens, the browser stays as it was, and the page's place
// offers to open it there.

/// The decisions page's version [version], as the app serves it.
String decisionsPageAt(int version) =>
    'http://page.test/p1/v$version/design/decisions/index.html';

/// The addresses [links] opened, in turn, each after a comma.
String openedIn(OpenedLinks links) =>
    [for (final (at, _) in links.opened) at].join(', ');

/// P9, on the decisions page, opened after P8, so that a chat passes on to it
/// from there.
final p9AfterP8 = PagesPage.p9.copyWith(
  openedAt: DateTime(2026, 11, 6, 14, 40),
);

/// Your note on the page's rule, as its line in the chat tells it.
final noteLine = PageLine(
  id: 'page-note',
  at: PagesPage.note.at,
  page: PagesPage.id,
  entry: PagesPage.note,
);

/// The app's WebKit whose sandbox is refused as [refused] says, tried already,
/// as the app has it tried while it starts.
Future<FakeLinuxWebKit> triedRefusing(PagesRefused refused) async {
  final webKit = FakeLinuxWebKit(refuses: refused);
  await webKit.tried();
  return webKit;
}

void main() {
  late OpenedLinks links;

  setUp(() => links = OpenedLinks());

  group(
    'Given an Ubuntu that refuses Ruddr a sandbox, P8 waiting on you in Design pages, and P9, opened after it, on its decisions page,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = KestrelPages.backend(
          lines: [DecisionsPage.p8Card, noteLine],
          p9: p9AfterP8,
        );
      });

      Future<void> start(WidgetTester tester) async {
        final webKit = await triedRefusing(ubuntu);
        await startWithPage(
          tester,
          backend,
          FakePageWeb(),
          overrides: [
            linuxWebKitProvider.overrideWithValue(webKit),
            links.override,
          ],
        );
      }

      testWidgets('when you answer P8 and the panel passes on to P9, '
          'then nothing opens in your browser.', (tester) async {
        await start(tester);
        await openP8FromItsCard(tester);

        await answerWith(tester, title: p8A, option: 'A');
        await letPageOpen(tester);

        expect(
          (
            shows: containerOf(tester).read(sidePanelProvider).pageShows,
            opened: openedIn(links),
          ),
          (shows: PageQuestionShows(PagesPage.p9.id), opened: ''),
        );
      });

      testWidgets('when you answer P8 and the panel passes on to P9, '
          "then the page's place offers to open it there.", (tester) async {
        await start(tester);
        await openP8FromItsCard(tester);

        await answerWith(tester, title: p8A, option: 'A');
        await letPageOpen(tester);

        expect(faceSays('Open in your browser'), findsOneWidget);
      });

      testWidgets('when you answer P8 and the panel passes on to P9, '
          'then the words in its place have no tip.', (tester) async {
        await start(tester);
        await openP8FromItsCard(tester);

        await answerWith(tester, title: p8A, option: 'A');
        await letPageOpen(tester);

        final words = faceSays('Open in your browser');
        expect(
          (
            words: words.evaluate().length,
            tips: find
                .ancestor(of: words, matching: find.byType(Tip))
                .evaluate()
                .length,
          ),
          (words: 1, tips: 0),
        );
      });

      testWidgets(
        'when you answer P8, the panel passes on to P9 and you click the words in its place, '
        "then its page opens in your browser once, and its place says so.",
        (tester) async {
          await start(tester);
          await openP8FromItsCard(tester);
          await answerWith(tester, title: p8A, option: 'A');
          await letPageOpen(tester);

          await tester.tap(faceSays('Open in your browser'));
          await letPageSettle(tester);

          expect(
            (
              opened: openedIn(links),
              says: faceSays('Opened in your browser').evaluate().length,
            ),
            (opened: decisionsPageAt(2), says: 1),
          );
        },
      );

      testWidgets(
        "when you answer P8, the panel passes on to P9 and you click its page's Open page, "
        'then the page opens in your browser once.',
        (tester) async {
          await start(tester);
          await openP8FromItsCard(tester);
          await answerWith(tester, title: p8A, option: 'A');
          await letPageOpen(tester);

          await openThePageFromItsCard(tester);

          expect(openedIn(links), decisionsPageAt(2));
        },
      );

      testWidgets("when P8 shows in the panel and its agent settles it, "
          'then nothing opens in your browser.', (tester) async {
        await start(tester);
        await openP8FromItsCard(tester);

        agentSettlesP8OnA(backend);
        await letPageOpen(tester);

        expect(openedIn(links), '');
      });

      testWidgets("when you click its page's Open page, "
          'then the page opens in your browser.', (tester) async {
        await start(tester);

        await openThePageFromItsCard(tester);

        expect(openedIn(links), decisionsPageAt(2));
      });

      testWidgets("when you click its page's row in the chat's Pages, "
          'then the page opens in your browser.', (tester) async {
        await start(tester);
        await openPages(tester);

        await tester.tap(
          find.descendant(
            of: pagesList,
            matching: find.textContaining('Decisions page · v2'),
          ),
        );
        await letPageOpen(tester);

        expect(openedIn(links), decisionsPageAt(2));
      });

      testWidgets(
        "when you click the page's name on your note's line in the chat, "
        'then the page opens in your browser.',
        (tester) async {
          await start(tester);

          await tester.tap(
            find.textContaining('Your note on', findRichText: true).last,
            kind: PointerDeviceKind.mouse,
          );
          await letPageOpen(tester);

          expect(openedIn(links), decisionsPageAt(2));
        },
      );

      testWidgets("when you click P9 in the chat's Decisions, "
          'then its page opens in your browser.', (tester) async {
        await start(tester);
        await goThrough(tester, PanelKind.decisions);

        await tester.tap(
          find.descendant(of: decisionsList, matching: find.text('P9')),
        );
        await letPageOpen(tester);

        expect(openedIn(links), decisionsPageAt(2));
      });

      testWidgets("when you click P9 in its project's Decisions, "
          'then its page opens in your browser.', (tester) async {
        await start(tester);
        await showProject(
          tester,
          Projects.kestrel.id,
          page: ProjectPage.decisions,
        );

        await tester.tap(
          find.descendant(
            of: find.byType(ProjectDecisions),
            matching: find.text('P9'),
          ),
        );
        await letPageOpen(tester);

        expect(openedIn(links), decisionsPageAt(2));
      });
    },
  );

  testWidgets(
    "Given an Ubuntu that refuses Ruddr a sandbox, P9 and P10 waiting on you on Design pages' page, open at P9 by your click, "
    'when you answer P9 and the panel passes on to P10, '
    'then the page opened in your browser once.',
    (tester) async {
      final webKit = await triedRefusing(ubuntu);
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p10, PagesPage.p9],
        ),
        FakePageWeb(),
        overrides: [
          linuxWebKitProvider.overrideWithValue(webKit),
          links.override,
        ],
      );
      openDecision(tester, PagesPage.p9.id);
      await letPageOpen(tester);

      await answerWith(
        tester,
        title: 'An overlay with its own instance',
        option: 'A',
      );
      await letPageOpen(tester);

      expect(
        (
          shows: containerOf(tester).read(sidePanelProvider).pageShows,
          opened: openedIn(links),
        ),
        (
          shows: PageQuestionShows(PagesPage.p10.id),
          opened: decisionsPageAt(2),
        ),
      );
    },
  );

  testWidgets(
    'Given an Ubuntu that refuses Ruddr a sandbox, '
    "when Reopen starts the window on Design pages, its page in the panel, "
    'then nothing opens in your browser, and its place offers to open it there.',
    (tester) async {
      final webKit = await triedRefusing(ubuntu);
      await startWithPage(
        tester,
        PagesPage.backend(view: PagesPage.v1),
        FakePageWeb(),
        overrides: [
          ...startedWith([
            '--chat=${PagesPage.chat.id.value}',
            '--panel=${PanelKind.pages.name}',
            '--page=${PagesPage.id.value}',
          ]),
          linuxWebKitProvider.overrideWithValue(webKit),
          links.override,
        ],
      );
      await letPageOpen(tester);

      expect(
        (
          opened: openedIn(links),
          offers: faceSays('Open in your browser').evaluate().length,
        ),
        (opened: '', offers: 1),
      );
    },
  );

  testWidgets(
    'Given an Ubuntu that refuses Ruddr a sandbox and has no browser, '
    "when you click its page's Open page, "
    "then the page's place still offers to open it there.",
    (tester) async {
      final webKit = await triedRefusing(ubuntu);
      await startWithPage(
        tester,
        KestrelPages.backend(),
        FakePageWeb(),
        overrides: [
          linuxWebKitProvider.overrideWithValue(webKit),
          OpenedLinks(opens: false).override,
        ],
      );

      await openThePageFromItsCard(tester);
      await letPageOpen(tester);

      expect(faceSays('Open in your browser'), findsOneWidget);
    },
  );

  testWidgets(
    'Given a Linux whose sandbox holds, P8 waiting on you in Design pages, and P9, opened after it, on its decisions page, '
    'when you answer P8 and the panel passes on to P9, '
    'then its page draws beside it, and nothing opens in your browser.',
    (tester) async {
      final web = FakePageWeb();
      await startWithPage(
        tester,
        KestrelPages.backend(lines: [DecisionsPage.p8Card], p9: p9AfterP8),
        web,
        overrides: [
          linuxWebKitProvider.overrideWithValue(FakeLinuxWebKit()),
          links.override,
        ],
      );
      await openP8FromItsCard(tester);

      await answerWith(tester, title: p8A, option: 'A');
      await letPageOpen(tester);

      expect(
        (
          shows: containerOf(tester).read(sidePanelProvider).pageShows,
          loaded: web.surfaces.last.loads.last.path,
          opened: openedIn(links),
        ),
        (
          shows: PageQuestionShows(PagesPage.p9.id),
          loaded: Uri.parse(decisionsPageAt(2)).path,
          opened: '',
        ),
      );
    },
  );
}
