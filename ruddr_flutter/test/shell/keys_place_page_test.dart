import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_composer.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/app.dart';
import '../support/images.dart' show GivenImages, pasteWithCtrlV, searchScreen;
import '../support/keys.dart';
import '../support/keys_place.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'begun_stays_test.dart' show ruleStands;
import 'page_notes_test.dart' show noteTheRule;

/// Where you write in the chat.
final _chatField = find.descendant(
  of: find.byType(ChatComposer),
  matching: find.byType(EditableText),
);

/// Opens the decisions page beside Design pages, showing [shows], in a
/// window 1280 wide, on [backend], drawn on [web].
Future<void> _showPageBeside(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web, {
  required PageShows shows,
  List<Override> overrides = const [],
}) async {
  await startWithPage(
    tester,
    backend,
    web,
    frame: FakeFrame(),
    size: besideWindow,
    overrides: overrides,
  );
  await openPageIn(tester, shows: shows);
}

void main() {
  group(
    "Given a note begun on a page's question beside its chat, with your cursor after its first word,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PagesPage.backend(questions: [PagesPage.p9]));

      Future<void> begin(WidgetTester tester) async {
        await _showPageBeside(
          tester,
          backend,
          FakePageWeb(),
          shows: PageQuestionShows(PagesPage.p9.id),
        );
        await writeIn(
          tester,
          inPage(find.byType(EditableText)),
          'Keep the thumb',
          cursor: 4,
        );
      }

      testWidgets(
        "when the window narrows to a phone's width, "
        'then the page stands in front, the keys and your cursor in your note.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await letPageSettle(tester);

          expect(find.byType(PageScreen), findsOneWidget);
          expect(boxWithKeys(tester), (
            of: BoxOf.page,
            words: 'Keep the thumb',
            cursor: 4,
          ));
        },
      );

      testWidgets(
        "when the window narrows to a phone's width and Enter is pressed at once, "
        'then your note goes on the question, and nothing to the chat.',
        (tester) async {
          await begin(tester);

          await resizeNow(tester, narrowWindow);
          await pressKey(tester, LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(
            [
              for (final (question, entry) in backend.decided)
                (question, entry.text),
            ],
            [(PagesPage.p9.id, 'Keep the thumb')],
          );
          expect(backend.sent, isEmpty);
        },
      );

      testWidgets(
        "when the window narrows to a phone's width and widens back, "
        'then the page stands beside its chat, the keys and your cursor in your note.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await letPageSettle(tester);
          await resizeTo(tester, besideWindow);
          await letPageSettle(tester);

          expect(_chatField.hitTestable(), findsOneWidget);
          expect(boxWithKeys(tester), (
            of: BoxOf.page,
            words: 'Keep the thumb',
            cursor: 4,
          ));
        },
      );
    },
  );

  testWidgets(
    'Given a note begun on a page beside its chat, '
    "when the window narrows to a phone's width and Enter is pressed at once, "
    'then the page stands in front, and nothing goes to the chat.',
    (tester) async {
      final backend = PagesPage.backend();
      final web = FakePageWeb();
      await _showPageBeside(tester, backend, web, shows: const PageList());
      await noteTheRule(tester, web);
      await writeIn(
        tester,
        inPage(find.byType(EditableText)),
        'Name the rule',
        cursor: 4,
      );

      await resizeNow(tester, narrowWindow);
      await pressKey(tester, LogicalKeyboardKey.enter);
      await letPageSettle(tester);

      expect(find.byType(PageScreen), findsOneWidget);
      expect(backend.sent, isEmpty);
    },
  );

  group(
    "Given a note begun on a page's rule beside its chat, a picture and your cursor after its first word,",
    () {
      late FakePageWeb web;

      setUp(() => web = FakePageWeb());

      Future<void> begin(WidgetTester tester) async {
        await _showPageBeside(
          tester,
          PagesPage.backend(),
          web,
          shows: const PageList(),
          overrides: [GivenImages(clipboard: searchScreen()).override],
        );
        await noteTheRule(tester, web);
        await writeIn(
          tester,
          inPage(find.byType(EditableText)),
          'Name the rule',
          cursor: 4,
        );
        await pasteWithCtrlV(tester);
      }

      testWidgets(
        "when the window narrows to a phone's width and you type on, "
        'then your note is open on the rule, what you typed at your cursor.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await letPageSettle(tester);
          ruleStands(web);
          await letPageSettle(tester);
          await typeWord(tester, 'only ');

          expect(
            (
              box: boxDrawnWithKeys(tester),
              on: web.shown.layers.last.ring?.path,
            ),
            (
              box: (of: BoxOf.page, draws: 'Name <1> only the rule'),
              on: PagesPage.rulePath,
            ),
          );
        },
      );

      testWidgets(
        "when the window narrows to a phone's width, widens back and you type on, "
        'then your note is open on the rule, what you typed at your cursor.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, narrowWindow);
          await letPageSettle(tester);
          ruleStands(web);
          await letPageSettle(tester);
          await resizeTo(tester, besideWindow);
          await letPageSettle(tester);
          ruleStands(web);
          await letPageSettle(tester);
          await typeWord(tester, 'only ');

          expect(
            (
              box: boxDrawnWithKeys(tester),
              on: web.shown.layers.last.ring?.path,
            ),
            (
              box: (of: BoxOf.page, draws: 'Name <1> only the rule'),
              on: PagesPage.rulePath,
            ),
          );
        },
      );

      testWidgets(
        'when the window narrows to half a screen and you type on, '
        'then your note is open on the rule, what you typed at your cursor.',
        (tester) async {
          await begin(tester);

          await resizeTo(tester, halfWindow);
          await letPageSettle(tester);
          await typeWord(tester, 'only ');

          expect(
            (
              box: boxDrawnWithKeys(tester),
              on: web.shown.layers.last.ring?.path,
            ),
            (
              box: (of: BoxOf.page, draws: 'Name <1> only the rule'),
              on: PagesPage.rulePath,
            ),
          );
        },
      );
    },
  );
}
