import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/app.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_margin_test.dart' show webWith;
import 'review_agent_notes_test.dart' show coordinatingChats;

// One agent, one name in a page's threads (L454; L520): its own note is
// headed as its replies are, by what its agent is named everywhere, in the
// page's margin and in the phone's sheet.

/// The page with its agent's own note on the rule n4 is on, and its reply
/// under it.
FakeBackend agentNoteBackend() => PagesPage.backend(
  chats: coordinatingChats,
  row: PagesPage.page.copyWith(seenVersion: 1),
  questions: [PagesPage.p9],
  view: AgentPageView(
    page: PagesPage.id,
    version: 1,
    file: PagesPage.file,
    thread: [
      PageEntry(
        kind: PageEntryKind.agentNote,
        at: DateTime(2026, 11, 6, 14, 30),
        id: 'n4',
        note: 'n4',
        byChat: PagesPage.chat.id,
        words: 'This rule holds on the phone too.',
        version: 1,
        path: '#rules > li:nth-child(1)',
        text: "A decision opens from its chat's card.",
        address: '#d-card',
      ),
      PageEntry(
        kind: PageEntryKind.reply,
        at: DateTime(2026, 11, 6, 14, 31),
        id: 'n5',
        note: 'n4',
        words: 'Drawn there in v2.',
      ),
    ],
  ),
);

/// The heads in [within] that name Design pages over words of its.
Finder headsIn(Finder within) => find.descendant(
  of: within,
  matching: find.textContaining(RegExp('^Design pages · ')),
);

void main() {
  readsSemantics();

  testWidgets(
    'Given Design pages coordinating its member "reviewer", its page given the window, its agent\'s own note on a rule and its reply under it, '
    "when its threads stand beside it and the note's is opened, "
    'then the note and the reply are both headed Design pages, by its chat\'s name (L539).',
    (tester) async {
      await startWithPage(tester, agentNoteBackend(), webWith());
      await openPageExpanded(tester);
      await openThreads(tester);
      final card = inPage(
        find.bySemanticsLabel(RegExp("^Design pages's note on ")),
      );

      await tester.tap(card);
      await letPageSettle(tester);

      expect(headsIn(card), findsNWidgets(2));
    },
  );

  testWidgets(
    'Given Design pages coordinating its member "reviewer", its page open on the phone, its agent\'s own note on a rule and its reply under it, '
    "when the note's thread is opened from the sheet's list, "
    'then the note and the reply are both headed Design pages, by its chat\'s name (L539).',
    (tester) async {
      await startPhoneWithPage(
        tester,
        agentNoteBackend(),
        webWith(n4: const Rect.fromLTWH(24, 30, 300, 22)),
      );
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);
      await backToTheList(tester);

      await tester.tap(
        find.descendant(
          of: theSheet,
          matching: find.textContaining('This rule holds on the phone too.'),
        ),
      );
      await letPageSettle(tester);

      expect(headsIn(theSheet), findsNWidgets(2));
    },
  );
}
