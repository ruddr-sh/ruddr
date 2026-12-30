import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../shell/files_markdown_test.dart' show paragraph, threadsDoc;
import '../shell/markdown_page_changes_test.dart' show markdownPage;
import '../support/app.dart' show showChat;
import '../support/files_fixtures.dart' show openInTree;
import '../support/keys.dart' show pressKey;
import '../support/page_find.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/read_page.dart';
import 'files_markdown_test.dart' show docBackend;
import 'files_test.dart' show showFilesOnPhone;

// Find on a page the app draws, on the phone with a keyboard attached (docs.md, *You
// type into the page*; A756): Ctrl+F opens it once you last clicked or tapped in
// the page, as in the window.

const _ferry = 'It is in.';

/// Opens a page of the ferry's line on the phone.
Future<void> _openFerry(WidgetTester tester) async {
  await startPhoneWithPage(
    tester,
    markdownPage(v1: '$_ferry\n\n${berthsTo(60)}\n'),
    FakePageWeb(),
  );
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
}

Future<void> _pressFind(WidgetTester tester) async {
  await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
  await letPageSettle(tester);
}

void main() {
  group('Given a page on a phone with a keyboard attached,', () {
    testWidgets('when it is clicked and Ctrl+F is pressed, '
        "then the cursor is in the page's own Find.", (tester) async {
      await _openFerry(tester);

      await clickRead(tester, _ferry, 'in');
      await _pressFind(tester);

      expect(pageFindHasKeys(tester), isTrue);
    });

    testWidgets('when it is tapped and Ctrl+F is pressed, '
        "then the cursor is in the page's own Find.", (tester) async {
      await _openFerry(tester);

      await tester.tapAt(middleOfRead(tester, _ferry, 'in'));
      await letPageSettle(tester);
      await _pressFind(tester);

      expect(pageFindHasKeys(tester), isTrue);
    });

    testWidgets('when its Find is open and a finger drags the page, '
        'then the cursor stays in the Find.', (tester) async {
      await _openFerry(tester);
      await clickRead(tester, _ferry, 'in');
      await _pressFind(tester);

      await tester.drag(drawnPage, const Offset(0, -120));
      await letPageSettle(tester);

      expect(depthOfRead(tester), greaterThan(0));
      expect(pageFindHasKeys(tester), isTrue);
    });
  });

  testWidgets(
    "Given threads.md open in kestrel's Files on a phone with a keyboard attached, "
    'when its page is clicked and Ctrl+F is pressed, '
    "then the cursor is in the page's own Find.",
    (tester) async {
      await showFilesOnPhone(
        tester,
        docBackend([threadsDoc]),
        web: FakePageWeb(),
      );
      await openInTree(tester, ['docs', 'features', 'threads.md']);

      await clickRead(tester, paragraph, 'message');
      await _pressFind(tester);

      expect(pageFindHasKeys(tester), isTrue);
    },
  );
}
