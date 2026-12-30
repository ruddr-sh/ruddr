import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart' show AgentPage, PageId;
import 'package:ruddr_flutter/src/model/page_changes.dart';
import 'package:ruddr_flutter/src/shell/left_kept.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/pages_state.dart';

import '../support/app.dart' show closeSidePanel;
import '../support/fixtures.dart' show Projects;
import '../support/page_fixtures.dart' show PagesPage, renderedOf;
import '../support/pages.dart';

// What the window keeps of the pages you left, their versions as rendered,
// stays within a bound, those left longest ago going first, a page kept out of
// sight among them; what changed in one since you looked stays past its own, so
// that it shows again in its first frame; and a page's next version waits for
// its own rendering alone (A729).

const _quay = PageId(1);
const _berth = PageId(2);
const _file = 'index.html';

/// A version as rendered, that says [words].
List<RenderedElement> _saying(String words) =>
    renderedOf([(0, 'html', ''), (1, 'body', ''), (2, 'p', words)]);

/// The web side of the quay's page, whose three versions each say another count.
FakePageWeb _quayOfThree() => FakePageWeb(
  rendered: {
    (_quay, 1, _file): _saying('Four berths.'),
    (_quay, 2, _file): _saying('Five berths.'),
    (_quay, 3, _file): _saying('Six berths.'),
  },
);

/// The web side of the quay's page and the berth's, whose versions each say
/// something else, as long in both.
FakePageWeb _quayAndBerth() => _quayOfThree()
  ..rendered.addAll({
    (_berth, 1, _file): _saying('Berth empty.'),
    (_berth, 2, _file): _saying('Berth taken.'),
    (_berth, 3, _file): _saying('Berth freed.'),
  });

/// The path of what a page here says, all that changes in one.
const _paragraph = 'html>body:1>p:1';

/// Room for the versions of as many [pages] you left as here, and for what
/// changed in as many of them as [changed], or the app's own room for those.
Override _roomFor({required int pages, int? changed}) =>
    pagesLeftKeptProvider.overrideWith(
      (ref) => pagesLeftOf(
        ref,
        rendered: pages * 2 * bytesOfRendered(_saying('Five berths.')),
        changes: changed == null
            ? 1024 * 1024
            : changed * bytesOfChanges(const PageChanges([_paragraph])),
      ),
    );

/// [page]'s row, at v2, which you [saw] or an older one.
Override _rowOf(PageId page, {required int saw}) =>
    agentPageProvider(page).overrideWithValue(
      AgentPage(
        id: page,
        project: Projects.kestrel.id,
        topic: 'port',
        chat: PagesPage.chat.id,
        file: _file,
        latestVersion: 2,
        seenVersion: saw,
        openedAt: DateTime(2026, 11, 6, 14),
      ),
    );

/// The window, its pages on [web], with [room] for those you left, or the
/// app's own, and their [rows].
ProviderContainer _window(
  FakePageWeb web, {
  Override? room,
  List<Override> rows = const [],
}) => ProviderContainer.test(
  overrides: [pageWebProvider.overrideWithValue(web), ?room, ...rows],
);

/// Shows what changed in [page] from version [from] to [to], once it's read,
/// until what it returns is called, which leaves the page.
Future<Future<void> Function()> _show(
  ProviderContainer window,
  PageId page, {
  required int from,
  required int to,
}) async {
  final shown = window.listen(
    pageChangesProvider((page, from, to, _file)),
    (_, _) {},
  );
  await pumpEventQueue();
  return () async {
    shown.close();
    await pumpEventQueue();
  };
}

/// What [page] says of what changed from version [from] to [to], kept built
/// as the window's views are, whether or not it's [inSight].
Widget _paneOf(
  ProviderContainer window,
  PageId page, {
  required int from,
  required int to,
  required bool inSight,
}) => UncontrolledProviderScope(
  container: window,
  child: TickerMode(
    enabled: inSight,
    child: Consumer(
      builder: (context, ref, _) => Text(switch (ref.watch(
        pageChangesProvider((page, from, to, _file)),
      )) {
        AsyncValue(value: PageChanges(:final count)) => '$count changed',
        _ => '',
      }, textDirection: TextDirection.ltr),
    ),
  ),
);

