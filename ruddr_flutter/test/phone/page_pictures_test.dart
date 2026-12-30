import 'package:flutter_test/flutter_test.dart';

import '../shell/markdown_page_changes_test.dart' show markdownPage;
import '../support/app.dart' show showChat;
import '../support/descendant.dart';
import '../support/diagrams.dart' show drawnDiagrams;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_typing.dart' show tapInHead;
import '../support/read_page.dart';
import '../support/readme_page.dart';
import '../support/semantics.dart' show readsSemantics;

// What a Markdown page draws among its words on the phone (docs.md, *You type into
// the page*; A764), beside the desktop's page_pictures_read_test.dart: all of it in
// the page's width, and a drawing wider than it scrolled by a finger.

/// A Mermaid block wider than the phone.
const _long =
    '```mermaid\n'
    'flowchart LR\n'
    '  gauge[The gauge at the slipway] --> log[(The log of the harbor)]\n'
    '  log --> chart[The chart of the year] --> master[The harbor master]\n'
    '```\n';

/// Opens a page that reads [text] on the phone, the pictures of the gauge's README
/// beside it.
Future<void> _open(WidgetTester tester, String text) async {
  final backend = markdownPage(v1: text);
  putBesidePage(backend);
  await startPhoneWithPage(tester, backend, FakePageWeb());
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets("Given a gauge's README on the phone, its pictures beside it, "
      'when it is opened, '
      "then its logo, its badges and its dial stand in the page's width.", (
    tester,
  ) async {
    await _open(tester, readme);

    final page = tester.getRect(drawnPage);
    final pictures = [
      ...picturesOfRead(tester, 'The gauge'),
      ...picturesOfRead(tester, badges),
      ...picturesOfRead(tester, dialed),
    ];
    expect(pictures, hasLength(5));
    expect([
      for (final picture in pictures)
        if (picture.left < page.left || picture.right > page.right) picture,
    ], isEmpty);
  });

  group(
    'Given a page on the phone with a picture alone under its words, its file not beside it,',
    () {
      const text = 'The slipway is open.\n\n![pier](pier.png)\n';
      final name = descendant(
        of: drawnPage,
        matching: find.textContaining('pier', findRichText: true),
      );

      testWidgets('when it is opened, '
          "then the picture's name stands in its place.", (tester) async {
        await _open(tester, text);

        expect(name, findsOneWidget);
      });

      testWidgets('when its pen is tapped, '
          "then the picture's name stands in its place.", (tester) async {
        await _open(tester, text);

        await tapInHead(tester, 'Edit');

        expect(name, findsOneWidget);
      });
    },
  );

  testWidgets('Given a page on the phone with a Mermaid drawing wider than it, '
      'when a finger drags the drawing to the left, '
      'then the drawing goes with it, and the page stays.', (tester) async {
    await _open(tester, '$_long\n${berthsTo(40)}\n');
    final drawing = descendant(of: drawnPage, matching: drawnDiagrams);
    final stood = tester.getTopLeft(drawing);

    await tester.dragFrom(
      Offset(tester.getCenter(drawnPage).dx, tester.getCenter(drawing).dy),
      const Offset(-120, 0),
    );
    await letPageSettle(tester);

    expect(tester.getTopLeft(drawing).dx, lessThan(stood.dx));
    expect(depthOfRead(tester), 0);
  });
}
