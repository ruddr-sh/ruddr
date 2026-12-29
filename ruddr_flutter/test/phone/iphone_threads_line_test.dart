import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

import '../shell/files_markdown_test.dart' show threadsDoc;
import '../shell/page_threads_wait_test.dart'
    show inSheet, openProjectsThreads, projectsPageUnheld, sheetNone;
import '../support/decision_panel.dart' show wordsIn;
import '../support/files_fixtures.dart' show openInTree;
import '../support/keys.dart' show findTip;
import '../support/pages.dart';
import '../support/same_threads.dart' show anySheet;
import '../support/semantics.dart' show readsSemantics;
import '../support/threads.dart';
import 'files_markdown_test.dart' show docBackend;
import 'files_test.dart' show inFileScreen, showFilesOnPhone;

// An iPhone's long press notes what it's on, on a page, rather than select
// the word there, so its Threads with no note says what selects one (A582).

void main() {
  readsSemantics();

  testWidgets(
    "Given Design pages on an iPhone, kestrel's Projects page with no notes, "
    'when the page and its Threads open, '
    'then the sheet says how to pin a note, and what selects a word.',
    (tester) async {
      await startPhoneWithPage(tester, projectsPageUnheld(), FakePageWeb());

      await openProjectsThreads(tester, Duration.zero);
      await letPageSettle(tester);

      expect(
        inSheet(find.text('$sheetNone Double-tap a word to select it.')),
        1,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "Given threads.md open in kestrel's Files on an iPhone, drawn as its page, with no note on it, "
    'when its Threads is opened, '
    'then the sheet says how to pin a note, and what selects a word.',
    (tester) async {
      await showFilesOnPhone(tester, docBackend([threadsDoc]));
      await openInTree(tester, ['docs', 'features', 'threads.md']);

      await tapThenSettle(tester, inFileScreen(findTip('Threads')));

      expect(
        wordsIn(tester, anySheet).last,
        '$sheetNone Double-tap a word to select it.',
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
