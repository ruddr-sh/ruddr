import 'package:flutter/rendering.dart' show MatrixUtils, RenderParagraph;
import 'package:flutter/widgets.dart'
    show Rect, RichText, SizedBox, TextSelection;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart' show ProviderScope;
import 'package:ruddr_flutter/src/app.dart' show RuddrApp;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/linux_web_kit.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show LivePageRow;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart' show FakeFrame, showChat, showProject;
import '../support/files_fixtures.dart';
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart' show Projects;
import '../support/images.dart' show fakeClipboard;
import '../support/links.dart';
import '../support/linux_web_kit.dart';
import '../support/motion.dart' show opacityOf;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/read_page.dart';
import '../support/side_lines.dart' show dragMouse, panelLineOf;
import '../support/type_in_page.dart' show typeInRead;
import '../support/webview.dart';
import 'files_markdown_test.dart' show filesBackend, paragraph, threadsDoc;
import 'head_beside_page_test.dart' show clickPageTitle;
import 'waits_for_test.dart' show faceSays;

// A page on a Linux that has the app draw none (A485; platform.md, *How people
// get it*): it opens in your browser as you click it, once, and its place in
// the panel says why, with what has it draw here; once you ran that, the page
// draws there as the window comes back to the front.

/// What Ubuntu 24.04 has the app say as it comes.
const ubuntu = PagesNotAllowed(
  system: 'Ubuntu',
  command: 'sudo sh ~/.local/share/ruddr-app/allow-pages.sh',
);

/// The decisions page's address, as the app serves it.
final decisionsPage = Uri.parse(
  'http://page.test/p1/v1/design/decisions/index.html',
);
final site = Uri.parse('https://example.com/');
final otherSite = Uri.parse('https://example.org/');

/// The lines [command] stands on in its place, a box each.
List<Rect> linesOfCommand(WidgetTester tester, String command) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: faceSays(command), matching: find.byType(RichText)),
  );
  return [
    for (final box in paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: command.length),
    ))
      MatrixUtils.transformRect(paragraph.getTransformTo(null), box.toRect()),
  ];
}

