import 'dart:convert' show utf8;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/app.dart' show composerField;
import '../support/chat_find.dart' show chatFindWords;
import '../support/files_fixtures.dart'
    show CodeFiles, openFileInFiles, showFilesOn;
import '../support/keys.dart' show pressKey;
import '../support/page_find.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/read_page.dart';
import '../support/type_in_page.dart' show caretInRead, retypeRead;
import 'files_markdown_test.dart' show berthsDoc, filesBackend;
import 'markdown_page_changes_test.dart'
    show markdownDrawn, markdownFile, markdownPage;

// Find on a page the app draws (docs.md, *You type into the page*; A756): the Find
// of a check's log, over the page's top right, which Ctrl+F opens once you last
// clicked in the page.

/// Opens a page of [count] berths, each a paragraph, beside Design pages, and
/// clicks its first.
Future<FakeBackend> _clickBerths(
  WidgetTester tester, {
  required int count,
}) async {
  final backend = markdownPage(v1: '${berthsTo(count)}\n');
  await startWithPage(tester, backend, FakePageWeb());
  await openPageIn(tester);
  await clickRead(tester, berth(1), 'boat');
  return backend;
}

/// The same page of 120 berths read halfway down, its Find looking for [words] from
/// there; and how far down it stood as that opened.
Future<({FakeBackend backend, int stood})> _findFromHalfway(
  WidgetTester tester,
  String words,
) async {
  final backend = await _clickBerths(tester, count: 120);
  await readDownTo(tester, endOfRead(tester) / 2);
  final stood = depthOfRead(tester);
  await _pressFind(tester);
  await findOnPage(tester, words);
  return (backend: backend, stood: stood);
}

Future<void> _pressFind(WidgetTester tester) async {
  await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
  await letPageSettle(tester);
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await pressKey(tester, key);
  await letPageSettle(tester);
}

