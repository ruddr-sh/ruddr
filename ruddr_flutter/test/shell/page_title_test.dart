import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';

import '../support/app.dart' show showChat;
import '../support/decision_panel.dart' show wordsIn;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'page_holder_test.dart' show barWords;

// A page's bar names it by its own title, read from the page once it has
// loaded, through the keyed read a site's title takes, on the desktop and
// the phone; until then by the title the server saved of it, else by its
// topic (pages.md, *A page stays where you left it*; L259). A Markdown
// page's bar shows its first heading as its title, its path and its
// version (pages.md, *A Markdown file is a page*).

/// The words of the page's app bar on the phone, in its order.
List<String> phoneBarWords(WidgetTester tester) =>
    wordsIn(tester, inPage(find.byType(PhoneAppBar)));

/// The threads page, a Markdown page at [file], which the server draws as
/// [drawn], its first heading, [heading], the title it saved, at v1.
FakeBackend markdownBackend({
  required String file,
  required String drawn,
  required String heading,
}) => PagesPage.backend(
  row: AgentPage(
    id: PagesPage.id,
    project: Projects.herdr.id,
    topic: 'threads',
    chat: PagesPage.chat.id,
    file: file,
    latestVersion: 1,
    title: heading,
    openedAt: DateTime(2026, 11, 6, 13, 58),
  ),
  view: AgentPageView(page: PagesPage.id, version: 1, file: drawn),
);

/// Opens the page from its card in the chat on the phone, and waits out
/// what that moves.
Future<void> openOnPhone(WidgetTester tester) async {
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
}

void main() {
  group(
    'Given the decisions page, whose title the server saved as How a decision opens, in Design pages on the desktop,',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(title: 'How a decision opens'),
        );
        web = FakePageWeb();
      });

      testWidgets(
        'when it opens in the panel and its page has told no title of its own yet, '
        'then its bar names it How a decision opens, in Design pages, at v1.',
        (tester) async {
          await startWithPage(tester, backend, web);

          await openPageIn(tester);

          expect(barWords(tester).take(3), [
            'How a decision opens',
            'Design pages',
            'v1',
          ]);
        },
      );

      testWidgets(
        'when it opens in the panel and its page then tells its own title, Decisions, round 2, '
        'then its bar names it Decisions, round 2.',
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          web.shown.tellsTitle('Decisions, round 2');
          await letPageSettle(tester);

          expect(barWords(tester).first, 'Decisions, round 2');
        },
      );
    },
  );

  testWidgets(
    'Given the decisions page with no title saved, whose page tells none, in Design pages on the desktop, '
    'when it opens in the panel, '
    'then its bar names it by its topic, Decisions page.',
    (tester) async {
      await startWithPage(tester, PagesPage.backend(), FakePageWeb());

      await openPageIn(tester);

      expect(barWords(tester).first, 'Decisions page');
    },
  );

  group(
    'Given the decisions page open in the panel, its v1 titled Decisions, round 1 by its page, and its v2 Decisions, round 2, each load taking 300 ms,',
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend();
        web = FakePageWeb()
          ..titles.addAll({1: 'Decisions, round 1', 2: 'Decisions, round 2'})
          ..loadTakes = const Duration(milliseconds: 300);
      });

      testWidgets(
        'when v2 is published and loads beside v1, '
        "then each frame's bar names it Decisions, round 1 until v2 takes v1's place, then Decisions, round 2.",
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPageIn(tester);

          backend.publishPage(PagesPage.id, PagesPage.v2);
          final titles = await eachFrame(
            tester,
            const Duration(milliseconds: 600),
            () => '${barWords(tester).first} (${web.surfaces.length - 1})',
          );
          await letPageSettle(tester);

          // Each title, and how many views were made after v1's by then.
          expect(titles.toSet(), {
            'Decisions, round 1 (1)',
            'Decisions, round 2 (1)',
          });
          expect(titles.last, 'Decisions, round 2 (1)');
        },
      );
    },
  );

  testWidgets(
    'Given the threads page, docs/features/threads.md, a Markdown page whose first heading, Threads, the server saved as its title, in Design pages on the desktop, '
    'when it opens docked in the panel, '
    'then its bar reads Threads, Design pages, threads.md whole, then docs/features, which gives way first, and v1, in that order.',
    (tester) async {
      await startWithPage(
        tester,
        markdownBackend(
          file: 'docs/features/threads.md',
          drawn: 'docs/features/threads.md.html',
          heading: 'Threads',
        ),
        FakePageWeb(),
      );

      await openPageIn(tester);

      expect(barWords(tester).take(5), [
        'Threads',
        'Design pages',
        'threads.md',
        // Cut in its middle where the docked bar has no room for it whole.
        startsWith('d'),
        'v1',
      ]);
    },
  );

  testWidgets(
    'Given the decisions page, whose title the server saved as How a decision opens, its card in Design pages on the phone, '
    'when it opens from its card and its page then tells its own title, Decisions, round 2, '
    'then its app bar names it Decisions, round 2, over v1 and Design pages.',
    (tester) async {
      final web = FakePageWeb();
      await startPhoneWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(title: 'How a decision opens'),
        ),
        web,
      );
      await openOnPhone(tester);

      web.shown.tellsTitle('Decisions, round 2');
      await letPageSettle(tester);

      expect(phoneBarWords(tester).take(2), [
        'Decisions, round 2',
        'v1 · Design pages',
      ]);
    },
  );

  testWidgets(
    'Given the threads page, docs/features/threads.md, a Markdown page whose first heading, Threads, the server saved as its title, its card in Design pages on the phone, '
    'when it opens from its card, '
    'then its app bar names it Threads, over its path, v1 and Design pages.',
    (tester) async {
      await startPhoneWithPage(
        tester,
        markdownBackend(
          file: 'docs/features/threads.md',
          drawn: 'docs/features/threads.md.html',
          heading: 'Threads',
        ),
        FakePageWeb(),
      );

      await openOnPhone(tester);

      expect(phoneBarWords(tester).take(2), [
        'Threads',
        'docs/features/threads.md · v1 · Design pages',
      ]);
    },
  );
}
