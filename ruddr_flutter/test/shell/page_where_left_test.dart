import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';

// A page in the side panel shows where you left it when you come back to its
// chat (pages.md, *A page stays where you left it*; L192): the frame it first
// draws in draws it there, never its top first, and nothing moves after.

/// Opens [chat] again, and reads, for each frame of the second after, how
/// far down the window draws the page, in the view [showing] gives, the
/// one made last unless given: null for a frame that draws none of it, as
/// while the panel's well stands in its place.
Future<List<double?>> comeBack(
  WidgetTester tester,
  FakePageWeb web,
  ChatId chat, {
  FakePageSurface Function()? showing,
}) async {
  final semantics = tester.ensureSemantics();
  openChat(tester, chat);
  final frames = <double?>[];
  for (var frame = 0; frame < 60; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
    frames.add(
      find.bySemanticsLabel('The page').evaluate().isEmpty
          ? null
          : (showing?.call() ?? web.shown).drawnAt,
    );
  }
  semantics.dispose();
  return frames;
}

void main() {
  readsSemantics();

  group(
    "Given the decisions page, which loads in 300 ms, in Design pages' panel, 1200 px down, and Search open,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend();
        web = FakePageWeb()..loadTakes = const Duration(milliseconds: 300);
      });

      Future<void> leave(WidgetTester tester) async {
        await startWithPage(tester, backend, web);
        await openPageIn(tester);
        web.shown.scrollBy(1200);
        await letPageSettle(tester);
        await showChat(tester, ChatState.search.id);
      }

      testWidgets(
        'when Design pages opens again, '
        'then each frame of the next second that draws the page draws it 1200 px down.',
        (tester) async {
          await leave(tester);

          final frames = await comeBack(tester, web, PagesPage.chat.id);

          expect(frames.nonNulls, isNotEmpty);
          expect(frames.nonNulls, everyElement(1200));
        },
      );

      testWidgets('when Search opens, '
          "then the page's view is suspended.", (tester) async {
        await leave(tester);

        expect(web.shown.paused, isTrue);
      });

      testWidgets('when Design pages opens again, '
          "then the page's view wakes.", (tester) async {
        await leave(tester);

        await comeBack(tester, web, PagesPage.chat.id);

        expect((web.shown.paused, web.shown.resumes), (false, 1));
      });

      testWidgets('when Design pages opens again, '
          'then its page loads nothing anew.', (tester) async {
        await leave(tester);

        await comeBack(tester, web, PagesPage.chat.id);

        expect(web.surfaces, hasLength(1));
        expect(web.shown.loads, hasLength(1));
      });

      testWidgets(
        'when v2 comes while Search shows and Design pages opens again, '
        'then each frame of the next second that draws the page draws it 1200 px down, v2 loading beside it.',
        (tester) async {
          await leave(tester);
          backend
            ..publishPage(PagesPage.id, PagesPage.v2)
            ..tellPage(PagesPage.id, PagesPage.v2);

          // The view the window shows: the oldest it holds, v2's loading
          // beside it until it takes its place.
          final frames = await comeBack(
            tester,
            web,
            PagesPage.chat.id,
            showing: () => web.surfaces.firstWhere((each) => !each.disposed),
          );

          expect(
            web.shown.loads.last,
            Uri.parse('http://page.test/p1/v2/${PagesPage.file}'),
          );
          expect(frames.nonNulls, isNotEmpty);
          expect(frames.nonNulls, everyElement(1200));
        },
      );
    },
  );

  group(
    "Given the decisions page, which loads in 300 ms, in Cadernos' panel, 1200 px down, "
    'then in the panels of the six chats opened after it, whose views the window keeps in place of its, and Triage open,',
    () {
      late FakePageWeb web;

      setUp(() {
        web = FakePageWeb()..loadTakes = const Duration(milliseconds: 300);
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
          ChatState.contagens,
          ChatState.retryFix,
          ChatState.designPages,
          ChatState.home,
        ]) {
          await showChat(tester, chat.id);
          await openPageIn(tester);
        }
        await showChat(tester, ChatState.triage.id);
        await letPageSettle(tester);
      }

      testWidgets(
        'when Cadernos opens again, '
        'then its page loads anew, and each frame of the next second that draws it draws it 1200 px down.',
        (tester) async {
          await leave(tester);

          final frames = await comeBack(tester, web, ChatState.cadernos.id);

          expect(web.surfaces.first.disposed, isTrue);
          expect(web.surfaces, hasLength(8));
          expect(frames.nonNulls, isNotEmpty);
          expect(frames.nonNulls, everyElement(1200));
        },
      );
    },
  );

  testWidgets(
    'Given the decisions page in the panel of Design pages, and then of six more chats, each left for the next, '
    "when Triage opens, "
    "then Design pages' view of it goes, and the other six stay (A811).",
    (tester) async {
      final web = FakePageWeb();
      await startWithPage(tester, PagesPage.backend(), web);
      await openPageIn(tester);
      for (final chat in [
        ChatState.search,
        ChatState.observacoes,
        ChatState.contagens,
        ChatState.retryFix,
        ChatState.cadernos,
        ChatState.home,
      ]) {
        await showChat(tester, chat.id);
        await openPageIn(tester);
      }

      await showChat(tester, ChatState.triage.id);
      await letPageSettle(tester);

      expect(
        [for (final surface in web.surfaces) surface.disposed],
        [true, false, false, false, false, false, false],
      );
    },
  );
}
