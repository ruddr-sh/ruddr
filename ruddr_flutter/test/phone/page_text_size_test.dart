import 'dart:convert' show utf8;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/theme/text_size.dart';

import '../shell/markdown_page_changes_test.dart' show pageOf;
import '../support/app.dart' show showChat;
import '../support/files_fixtures.dart' show CodeFiles, openInTree;
import '../support/linux_web_kit.dart' show ServedPageWeb;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setTextScale;
import '../support/read_page.dart';
import '../support/webview.dart';
import 'files_markdown_test.dart' show docBackend;
import 'files_test.dart' show showFilesOnPhone;

const _written = 'docs/threads.md';
const _drawn = 'docs/threads.md.html';

Future<void> _openPage(
  WidgetTester tester,
  PlatformViewCreation view, {
  required FakeBackend backend,
}) async {
  final web = ServedPageWeb(backend);
  addTearDown(web.dispose);
  await startPhoneWithPage(tester, backend, web);
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
  await view.ready(tester);
  await letPageSettle(tester);
}

/// Design pages with a page of [file], which the server serves as [servedAs], and
/// what a written one says.
FakeBackend _page(String file, String servedAs) => PagesPage.backend(
  row: pageOf(file, topic: 'threads'),
  view: AgentPageView(page: PagesPage.id, version: 1, file: servedAs),
)..setPageFile(PagesPage.id, 1, _written, utf8.encode('# Harbor\n\n$_ferry\n'));

/// A paragraph of one line.
const _ferry = 'The ferry is ready.';

/// How tall a line of the page's words is drawn.
double _lineOf(WidgetTester tester) =>
    tester.getSize(textOfRead(_ferry)).height;

/// Opens a written page at the default text size, sets the phone's to [scale],
/// and says how much its words grew.
Future<double> _grown(WidgetTester tester, double scale) async {
  await startPhoneWithPage(tester, _page(_written, _drawn), FakePageWeb());
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
  final stood = _lineOf(tester);

  setTextScale(tester, scale);
  await letPageSettle(tester);

  return _lineOf(tester) / stood;
}

List<Object?> _scales(PlatformViewCreation view) => [
  for (final call in view.pageCallsOf('textScale')) call['scale'],
];

void main() {
  final android = TargetPlatformVariant.only(TargetPlatform.android);
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  testWidgets('Given a written page open at the default phone text size, '
      'when the phone’s text is made smaller, '
      'then its words take the smaller size (L674).', (tester) async {
    final grown = await _grown(tester, 0.85);

    expect(grown, moreOrLessEquals(0.85, epsilon: .03));
  });

  testWidgets('Given a written page open at the default phone text size, '
      'when the phone’s text is made larger, within the app’s limit, '
      'then its words take the larger size (L674).', (tester) async {
    final grown = await _grown(tester, 1.4);

    expect(grown, moreOrLessEquals(1.4, epsilon: .03));
  });

  testWidgets(
    'Given a written page open at the default text size on an iPhone, '
    'when its text is made larger than the app’s limit, '
    'then its words grow to the same limit as the app (L674).',
    (tester) async {
      final grown = await _grown(tester, 3.1);

      expect(grown, moreOrLessEquals(TextSize.most, epsilon: .03));
    },
    variant: ios,
  );

  testWidgets('Given a drawn HTML page and large phone text, '
      'when the page opens, '
      'then it keeps its drawn size (L674).', (tester) async {
    final view = AndroidWebViewCreation()..answer(tester);
    setTextScale(tester, 1.8);

    await _openPage(tester, view, backend: _page(_drawn, _drawn));

    expect(Uri.parse(view.loadsAsked.single).path, endsWith('/$_drawn'));
    expect(_scales(view), isEmpty);
  }, variant: android);

  testWidgets('Given a page reopened before its row arrives, '
      'when the server lists it as a written page, '
      'then the app draws it in the place of its web view.', (tester) async {
    final view = AndroidWebViewCreation()..answer(tester);
    final backend = _page(_written, _drawn);
    final row = backend.agentPages.single;
    backend.agentPages = [];
    await _openPage(tester, view, backend: backend);
    final before = drawnPage.evaluate().length;

    backend.agentPages = [row];
    await letPageSettle(tester);
    await letPageSettle(tester);

    expect(before, 0);
    expect(readBlock(_ferry), findsOneWidget);
  }, variant: android);

  testWidgets(
    'Given README.md read as its page in Files at the default phone text size, '
    'when the phone’s text is made larger, '
    'then its words take the larger size (L674).',
    (tester) async {
      await showFilesOnPhone(
        tester,
        docBackend([CodeFiles.markdown('README.md', '# Harbor\n\n$_ferry')]),
      );
      await openInTree(tester, ['README.md']);
      final stood = _lineOf(tester);

      setTextScale(tester, 1.4);
      await letPageSettle(tester);

      expect(_lineOf(tester) / stood, moreOrLessEquals(1.4, epsilon: .03));
    },
  );
}