void main() {
  group('Given a page of 120 berths beside its chat, its first clicked,', () {
    testWidgets('when Ctrl+F is pressed, '
        "then the cursor is in the page's own Find.", (tester) async {
      await _clickBerths(tester, count: 120);

      await _pressFind(tester);

      expect(pageFindHasKeys(tester), isTrue);
    });

    testWidgets("when the chat's box is clicked and Ctrl+F is pressed, "
        "then the chat's Find opens, and none over a page.", (tester) async {
      await _clickBerths(tester, count: 120);
      await tester.tap(composerField);
      await letPageSettle(tester);

      await _pressFind(tester);

      expect(chatFindWords, findsOneWidget);
      expect(pageFind, findsNothing);
    });

    testWidgets('when its Find looks for berth 90, '
        'then that berth is in sight, the one of one that it found.', (
      tester,
    ) async {
      await _clickBerths(tester, count: 120);
      await _pressFind(tester);

      await findOnPage(tester, 'berth 90');

      expect(
        (
          says: pageFindSays(tester),
          on: foundOnPage(tester),
          inSight: isReadInSight(tester, berth(90)),
        ),
        (says: '1 of 1', on: berth(90), inSight: true),
      );
    });

    testWidgets('when its Find looks for boat and ↓ is pressed twice, '
        'then it is on the third berth of all.', (tester) async {
      await _clickBerths(tester, count: 120);
      await _pressFind(tester);
      await findOnPage(tester, 'boat');

      await _press(tester, LogicalKeyboardKey.arrowDown);
      await _press(tester, LogicalKeyboardKey.arrowDown);

      expect(
        (says: pageFindSays(tester), on: foundOnPage(tester)),
        (says: '3 of 120', on: berth(3)),
      );
    });

    testWidgets(
      'when its Find is shut on the berths with a 9 in their number, and opened again, '
      'then it says how many it finds.',
      (tester) async {
        await _clickBerths(tester, count: 120);
        await _pressFind(tester);
        await findOnPage(tester, '9');
        await _press(tester, LogicalKeyboardKey.escape);

        await _pressFind(tester);

        expect(pageFindSays(tester), endsWith(' of 21'));
      },
    );

    testWidgets('when its Find looks for ferry, which no berth says, '
        'then it says so, and the page stays at its first berth.', (
      tester,
    ) async {
      await _clickBerths(tester, count: 120);
      await _pressFind(tester);

      await findOnPage(tester, 'ferry');

      expect(
        (says: pageFindSays(tester), read: firstRead(tester)),
        (says: 'No results', read: berth(1)),
      );
    });

    testWidgets(
      'when its Find is open, berth 2 is clicked and Escape is pressed, '
      'then the Find goes.',
      (tester) async {
        await _clickBerths(tester, count: 120);
        await _pressFind(tester);
        await clickRead(tester, berth(2), 'takes');

        await _press(tester, LogicalKeyboardKey.escape);

        expect(pageFind, findsNothing);
      },
    );
  });

  group(
    'Given a page of 120 berths beside its chat, read halfway down, its Find taken up from there to berth 37,',
    () {
      testWidgets('when Escape is pressed, '
          'then the page stands where it was read before.', (tester) async {
        final (backend: _, :stood) = await _findFromHalfway(tester, 'berth 37');

        await _press(tester, LogicalKeyboardKey.escape);

        expect(depthOfRead(tester), stood);
      });

      testWidgets('when Enter is pressed, '
          'then the Find goes, and the page stays at berth 37.', (
        tester,
      ) async {
        await _findFromHalfway(tester, 'berth 37');

        await _press(tester, LogicalKeyboardKey.enter);

        expect(pageFind, findsNothing);
        expect(isReadInSight(tester, berth(37)), isTrue);
      });
    },
  );

  testWidgets(
    'Given a page of 120 berths beside its chat, read halfway down, its Find looking for boat, '
    'when a version with two berths more is published, '
    'then it counts them, and the page stays where it was read.',
    (tester) async {
      final (:backend, stood: _) = await _findFromHalfway(tester, 'boat');
      final read = firstRead(tester);

      backend
        ..setPageFile(
          PagesPage.id,
          2,
          markdownFile,
          utf8.encode('${berthsTo(122)}\n'),
        )
        ..publishPage(
          PagesPage.id,
          const AgentPageView(
            page: PagesPage.id,
            version: 2,
            file: markdownDrawn,
          ),
        );
      await letPageSettle(tester);

      expect(
        (of: pageFindSays(tester)?.split(' of ').last, read: firstRead(tester)),
        (of: '122', read: read),
      );
    },
  );

  testWidgets(
    'Given a page in Edit, its Find open on the ferry, which one paragraph of it says, '
    "when that paragraph's words are erased with Backspace, "
    'then its Find has no results any more.',
    (tester) async {
      const ferry = 'The ferry leaves at ten.';
      final backend = markdownPage(v1: '$ferry\n\n${berth(1)}\n');
      await startWithPage(tester, backend, FakePageWeb());
      await openPageIn(tester);
      await tester.tap(inLiveHead(find.text('Edit')));
      await letPageSettle(tester);
      await caretInRead(tester, ferry);
      await _pressFind(tester);
      await findOnPage(tester, 'ferry');
      final before = pageFindSays(tester);

      await retypeRead(tester, ferry, '');

      expect(
        (before: before, after: pageFindSays(tester)),
        (before: '1 of 1', after: 'No results'),
      );
    },
  );

  testWidgets(
    "Given threads.md, a page of 120 berths, in kestrel's Files, as it reads, "
    'when its first berth is clicked and Ctrl+F is pressed, '
    "then the cursor is in the page's own Find.",
    (tester) async {
      await showFilesOn(tester, filesBackend([berthsDoc]), FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      await clickRead(tester, berth(1), 'boat');
      await _pressFind(tester);

      expect(pageFindHasKeys(tester), isTrue);
    },
  );
}
