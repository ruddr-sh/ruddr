import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../shell/page_note_images_test.dart'
    show
        darkScreen,
        lineOf,
        lineSaying,
        noteWithScreens,
        screen,
        withLine,
        yourWords;
import '../shell/page_pane_test.dart' show threadOn;
import '../support/app.dart';
import '../support/images.dart';
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_notes_test.dart' show inSheet, n1OnPhone, n4OnPhone;

// A page's notes take images on the phone as on the desktop (S191): its
// reply's box, in the page's sheet, attaches one with its clip, and the
// note's thread there draws it under your words.

/// Opens Design pages on the phone over [backend], the clip picking
/// [picked], then the decisions page from its card; takes the sheet to its
/// list and opens n4's thread from its row.
Future<void> openN4(
  WidgetTester tester,
  FakeBackend backend, {
  required YourImage picked,
}) async {
  await startPhoneWithPage(
    tester,
    backend,
    webWith(n4: n4OnPhone, n1: n1OnPhone),
    overrides: [
      GivenImages(files: [picked]).override,
    ],
  );
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await backToTheList(tester);
  await tester.tap(n4Row);
  await letPageSettle(tester);
}

/// Writes [words] in the sheet's note box, attaches the clip's pick after
/// them and taps Send, and waits out what that moves.
Future<void> sendWithClip(WidgetTester tester, String words) async {
  await tester.enterText(inSheet(find.byType(EditableText)), words);
  await tester.pump();
  await tester.tap(inSheet(find.bySemanticsLabel('Attach an image')));
  await tester.pump();
  await tester.pump();
  await tester.tap(inSheet(find.bySemanticsLabel('Send')));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given Design pages open on the phone, the decisions page with your open note n4, the clip picking a screenshot,",
    () {
      late FakeBackend backend;
      final screen = searchScreen();

      setUp(() => backend = marginBackend());

      testWidgets(
        "when Like this is written in n4's box, its clip tapped and Send tapped, "
        "then n4's thread shows your words, and the screenshot under them.",
        (tester) async {
          await openN4(
            tester,
            backend,
            picked: YourImage(name: 'search-today.png', bytes: screen),
          );

          await sendWithClip(tester, 'Like this');

          expect(
            (
              words: find
                  .descendant(
                    of: threadOn(PagesPage.n4.text!),
                    matching: yourWords('Like this'),
                  )
                  .evaluate()
                  .length,
              screen: imageOf(
                screen,
                within: threadOn(PagesPage.n4.text!),
              ).evaluate().length,
            ),
            (words: 1, screen: 1),
          );
        },
      );

      testWidgets(
        "when Like this is written in n4's box, its clip tapped and Send tapped, "
        "then the server keeps the screenshot with Design pages' images, by its name, and your write in n4 names it after your words, the space after it kept.",
        (tester) async {
          await openN4(
            tester,
            backend,
            picked: YourImage(name: 'search-today.png', bytes: screen),
          );

          await sendWithClip(tester, 'Like this');

          expect(backend.sentImages, [
            (
              PagesPage.chat.id,
              YourImage(name: 'search-today.png', bytes: screen),
            ),
          ]);
          final (_, entry) = backend.pageNotes.single;
          expect(
            (entry.note, entry.words, entry.images.length),
            ('n4', 'Like this [image 1] ', 1),
          );
        },
      );
    },
  );

  group(
    "Given your note on the rule carrying the screenshot and its dark twin, its line in Design pages after the page's card, on the phone,",
    () {
      late FakeBackend backend;

      setUp(() => backend = withLine(lineOf(noteWithScreens)));

      testWidgets('when Design pages opens, '
          'then its line shows both screenshots, under its words.', (
        tester,
      ) async {
        await startPhoneWithPage(tester, backend, FakePageWeb());
        await showChat(tester, PagesPage.chat.id);
        await settle(tester);

        final line = lineSaying('Your note on Decisions page');
        final words = tester
            .getBottomLeft(find.text('Your note on Decisions page'))
            .dy;
        expect(
          (
            screen:
                tester.getTopLeft(imageOf(screen, within: line)).dy >= words,
            dark:
                tester.getTopLeft(imageOf(darkScreen, within: line)).dy >=
                words,
          ),
          (screen: true, dark: true),
        );
      });
    },
  );
}
