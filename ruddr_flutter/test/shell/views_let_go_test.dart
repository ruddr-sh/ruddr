import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/pages.dart';
import '../support/webview.dart';

// A view belongs to its page's place (pages.md, *One controller for each page view*;
// A816). One whose place went while WebView2 was still making it goes as soon as it
// stands: it stayed behind, with its processes and its memory, until Ruddr ended.

/// Shows [surface]'s view, in one frame.
Future<void> _build(WidgetTester tester, WebSurface surface) =>
    tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Builder(builder: surface.build),
      ),
    );

/// Twenty chats, each with a page of its own.
final _chats = [
  for (var at = 1; at <= 20; at++)
    Chat(
      id: ChatId(900 + at),
      name: 'Chat $at',
      project: Projects.kestrel.name,
      projectId: Projects.kestrel.id,
    ),
];

AgentPage _pageOf(Chat chat) => AgentPage(
  id: PageId(chat.id.value),
  project: Projects.kestrel.id,
  topic: 'page-${chat.id.value}',
  chat: chat.id,
  file: 'page-${chat.id.value}.html',
  latestVersion: 1,
  openedAt: ChatState.drawnAt,
);

FakeBackend _twentyChats() => FakeBackend(
  chats: [ChatState.search, ..._chats],
  projects: Projects.all,
  pages: [for (final chat in _chats) _pageOf(chat)],
  pageViews: {
    for (final page in _chats.map(_pageOf))
      page.id: AgentPageView(page: page.id, version: 1, file: page.file),
  },
);

void main() {
  testWidgets("Given a page's view WebView2 is still making, "
      'when its page is closed, and then the view stands, '
      'then the view goes (A816).', (tester) async {
    final stands = Completer<void>();
    final channels = WebViewChannels(wheelLines: 3, making: () => stands.future)
      ..answer(tester);
    final web = WebPageWeb(FakeBackend());
    addTearDown(web.dispose);
    final page = web.surface();
    await _build(tester, page);
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    page.dispose();
    stands.complete();
    await tester.pumpAndSettle();

    expect(
      (made: channels.made.length, standing: channels.standing.length),
      (made: 1, standing: 0),
    );
  });

  testWidgets("Given a site's view WebView2 is still making, "
      'when its tab is closed, and then the view stands, '
      'then the view goes (A816).', (tester) async {
    final stands = Completer<void>();
    final channels = WebViewChannels(wheelLines: 3, making: () => stands.future)
      ..answer(tester);
    final web = WebPageWeb(FakeBackend());
    addTearDown(web.dispose);
    final site = web.site();
    await _build(tester, site);
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    site.dispose();
    stands.complete();
    await tester.pumpAndSettle();

    expect(
      (made: channels.made.length, standing: channels.standing.length),
      (made: 1, standing: 0),
    );
  });

  testWidgets(
    "Given the artifact's page in Design pages' panel, its view still being made, "
    'when its tab is closed, and the view stands before the next frame, '
    'then it loads nothing, and goes with its pane (A816).',
    (tester) async {
      final stands = Completer<void>();
      final channels = WebViewChannels(
        wheelLines: 3,
        making: () => stands.future,
      )..answer(tester);
      final backend = artifactBackend();
      final web = WebPageWeb(backend, windows: true);
      addTearDown(web.dispose);
      await startWithPage(tester, backend, web);
      await tester.tap(artifactLine);
      await letPageSettle(tester);
      final app = ProviderScope.containerOf(
        tester.element(find.byType(RuddrApp)),
      );
      final made = channels.made.length;

      app
          .read(livePagesProvider.notifier)
          .close(app.read(livePagesProvider).onScreen!);
      stands.complete();
      await tester.idle();
      await letPageSettle(tester);

      expect(made, 1);
      expect(
        (
          loads: channels.scripts
              .where((call) => call.method == 'loadUrl')
              .length,
          standing: channels.standing.length,
        ),
        (loads: 0, standing: 0),
      );
    },
  );

  testWidgets(
    'Given twenty chats, each with a page of its own, '
    'when you go through them faster than their pages open, and on to one with none, '
    'then the views that stand are those of the places the window keeps, six at most, and no other (A816).',
    (tester) async {
      final stand = Completer<void>();
      final channels = WebViewChannels(
        wheelLines: 3,
        making: () => stand.future,
      )..answer(tester);
      final backend = _twentyChats();
      final web = WebPageWeb(backend, windows: true);
      addTearDown(web.dispose);
      await startWithPage(tester, backend, web);

      final panel = ProviderScope.containerOf(
        tester.element(find.byType(RuddrApp)),
      ).read(sidePanelProvider.notifier);
      for (final chat in _chats) {
        openChat(tester, chat.id);
        await tester.pump(const Duration(milliseconds: 50));
        panel.openPage(PageId(chat.id.value));
        await tester.pump(const Duration(milliseconds: 50));
      }
      openChat(tester, ChatState.search.id);
      await letPageSettle(tester);
      stand.complete();
      await letPageSettle(tester);

      final kept = viewsIn(tester, find.byType(PagePane, skipOffstage: false));
      final standing = channels.standing.toSet();
      // No script answers the loads of those kept here: they end by themselves.
      await tester.pump(const Duration(minutes: 1));
      expect(channels.made, hasLength(20));
      expect(kept, hasLength(inInclusiveRange(1, 6)));
      expect(standing, kept);
    },
  );
}
