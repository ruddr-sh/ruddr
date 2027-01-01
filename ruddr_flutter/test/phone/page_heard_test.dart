import 'package:flutter/widgets.dart' show TextSelection;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/files_markdown_test.dart' show cardOf;
import '../support/app.dart' show showChat;
import '../support/files_fixtures.dart';
import '../support/page_field.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_typing.dart';
import '../support/semantics.dart';
import 'files_markdown_go_test.dart'
    show notedBackend, readme, readmeNote, readmeParagraph, sessionsEnd;
import 'files_test.dart' show inFileSheet, showFilesOnPhone;
import 'page_notes_test.dart' show inSheet;

// What a screen reader hears of a Markdown page on the phone (docs.md, *You type
// into the page*; A761): the same as on the desktop, as you read it and as you type
// in it, a note opening in the sheet.

/// Design pages' Markdown page, with your note on its list's first item, open on the
/// phone.
Future<void> _openNoted(WidgetTester tester) async {
  await startPhoneWithPage(
    tester,
    MarkdownPage.backend(view: MarkdownPage.v1WithNote),
    FakePageWeb(),
  );
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
}

/// All that a screen reader hears with [words] in it.
List<String> _heardWith(String words) => [
  for (final label in screenReaderLabels())
    if (label.contains(words)) label,
];

void main() {
  readsSemantics();

  group("Given Design pages' Markdown page with your note on an item,", () {
    testWidgets('when it opens on the phone, '
        'then its heading and its items are heard by what they are.', (
      tester,
    ) async {
      await _openNoted(tester);

      expect(
        screenReaderLabels(),
        containsAllInOrder([
          'Heading 1\nDecisions',
          "Item 1 of 2\nThe card opens the decision: a decision opens from its chat's card.",
          'Item 2 of 2\nNeeds you is what blocks: waiting decisions sit there.',
        ]),
      );
    });

    testWidgets('when a screen reader opens the note from that item, '
        'then its thread comes up in the sheet.', (tester) async {
      await _openNoted(tester);
      final door = screenReaderLabels().singleWhere(
        (label) => label.startsWith('Your note on '),
      );

      await doByName(tester, door);
      await letPageSettle(tester);

      expect(
        (
          thread: inSheet(
            find.bySemanticsLabel('Back to the threads'),
          ).evaluate().length,
          words: inSheet(
            find.textContaining('Say the row in Needs you too.'),
          ).evaluate().length,
        ),
        (thread: 1, words: 1),
      );
    });
  });

  testWidgets(
    "Given kestrel's Files on the phone holding README.md, a Markdown file, and your note on its lines 12 to 14, "
    'when a screen reader opens the note from its paragraph, '
    'then its thread comes up in the sheet.',
    (tester) async {
      await showFilesOnPhone(
        tester,
        notedBackend(readme, readmeNote),
        web: FakePageWeb(),
      );
      await openInTree(tester, ['README.md']);
      await letPageSettle(tester);

      await doByName(tester, readmeNote.called);
      await letPageSettle(tester);

      expect(inFileSheet(cardOf(readmeNote)), findsOne);
    },
  );

  group(
    "Given kestrel's Files on the phone holding README.md, a Markdown file,",
    () {
      late FakeBackend backend;

      setUp(() => backend = notedBackend(readme, readmeNote));

      testWidgets('when it opens as its page, '
          'then its second paragraph is heard once.', (tester) async {
        await showFilesOnPhone(tester, backend, web: FakePageWeb());

        await openInTree(tester, ['README.md']);
        await letPageSettle(tester);

        expect(_heardWith(readmeParagraph.first), hasLength(1));
      });

      testWidgets('when it opens at its line 81, in its lines, '
          'then that line is heard once.', (tester) async {
        await showFilesOnPhone(tester, backend, web: FakePageWeb());

        await openFileInFilesAt(tester, 'README.md', 81);

        expect(_heardWith(sessionsEnd), hasLength(1));
      });
    },
  );

  testWidgets(
    'Given a Markdown page of a heading and a list of two on the phone, its pen on, '
    "when a screen reader presses the list's second item, "
    'then it is the field with the keys, by its place and its own words, the caret at their start.',
    (tester) async {
      await readOnPhone(
        tester,
        '# Tides\n\n- Read the gauge\n- Sound the bar\n',
      );
      await tapInHead(tester, 'Edit');

      await doByName(tester, 'Item 2 of 2');
      await letPageSettle(tester);

      expect(heardField(), (
        name: 'Item 2 of 2',
        holds: 'Sound the bar',
        at: const TextSelection.collapsed(offset: 0),
      ));
    },
  );

  testWidgets('Given a word of a page selected by a finger on the phone, '
      'when Bold is tapped in the row over the keyboard, '
      'then Bold on is said.', (tester) async {
    const tide = 'High water comes late today.';
    await readOnPhone(tester, '# Tides\n\n$tide\n');
    await writeWithPen(tester, tide);
    await touchOn(
      tester,
      letterDrawn(tester, tide, tide.indexOf('ate')).center,
      times: 2,
    );
    tester.takeAnnouncements();

    await tapKey(tester, 'Bold');

    expect(
      [for (final each in tester.takeAnnouncements()) each.message],
      ['Bold on'],
    );
  });
}
