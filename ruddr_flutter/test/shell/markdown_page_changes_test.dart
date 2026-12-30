import 'dart:convert' show utf8;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/read_page.dart';

// What changed since you last looked is outlined block by block, on a
// Markdown page as on an HTML one (pages.md, *A Markdown file is a page*;
// L245): each version is compared as the window shows it, a Markdown one's as
// the app draws it (A756), never by its marks.

/// The threads page's file, and the page the server draws of it.
const markdownFile = 'docs/features/threads.md';
const markdownDrawn = 'docs/features/threads.md.html';

/// Design pages with the threads page, whose file reads [v1] at v1, which you
/// saw.
FakeBackend markdownPage({required String v1}) => PagesPage.backend(
  row: pageOf(markdownFile, topic: 'threads'),
  view: const AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: markdownDrawn,
  ),
)..setPageFile(PagesPage.id, 1, markdownFile, utf8.encode(v1));

/// How many times the page's head says v2.
int _atV2(WidgetTester tester) => inLiveHead(find.text('v2')).evaluate().length;

/// Design pages' agent's page of [file], under [topic], v1 its latest,
/// which you saw.
AgentPage pageOf(String file, {required String topic}) => AgentPage(
  id: PagesPage.id,
  project: Projects.kestrel.id,
  topic: topic,
  chat: PagesPage.chat.id,
  file: file,
  latestVersion: 1,
  seenVersion: 1,
  openedAt: DateTime(2026, 11, 6, 13, 58),
);

/// Starts the app on [backend], its pages on [web], with the page open in
/// the side panel, and publishes [v2] of it.
Future<void> publish(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web,
  AgentPageView v2,
) async {
  await startWithPage(tester, backend, web);
  await openPageIn(tester);
  backend.publishPage(PagesPage.id, v2);
  await letPageSettle(tester);
  // What changed is worked out once the new one shows.
  await letPageSettle(tester);
}

void main() {
  group(
    'Given the threads page, docs/features/threads.md, a Markdown page you saw at v1,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = markdownPage(
          v1:
              '# Threads\n\nA thread holds *one* topic.\n\n'
              'Its messages stay in the thread.\n\n'
              'The chat shows its line alone.\n',
        ),
      );

      testWidgets('when a v2 that rewrites its second paragraph is published, '
          'then the page outlines that paragraph alone.', (tester) async {
        backend.setPageFile(
          PagesPage.id,
          2,
          markdownFile,
          utf8.encode(
            '# Threads\n\nA thread holds *one* topic.\n\n'
            'Its messages and its replies stay in the thread.\n\n'
            'The chat shows its line alone.\n',
          ),
        );

        await publish(
          tester,
          backend,
          FakePageWeb(),
          const AgentPageView(
            page: PagesPage.id,
            version: 2,
            file: markdownDrawn,
          ),
        );

        expect(
          changedOnRead(tester),
          'Its messages and its replies stay in the thread.',
        );
      });

      testWidgets(
        'when a v2 that writes its marks another way, and reads the same, is published, '
        'then the page outlines nothing.',
        (tester) async {
          backend.setPageFile(
            PagesPage.id,
            2,
            markdownFile,
            utf8.encode(
              'Threads\n=======\n\nA thread holds _one_ topic.\n\n'
              'Its messages stay\nin the thread.\n\n'
              'The chat shows its line alone.\n',
            ),
          );

          await publish(
            tester,
            backend,
            FakePageWeb(),
            const AgentPageView(
              page: PagesPage.id,
              version: 2,
              file: markdownDrawn,
            ),
          );

          expect(
            (version: _atV2(tester), changed: changedOnRead(tester)),
            (version: 1, changed: ''),
          );
        },
      );
    },
  );

  group(
    'Given the threads page, design/threads/index.html, an HTML page you saw at v1, whose v2 rewrites its second paragraph,',
    () {
      const html = 'design/threads/index.html';
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: pageOf(html, topic: 'threads'),
          view: const AgentPageView(page: PagesPage.id, version: 1, file: html),
        );
        web = FakePageWeb(
          rendered: {
            (PagesPage.id, 1, html): renderedOf(const [
              (0, 'html', ''),
              (1, 'head', ''),
              (1, 'body', ''),
              (2, 'main', ''),
              (3, 'h2', 'Threads'),
              (3, 'p', 'A thread holds one topic.'),
              (3, 'p', 'Its messages stay in the thread.'),
            ]),
            (PagesPage.id, 2, html): renderedOf(const [
              (0, 'html', ''),
              (1, 'head', ''),
              (1, 'body', ''),
              (2, 'main', ''),
              (3, 'h2', 'Threads'),
              (3, 'p', 'A thread holds one topic.'),
              (3, 'p', 'Its messages and its replies stay in the thread.'),
            ]),
          },
        );
      });

      testWidgets('when v2 is published, '
          'then the page outlines that paragraph alone.', (tester) async {
        await publish(
          tester,
          backend,
          web,
          const AgentPageView(page: PagesPage.id, version: 2, file: html),
        );

        expect(web.shown.layers.last.changes, ['html>body:2>main:1>p:3']);
      });
    },
  );
}