void main() {
  late OpenedLinks links;

  setUp(() {
    links = OpenedLinks();
  });

  group('Given an Ubuntu that refuses Ruddr a sandbox, '
      "and Design pages' chat open,", () {
    late FakeLinuxWebKit webKit;

    setUp(() {
      webKit = FakeLinuxWebKit(refuses: ubuntu);
    });

    Future<void> start(WidgetTester tester) => startWithPage(
      tester,
      PagesPage.backend(view: PagesPage.v1),
      FakePageWeb(),
      frame: FakeFrame(),
      overrides: [
        linuxWebKitProvider.overrideWithValue(webKit),
        links.override,
      ],
    );

    testWidgets('when you open its page, '
        'then the page opens in your browser, once.', (tester) async {
      await start(tester);

      await openPageIn(tester);

      expect(links.opened, [(decisionsPage, LaunchMode.externalApplication)]);
    });

    testWidgets('when you open its page, '
        'then its place says where it went, why, '
        'and the command that has it draw here.', (tester) async {
      await start(tester);

      await openPageIn(tester);

      expect(
        [
          for (final words in [
            'Opened in your browser',
            "Ubuntu doesn't let Ruddr draw pages yet. "
                'Run this once in a terminal:',
            'sudo sh ~/.local/share/ruddr-app/allow-pages.sh',
          ])
            faceSays(words).evaluate().length,
        ],
        [1, 1, 1],
      );
    });

    testWidgets('when you open its page, '
        'then the command stands whole on one line, inside the panel.', (
      tester,
    ) async {
      await start(tester);

      await openPageIn(tester);

      final panel = tester.getRect(find.byType(SidePanelView));
      final lines = linesOfCommand(
        tester,
        'sudo sh ~/.local/share/ruddr-app/allow-pages.sh',
      );
      expect(
        [for (final line in lines) panel.expandToInclude(line) == panel],
        [true],
      );
    });

    testWidgets('when you open its page and drag the panel to its narrowest, '
        'then the command stands whole on two lines, inside the panel.', (
      tester,
    ) async {
      await start(tester);

      await openPageIn(tester);
      await dragMouse(tester, panelLineOf(tester), 200);
      await letPageSettle(tester);

      final panel = tester.getRect(find.byType(SidePanelView));
      final lines = linesOfCommand(
        tester,
        'sudo sh ~/.local/share/ruddr-app/allow-pages.sh',
      );
      expect(
        tester.getSize(find.byType(SidePanelView)).width,
        moreOrLessEquals(SideWidths.panelLeast),
      );
      expect(
        [for (final line in lines) panel.expandToInclude(line) == panel],
        [true, true],
      );
    });

    testWidgets('when you open its page, go to another chat and come back, '
        'then the page opened in your browser once.', (tester) async {
      await start(tester);

      await openPageIn(tester);
      await showChat(tester, DecisionsPage.brief.id);
      await showChat(tester, PagesPage.chat.id);
      await letPageSettle(tester);

      expect(links.opened, hasLength(1));
    });

    testWidgets('when you open its page and click the words in its place, '
        'then the page opens in your browser again.', (tester) async {
      await start(tester);

      await openPageIn(tester);
      await tester.tap(faceSays('Opened in your browser'));
      await letPageSettle(tester);

      expect(links.opened, [
        (decisionsPage, LaunchMode.externalApplication),
        (decisionsPage, LaunchMode.externalApplication),
      ]);
    });

    testWidgets('when you open its page and click Copy beside the command, '
        'then the clipboard holds the command.', (tester) async {
      final clipboard = fakeClipboard(tester);
      await start(tester);

      await openPageIn(tester);
      await tester.tap(faceSays('Copy'));
      await tester.pump();

      expect(clipboard.text, 'sudo sh ~/.local/share/ruddr-app/allow-pages.sh');
    });

    testWidgets('when you open a site, '
        'then the site opens in your browser, once.', (tester) async {
      await start(tester);

      await openLink(tester, site);

      expect(links.opened, [(site, LaunchMode.externalApplication)]);
    });

    testWidgets('when you open a site, '
        "then its place says that it's in your browser.", (tester) async {
      await start(tester);

      await openLink(tester, site);

      expect(faceSays('Opened in your browser'), findsOneWidget);
    });

    testWidgets("when you open two sites and click the first's tab, "
        'then the first opens in your browser again.', (tester) async {
      await start(tester);

      await openLink(tester, site);
      await openLink(tester, otherSite);
      await tester.tap(inLiveHead(find.text('example.com')));
      await letPageSettle(tester);

      expect([for (final (at, _) in links.opened) at], [site, otherSite, site]);
    });

    testWidgets('when you open a site and click its tab, on screen already, '
        'then the site opened in your browser once.', (tester) async {
      await start(tester);

      await openLink(tester, site);
      await tester.tap(inLiveHead(find.text('example.com')));
      await letPageSettle(tester);

      expect([for (final (at, _) in links.opened) at], [site]);
    });

    testWidgets(
      "when you open its page, then a site, and click the page's title, "
      'then the page opens in your browser again.',
      (tester) async {
        await start(tester);

        await openPageIn(tester);
        await openLink(tester, site);
        await clickPageTitle(tester);

        expect(
          [for (final (at, _) in links.opened) at],
          [decisionsPage, site, decisionsPage],
        );
      },
    );

    testWidgets(
      "when you open its page in its project's Pages and go back to its card by its title, "
      'then the page opened in your browser once.',
      (tester) async {
        await start(tester);
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.pages);

        await openPageIn(tester);
        await clickPageTitle(tester);

        expect([for (final (at, _) in links.opened) at], [decisionsPage]);
      },
    );
  });

  testWidgets(
    'Given an Ubuntu that refuses Ruddr a sandbox, and a site the last window kept in Design pages, '
    "when you click it in the chat's Pages, "
    'then the site opens in your browser, once.',
    (tester) async {
      final kept = KeptLivePages();
      final webKit = FakeLinuxWebKit(refuses: ubuntu);
      Future<void> startWindow(OpenedLinks links, List<Override> keeps) =>
          startWithPage(
            tester,
            PagesPage.backend(view: PagesPage.v1),
            FakePageWeb(),
            overrides: [
              linuxWebKitProvider.overrideWithValue(webKit),
              links.override,
              ...keeps,
            ],
          );
      await startWindow(OpenedLinks(), kept.keeps);
      await openLink(tester, site);
      await tester.pumpWidget(const SizedBox());
      await startWindow(links, kept.startsWith);
      ProviderScope.containerOf(
        tester.element(find.byType(RuddrApp)),
      ).read(sidePanelProvider.notifier).listPages(PagesPage.chat.id);
      await letPageOpen(tester);

      await tester.tap(find.byType(LivePageRow));
      await letPageSettle(tester);

      expect(links.opened, [(site, LaunchMode.externalApplication)]);
    },
  );

  group('Given an Ubuntu that refuses Ruddr a sandbox, '
      "and Design pages' page, of which you saw no version yet,", () {
    late FakeBackend backend;
    late ServedPageWeb web;

    setUp(() => backend = PagesPage.backend(view: PagesPage.v1));

    Future<void> start(WidgetTester tester, OpenedLinks links) async {
      WebKitChannels().answer(tester);
      // Made in the test's own zone, whose frames wait for what it starts;
      // its pages are the app's own, which it draws none of.
      final webKit = FakeLinuxWebKit(refuses: ubuntu);
      web = ServedPageWeb(backend, windows: false, linux: webKit);
      addTearDown(web.dispose);
      await startWithPage(
        tester,
        backend,
        web,
        overrides: [
          linuxWebKitProvider.overrideWithValue(webKit),
          links.override,
        ],
      );
    }

    testWidgets('when you open it, '
        'then its version is seen.', (tester) async {
      await start(tester, links);

      await openPageIn(tester);

      expect(backend.pagesSeen, [(PagesPage.id, 1)]);
    });

    testWidgets('when you open it, '
        'then the server is told it held up to your note n1 (S830).', (
      tester,
    ) async {
      await start(tester, links);

      await openPageIn(tester);

      expect(backend.readsUpTo, contains((PagesPage.id, 1)));
    });

    testWidgets('when you open it and no browser takes it, '
        "then its version isn't seen.", (tester) async {
      await start(tester, OpenedLinks(opens: false));

      await openPageIn(tester);

      expect(backend.pagesSeen, isEmpty);
    });

    testWidgets('when you open it and a second version comes, '
        'then the first alone is seen.', (tester) async {
      await start(tester, links);

      await openPageIn(tester);
      backend.publishPage(PagesPage.id, PagesPage.v2);
      await letPageSettle(tester);

      expect(backend.pagesSeen, [(PagesPage.id, 1)]);
    });

    testWidgets(
      'when you open it, a second version comes and you click the words in its place, '
      'then the second is seen.',
      (tester) async {
        await start(tester, links);

        await openPageIn(tester);
        backend.publishPage(PagesPage.id, PagesPage.v2);
        await letPageSettle(tester);
        await tester.tap(faceSays('Opened in your browser'));
        await letPageSettle(tester);

        expect(backend.pagesSeen, [(PagesPage.id, 1), (PagesPage.id, 2)]);
      },
    );

    testWidgets(
      'when you open it, a second version comes and you click the words in its place, '
      'then your browser has both at one port, which is served still (A740).',
      (tester) async {
        await start(tester, links);

        await openPageIn(tester);
        backend.publishPage(PagesPage.id, PagesPage.v2);
        await letPageSettle(tester);
        await tester.tap(faceSays('Opened in your browser'));
        await letPageSettle(tester);

        final ports = {for (final (url, _) in links.opened) url.port};
        expect(
          (
            opened: links.opened.length,
            at: ports.length,
            still: web.ports.containsAll(ports),
          ),
          (opened: 2, at: 1, still: true),
        );
      },
    );
  });

  group(
    "Given Design pages' page opened in your browser as Ubuntu refuses Ruddr a sandbox,",
    () {
      late FakeLinuxWebKit webKit;
      late WebKitChannels channels;
      late FakeFrame frame;

      setUp(() {
        channels = WebKitChannels();
        frame = FakeFrame();
      });

      Future<void> open(WidgetTester tester) async {
        channels.answer(tester);
        // Made in the test's own zone, whose frames wait for what it starts.
        webKit = FakeLinuxWebKit(refuses: ubuntu);
        final backend = PagesPage.backend(view: PagesPage.v1);
        final web = ServedPageWeb(backend, windows: false, linux: webKit);
        addTearDown(web.dispose);
        await startWithPage(
          tester,
          backend,
          web,
          frame: frame,
          overrides: [
            linuxWebKitProvider.overrideWithValue(webKit),
            links.override,
          ],
        );
        await openPageIn(tester);
        frame.focused.value = false;
        await tester.pump();
      }

      testWidgets('when the window comes to the front with nothing changed, '
          'then no web view is made.', (tester) async {
        await open(tester);

        frame.focused.value = true;
        await letPageSettle(tester);

        expect(channels.made, isEmpty);
      });

      testWidgets(
        'when you allow the sandbox and the window comes to the front, '
        'then the page draws in its place.',
        (tester) async {
          await open(tester);

          webKit.refuses = null;
          frame.focused.value = true;
          await letPageSettle(tester);

          expect(
            (
              channels.made.length,
              faceSays('Opened in your browser').evaluate().length,
            ),
            (1, 0),
          );
        },
      );

      testWidgets(
        'when you allow the sandbox and the window comes to the front, '
        'then its words fade out over the page.',
        (tester) async {
          await open(tester);

          webKit.refuses = null;
          frame.focused.value = true;
          await tester.pump();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));

          expect(
            opacityOf(tester, faceSays('Opened in your browser')),
            allOf(greaterThan(0), lessThan(1)),
          );
        },
      );

      testWidgets(
        'when you allow the sandbox and the window comes to the front, '
        'then the page opens in your browser no second time.',
        (tester) async {
          await open(tester);

          webKit.refuses = null;
          frame.focused.value = true;
          await letPageSettle(tester);

          expect(links.opened, hasLength(1));
        },
      );
    },
  );

  testWidgets('Given a Linux whose sandbox holds, '
      "when you open Design pages' page, "
      'then nothing opens in your browser.', (tester) async {
    await startWithPage(
      tester,
      PagesPage.backend(view: PagesPage.v1),
      FakePageWeb(),
      overrides: [
        linuxWebKitProvider.overrideWithValue(FakeLinuxWebKit()),
        links.override,
      ],
    );

    await openPageIn(tester);

    expect(links.opened, isEmpty);
  });

  testWidgets('Given an Ubuntu that refuses Ruddr a sandbox, '
      "when you open Design pages' page, a Markdown one, "
      'then the app draws it, and nothing opens in your browser.', (
    tester,
  ) async {
    await startWithPage(
      tester,
      MarkdownPage.backend(),
      FakePageWeb(),
      overrides: [
        linuxWebKitProvider.overrideWithValue(
          FakeLinuxWebKit(refuses: ubuntu)..tried().ignore(),
        ),
        links.override,
      ],
    );

    await openPageIn(tester);

    expect(
      readBlock("A decision opens from its chat's card.").hitTestable(),
      findsOneWidget,
    );
    expect(links.opened, isEmpty);
  });

  group('Given an Ubuntu that refuses Ruddr a sandbox, '
      "and kestrel's Files,", () {
    Future<void> start(WidgetTester tester) => showFilesOn(
      tester,
      filesBackend([threadsDoc]),
      FakePageWeb(),
      overrides: [
        linuxWebKitProvider.overrideWithValue(
          FakeLinuxWebKit(refuses: ubuntu)..tried().ignore(),
        ),
        links.override,
      ],
    );

    testWidgets('when you open a Markdown file, '
        'then nothing opens in your browser by itself.', (tester) async {
      await start(tester);

      await openFileInFiles(tester, CodeFiles.threadsDoc);

      expect(links.opened, isEmpty);
    });

    testWidgets('when you open a Markdown file, '
        'then the app draws its page.', (tester) async {
      await start(tester);

      await openFileInFiles(tester, CodeFiles.threadsDoc);

      expect(readBlock(paragraph).hitTestable(), findsOneWidget);
      expect(faceSays('Open in your browser'), findsNothing);
    });

    testWidgets(
      'when you open a Markdown file, choose Edit and type in its paragraph, '
      'then its page takes your words, and nothing opens in your browser.',
      (tester) async {
        await start(tester);

        await openFileInFiles(tester, CodeFiles.threadsDoc);
        await chooseMode(tester, 'Edit');
        await typeInRead(tester, paragraph, ' Or none.');

        expect(readBlock('$paragraph Or none.'), findsOneWidget);
        expect(links.opened, isEmpty);
      },
    );
  });
}
