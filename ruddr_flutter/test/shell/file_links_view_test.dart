import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/webview.dart';
import 'page_moves_test.dart' show Shown, showPageAt;

// The view of a Markdown file's page in Files (docs.md, *A Markdown file in
// Files*; A731): it stays on its page, and tells the app of each link to a file
// of its repository by the address the file has it by, which the view's own
// address says nothing of; one to the web goes as from any page (page_moves_test).

/// Where the app's server has docs/guide.md, as Files shows it.
final guide = Uri.parse(
  'http://127.0.0.1:53422/a-word/f0/v1/docs/guide.md.html',
);

/// The addresses of the files [page] told the app of, in turn.
List<String> filesTold(Shown page) => [
  for (final event in page.told)
    if (event case PageFileLink(:final address)) address,
];

void main() {
  group("Given docs/guide.md's page in Files, in its view on WebView2,", () {
    late WebViewChannels view;

    setUp(() => view = WebViewChannels(wheelLines: 3));

    Future<Shown> show(WidgetTester tester) {
      view.answer(tester);
      return showPageAt(
        tester,
        guide,
        web: WebPageWeb(FakeBackend(), windows: true),
      );
    }

    testWidgets(
      'when its link to ./concepts/models#sizes is clicked, '
      'then the app hears of that file as the guide has it, and the view loads nothing.',
      (tester) async {
        final page = await show(tester);
        final loads = view.loadsAsked.length;

        await view.clicksLink(
          tester,
          'http://127.0.0.1:53422/a-word/f0/v1/docs/concepts/models#sizes',
          written: './concepts/models#sizes',
        );

        expect(
          (
            files: filesTold(page).join(', '),
            links: page.links.length,
            loads: view.loadsAsked.length - loads,
          ),
          (files: './concepts/models#sizes', links: 0, loads: 0),
        );
      },
    );

    testWidgets(
      "when its link to /cloud/pricing, a docs site's page, is clicked, "
      'then the app hears of that file as the guide has it.',
      (tester) async {
        final page = await show(tester);

        await view.clicksLink(
          tester,
          'http://127.0.0.1:53422/cloud/pricing',
          written: '/cloud/pricing',
        );

        expect(
          (files: filesTold(page).join(', '), links: page.links.length),
          (files: '/cloud/pricing', links: 0),
        );
      },
    );

    testWidgets('when its link to ./ropes.md is middle-clicked, '
        'then the app hears of that file, as of a click.', (tester) async {
      final page = await show(tester);

      await view.clicksLink(
        tester,
        'http://127.0.0.1:53422/a-word/f0/v1/docs/ropes.md',
        way: 'behind',
        written: './ropes.md',
      );

      expect(
        (files: filesTold(page).join(', '), links: page.links.length),
        (files: './ropes.md', links: 0),
      );
    });

    testWidgets('when its link to a page on the web is middle-clicked, '
        'then the app hears of that address to open behind.', (tester) async {
      final page = await show(tester);

      await view.clicksLink(
        tester,
        'https://example.com/next',
        way: 'behind',
        written: 'https://example.com/next',
      );

      expect(filesTold(page), isEmpty);
      expect(page.links, [
        SiteLink(Uri.parse('https://example.com/next'), LinkWay.behind),
      ]);
    });

    testWidgets(
      'when a press asks for a window at its link to ./ropes.md, one its lines handed over none of, which the plugin then loads in the view, '
      "then the app takes none, the view stays, and the app hears of that file by its repository's path.",
      (tester) async {
        final page = await show(tester);
        const address =
            'http://127.0.0.1:53422/a-word/f0/v1/docs/ropes.md#knots';

        final taken = await view.asksWindow(
          tester,
          address,
          window: 7,
          byPress: true,
        );
        final goesOn = await view.moves(tester, address, byPress: true);

        expect(
          (taken: taken, goesOn: goesOn, files: filesTold(page).join(', ')),
          (taken: false, goesOn: false, files: '/docs/ropes.md#knots'),
        );
      },
    );
  });
}
