import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';

// What changed since you last looked is outlined block by block, on a
// Markdown page as on an HTML one (pages.md, *A Markdown file is a page*;
// L245): each version is compared as the window shows it, from the file
// it opens with, the page the server draws of a Markdown file, never the
// Markdown itself, which a browser draws as one block of text.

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
}

void main() {
  group(
    'Given the threads page, docs/features/threads.md, a Markdown page you saw at v1, which the server draws as docs/features/threads.md.html, and whose v2 rewrites its second paragraph,',
    () {
      const markdown = 'docs/features/threads.md';
      const drawn = 'docs/features/threads.md.html';
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: pageOf(markdown, topic: 'threads'),
          view: const AgentPageView(
            page: PagesPage.id,
            version: 1,
            file: drawn,
          ),
        );
        web = FakePageWeb(
          rendered: {
            // The Markdown itself, as a browser draws a text file: one
            // block of its text.
            (PagesPage.id, 1, markdown): renderedOf(const [
              (0, 'html', ''),
              (1, 'head', ''),
              (2, 'meta', ''),
              (1, 'body', ''),
              (2, 'pre', '# Threads A thread holds one topic.'),
            ]),
            (PagesPage.id, 2, markdown): renderedOf(const [
              (0, 'html', ''),
              (1, 'head', ''),
              (2, 'meta', ''),
              (1, 'body', ''),
              (
                2,
                'pre',
                '# Threads A thread holds one topic, and its replies.',
              ),
            ]),
            // The page the server draws of it, a block for each.
            (PagesPage.id, 1, drawn): renderedOf(const [
              (0, 'html', ''),
              (1, 'head', ''),
              (2, 'title', 'Threads'),
              (1, 'body', ''),
              (2, 'main', ''),
              (3, 'h1', 'Threads'),
              (3, 'p', 'A thread holds one topic.'),
              (3, 'p', 'Its messages stay in the thread.'),
              (3, 'p', 'The chat shows its line alone.'),
            ]),
            (PagesPage.id, 2, drawn): renderedOf(const [
              (0, 'html', ''),
              (1, 'head', ''),
              (2, 'title', 'Threads'),
              (1, 'body', ''),
              (2, 'main', ''),
              (3, 'h1', 'Threads'),
              (3, 'p', 'A thread holds one topic.'),
              (3, 'p', 'Its messages and its replies stay in the thread.'),
              (3, 'p', 'The chat shows its line alone.'),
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
          const AgentPageView(page: PagesPage.id, version: 2, file: drawn),
        );

        expect(web.shown.layers.last.changes, ['html>body:2>main:1>p:3']);
      });
    },
  );

  group(
    'Given the threads page, docs/features/threads.md, a Markdown page you saw at v1, which the server draws as docs/features/threads.md.html, and whose v2 draws as v1 does,',
    () {
      const markdown = 'docs/features/threads.md';
      const drawn = 'docs/features/threads.md.html';
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: pageOf(markdown, topic: 'threads'),
          view: const AgentPageView(
            page: PagesPage.id,
            version: 1,
            file: drawn,
          ),
        );
        // Each version alike, as drawn.
        final unchanged = renderedOf(const [
          (0, 'html', ''),
          (1, 'head', ''),
          (2, 'title', 'Threads'),
          (1, 'body', ''),
          (2, 'main', ''),
          (3, 'h1', 'Threads'),
          (3, 'p', 'A thread holds one topic.'),
          (3, 'p', 'Its messages stay in the thread.'),
        ]);
        web = FakePageWeb(
          rendered: {
            (PagesPage.id, 1, drawn): unchanged,
            (PagesPage.id, 2, drawn): unchanged,
          },
        );
      });

      testWidgets('when v2 is published, '
          'then the page outlines nothing.', (tester) async {
        await publish(
          tester,
          backend,
          web,
          const AgentPageView(page: PagesPage.id, version: 2, file: drawn),
        );

        expect(web.shown.layers.last.changes, isEmpty);
      });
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