/// The pane goes, and with it what the window lets go of it, whose own scope
/// outlives the pane in a test alone.
Future<void> _goes(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

/// Which versions [web] rendered, in order, as `p1/v2`.
List<String> _rendered(FakePageWeb web) => [
  for (final url in web.renders) url.pathSegments.take(2).join('/'),
];

void main() {
  test("Given the quay's page, of which nothing is open, "
      'when what changed from v1 to v2 shows, both read off the window, '
      'then neither stays served (A740).', () async {
    final web = _quayOfThree();
    final window = _window(web);

    await _show(window, _quay, from: 1, to: 2);

    expect(
      (read: web.renders.length, served: web.openPages.length),
      (read: 2, served: 0),
    );
  });

  group(
    'Given room for one page you left, '
    "and the quay's page then the berth's shown and left, each with what changed from v1 to v2,",
    () {
      late FakePageWeb web;
      late ProviderContainer window;

      setUp(() async {
        web = _quayAndBerth();
        window = _window(web, room: _roomFor(pages: 1));
        await (await _show(window, _quay, from: 1, to: 2))();
        await (await _show(window, _berth, from: 1, to: 2))();
        web.renders.clear();
      });

      test("when the quay's shows what v3 changed, "
          'then both the versions it compares are rendered (A729).', () async {
        await _show(window, _quay, from: 2, to: 3);

        expect(_rendered(web), ['p1/v2', 'p1/v3']);
      });

      test("when the berth's shows what v3 changed, "
          'then v3 alone is rendered (A729).', () async {
        await _show(window, _berth, from: 2, to: 3);

        expect(_rendered(web), ['p2/v3']);
      });

      test("when the quay's shows again, "
          'then its change shows in its first frame (A729).', () {
        final shown = window.read(pageChangesProvider((_quay, 1, 2, _file)));

        expect(shown.value?.count, 1);
      });
    },
  );

  test('Given room for none of the pages you left, '
      "and the quay's page shown and left with what changed from v1 to v2, "
      'when it shows what v3 changed, '
      'then both the versions it compares are rendered (A729).', () async {
    final web = _quayOfThree();
    final window = _window(web, room: _roomFor(pages: 0));
    await (await _show(window, _quay, from: 1, to: 2))();
    web.renders.clear();

    await _show(window, _quay, from: 2, to: 3);

    expect(_rendered(web), ['p1/v2', 'p1/v3']);
  });

  group(
    'Given room for what changed in one page you left and for no version of any, '
    "and the quay's page then the berth's shown and left, each with what changed from v1 to v2,",
    () {
      late FakePageWeb web;

      /// The window once both were left, you having [seen] the quay's up to
      /// that version, and the berth's v2.
      Future<ProviderContainer> leftBoth({required int seen}) async {
        final window = _window(
          web,
          room: _roomFor(pages: 0, changed: 1),
          rows: [
            _rowOf(_quay, saw: seen),
            _rowOf(_berth, saw: 2),
          ],
        );
        await (await _show(window, _quay, from: 1, to: 2))();
        await (await _show(window, _berth, from: 1, to: 2))();
        web.renders.clear();
        return window;
      }

      setUp(() => web = _quayAndBerth());

      test("when the quay's, which you saw at v1, shows again, "
          'then its change shows in its first frame (A729).', () async {
        final window = await leftBoth(seen: 1);

        final shown = window.read(pageChangesProvider((_quay, 1, 2, _file)));

        expect(shown.value?.count, 1);
      });

      test("when the quay's, which you saw at v2, shows that change again, "
          'then its two versions are rendered again (A729).', () async {
        final window = await leftBoth(seen: 2);

        await _show(window, _quay, from: 1, to: 2);

        expect(_rendered(web), ['p1/v1', 'p1/v2']);
      });
    },
  );

  testWidgets(
    'Given room for what changed in one page you left and for no version of any, '
    "and the quay's page, which you saw at v2, kept built out of sight as the berth's was shown and left, "
    "when the quay's closes and shows again, "
    'then its change shows in its first frame (A729).',
    (tester) async {
      final web = _quayAndBerth();
      final window = _window(
        web,
        room: _roomFor(pages: 0, changed: 1),
        rows: [_rowOf(_quay, saw: 2), _rowOf(_berth, saw: 2)],
      );
      await tester.pumpWidget(
        _paneOf(window, _quay, from: 1, to: 2, inSight: true),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        _paneOf(window, _quay, from: 1, to: 2, inSight: false),
      );
      final berth = window.listen(
        pageChangesProvider((_berth, 1, 2, _file)),
        (_, _) {},
      );
      await tester.pumpAndSettle();
      berth.close();
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      web.rendersWait = Completer<void>().future;
      await tester.pumpWidget(
        _paneOf(window, _quay, from: 1, to: 2, inSight: true),
      );

      expect(find.text('1 changed'), findsOneWidget);
    },
  );

  testWidgets(
    'Given room for one page you left, '
    "and the quay's page kept built out of sight with what changed from v1 to v2, "
    "when the berth's shows and is left, and the quay's comes back with what v3 changed, "
    'then both the versions it compares are rendered (A729).',
    (tester) async {
      final web = _quayAndBerth();
      final window = _window(web, room: _roomFor(pages: 1));
      await tester.pumpWidget(
        _paneOf(window, _quay, from: 1, to: 2, inSight: true),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        _paneOf(window, _quay, from: 1, to: 2, inSight: false),
      );

      final berth = window.listen(
        pageChangesProvider((_berth, 1, 2, _file)),
        (_, _) {},
      );
      await tester.pumpAndSettle();
      berth.close();
      await tester.pumpAndSettle();
      web.renders.clear();
      await tester.pumpWidget(
        _paneOf(window, _quay, from: 2, to: 3, inSight: true),
      );
      await tester.pumpAndSettle();

      expect(_rendered(web), ['p1/v2', 'p1/v3']);
      await _goes(tester);
    },
  );

  testWidgets('Given room for nothing of the pages you left, '
      'and the decisions page left with 3 changes since you looked, '
      'when it opens again, each page slow to render, '
      'then its bar counts them and it outlines them (A729).', (tester) async {
    final web = FakePageWeb();
    final backend = PagesPage.backend(
      row: PagesPage.page.copyWith(seenVersion: 1),
    );
    await startWithPage(
      tester,
      backend,
      web,
      overrides: [_roomFor(pages: 0, changed: 0)],
    );
    await openPageIn(tester);
    backend.publishPage(PagesPage.id, PagesPage.v2);
    await letPageSettle(tester);
    await closeSidePanel(tester);

    web.rendersWait = Completer<void>().future;
    await openPageIn(tester);

    expect(
      (
        counts: inPageBar(
          find.text('3 changes since you looked'),
        ).evaluate().length,
        outlined: web.shown.layers.last.changes.length,
      ),
      (counts: 1, outlined: 3),
    );
  });

  test("Given the quay's page shown with what changed from v1 to v2, "
      'when you leave it, having seen v2, and it shows what v3 changed, '
      'then v3 alone is rendered (A729).', () async {
    final web = _quayOfThree();
    final window = _window(web);
    final leave = await _show(window, _quay, from: 1, to: 2);
    web.renders.clear();

    await leave();
    await _show(window, _quay, from: 2, to: 3);

    expect(_rendered(web), ['p1/v3']);
  });

  test('Given room for none of the pages you left, '
      "and the quay's page shown all along while the berth's was shown and left, "
      "when the quay's shows what v3 changed, "
      'then v3 alone is rendered (A729).', () async {
    final web = _quayAndBerth();
    final window = _window(web, room: _roomFor(pages: 0));
    await _show(window, _quay, from: 1, to: 2);
    await (await _show(window, _berth, from: 1, to: 2))();
    web.renders.clear();

    await _show(window, _quay, from: 1, to: 3);

    expect(_rendered(web), ['p1/v3']);
  });

  test("Given the quay's page left before its versions were rendered, "
      'when they are and it shows again, '
      'then its change shows in its first frame (A729).', () async {
    final window = _window(_quayOfThree());
    window.listen(pageChangesProvider((_quay, 1, 2, _file)), (_, _) {}).close();

    await pumpEventQueue();
    final shown = window.read(pageChangesProvider((_quay, 1, 2, _file)));

    expect(shown.value?.count, 1);
  });

  test("Given the quay's page whose v2 couldn't be rendered, and left, "
      'when v2 can be and the page shows again, '
      'then its change shows (A729).', () async {
    final web = FakePageWeb(
      rendered: {(_quay, 1, _file): _saying('Four berths.')},
    );
    final window = _window(web);
    await (await _show(window, _quay, from: 1, to: 2))();

    web.rendered[(_quay, 2, _file)] = _saying('Five berths.');
    await _show(window, _quay, from: 1, to: 2);

    expect(
      window.read(pageChangesProvider((_quay, 1, 2, _file))).value?.count,
      1,
    );
  });
}
