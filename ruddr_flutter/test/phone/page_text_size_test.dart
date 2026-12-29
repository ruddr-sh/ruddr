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

FakeBackend _page(String file, String servedAs) => PagesPage.backend(
  row: pageOf(file, topic: 'threads'),
  view: AgentPageView(page: PagesPage.id, version: 1, file: servedAs),
);

List<Object?> _scales(PlatformViewCreation view) => [
  for (final call in view.pageCallsOf('textScale')) call['scale'],
];

void main() {
  final android = TargetPlatformVariant.only(TargetPlatform.android);
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

  testWidgets('Given a written page and the default phone text size, '
      'when the page opens, '
      'then its words are drawn at their normal size (L674).', (tester) async {
    final view = AndroidWebViewCreation()..answer(tester);

    await _openPage(tester, view, backend: _page(_written, _drawn));

    expect(_scales(view), [1.0]);
  }, variant: android);

  testWidgets('Given a written page and smaller phone text, '
      'when the page opens, '
      'then its words take the smaller size (L674).', (tester) async {
    final view = AndroidWebViewCreation()..answer(tester);
    setTextScale(tester, 0.85);

    await _openPage(tester, view, backend: _page(_written, _drawn));

    expect(_scales(view), [closeTo(0.85, 1e-6)]);
  }, variant: android);

  testWidgets(
    'Given a written page and larger phone text within the app’s limit, '
    'when the page opens, '
    'then its words take the larger size (L674).',
    (tester) async {
      final view = AndroidWebViewCreation()..answer(tester);
      setTextScale(tester, 1.4);

      await _openPage(tester, view, backend: _page(_written, _drawn));

      expect(_scales(view), [closeTo(1.4, 1e-6)]);
    },
    variant: android,
  );

  testWidgets('Given a written page and iPhone text above the app’s limit, '
      'when the page opens, '
      'then its words grow to the same limit as the app (L674).', (
    tester,
  ) async {
    final view = IOSWebViewCreation()..answer(tester);
    setTextScale(tester, 3.1);

    await _openPage(tester, view, backend: _page(_written, _drawn));

    expect(_scales(view), [TextSize.most]);
  }, variant: ios);

  testWidgets('Given a drawn HTML page and large phone text, '
      'when the page opens, '
      'then it keeps its drawn size (L674).', (tester) async {
    final view = AndroidWebViewCreation()..answer(tester);
    setTextScale(tester, 1.8);

    await _openPage(tester, view, backend: _page(_drawn, _drawn));

    expect(Uri.parse(view.loadsAsked.single).path, endsWith('/$_drawn'));
    expect(_scales(view), isEmpty);
  }, variant: android);

  testWidgets(
    'Given a written page open at the default phone text size, '
    'when the phone’s text size increases, '
    'then the words grow in the open document (L674).',
    (tester) async {
      final PlatformViewCreation view =
          defaultTargetPlatform == TargetPlatform.iOS
          ? IOSWebViewCreation()
          : AndroidWebViewCreation();
      view.answer(tester);
      await _openPage(tester, view, backend: _page(_written, _drawn));

      setTextScale(tester, 1.6);
      await letPageSettle(tester);

      expect(view.pageCallsOf('textScale'), [
        {'page': view.loadsAsked.single, 'scale': 1.0},
        {'page': view.loadsAsked.single, 'scale': closeTo(1.6, 1e-6)},
      ]);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'Given a page reopened at large phone text before its row arrives, '
    'when the server lists it as a written page, '
    'then its words take the larger size in the open document (L674).',
    (tester) async {
      final view = AndroidWebViewCreation()..answer(tester);
      setTextScale(tester, 1.4);
      final backend = _page(_written, _drawn);
      final row = backend.agentPages.single;
      backend.agentPages = [];
      await _openPage(tester, view, backend: backend);
      final before = _scales(view);

      backend.agentPages = [row];
      await letPageSettle(tester);

      expect(before, isEmpty);
      expect(view.pageCallsOf('textScale').single, {
        'page': view.loadsAsked.single,
        'scale': closeTo(1.4, 1e-6),
      });
    },
    variant: android,
  );

  testWidgets('Given README.md in Files and larger phone text, '
      'when README.md is opened from the file tree, '
      'then its rendered Markdown page takes the larger size (L674).', (
    tester,
  ) async {
    final view = AndroidWebViewCreation()..answer(tester);
    setTextScale(tester, 1.4);
    final backend = docBackend([
      CodeFiles.markdown('README.md', '# Harbor\n\nThe ferry is ready.'),
    ]);
    final web = ServedPageWeb(backend);
    addTearDown(web.dispose);
    await showFilesOnPhone(tester, backend, web: web);

    await openInTree(tester, ['README.md']);
    await letPageSettle(tester);
    await view.ready(tester);
    await letPageSettle(tester);

    expect(view.loadsAsked.map((url) => Uri.parse(url).path), [
      endsWith('/README.md.html'),
    ]);
    expect(view.pageCallsOf('textScale'), [
      {'page': view.loadsAsked.single, 'scale': closeTo(1.4, 1e-6)},
    ]);
  }, variant: android);

  testWidgets('Given a written page open at version 1 with larger phone text, '
      'when version 2 loads beside it, '
      'then the new version takes the same text size (L674).', (tester) async {
    final view = AndroidWebViewCreation()..answer(tester);
    setTextScale(tester, 1.4);
    final backend = _page(_written, _drawn);
    await _openPage(tester, view, backend: backend);

    backend.publishPage(
      PagesPage.id,
      const AgentPageView(page: PagesPage.id, version: 2, file: _drawn),
    );
    await letPageSettle(tester);
    await view.ready(tester);
    await letPageSettle(tester);

    expect(view.loadsAsked.map((url) => Uri.parse(url).pathSegments[1]), [
      'v1',
      'v2',
    ]);
    expect(view.pageCallsOf('textScale').last, {
      'page': view.loadsAsked.last,
      'scale': closeTo(1.4, 1e-6),
    });
  }, variant: android);

  testWidgets('Given a written page open with larger phone text, '
      'when it reopens after its renderer goes away, '
      'then its new view takes the same text size (L674).', (tester) async {
    final view = AndroidWebViewCreation()..answer(tester);
    setTextScale(tester, 1.4);
    await _openPage(tester, view, backend: _page(_written, _drawn));
    final address = view.loadsAsked.single;

    await view.rendererGoes(tester);
    await letPageSettle(tester);
    await view.ready(tester);
    await letPageSettle(tester);

    expect(view.loadsAsked, [address, address]);
    expect(_scales(view), [closeTo(1.4, 1e-6), closeTo(1.4, 1e-6)]);
  }, variant: android);
}
