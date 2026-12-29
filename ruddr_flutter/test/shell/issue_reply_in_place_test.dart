import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/draft_in_place.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart';

import '../support/drafts_in_place.dart';
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import 'issue_view_test.dart' show holdReply;

// Your reply to an issue edited where it waits (L727): its card turns into
// the box, and the issue's own isn't drawn meanwhile, at a glance and opened.

/// Your reply's card in the glance, and in the issue opened.
Finder get _inGlance => inGlance(find.byType(IssueReplyCard));
Finder get _inIssue => inIssue(find.byType(IssueReplyCard));

/// Clicks the pencil on your reply's [card].
Future<void> _edit(WidgetTester tester, Finder card) async {
  await tester.tap(buttonIn(card, 'Edit'));
  await waitOutMotion(tester);
}

/// What the box at the issue's foot holds; null while it isn't drawn.
String? _footHolds(WidgetTester tester) => tester
    .widgetList<EditableText>(
      find.descendant(
        of: find.byType(IssueBox),
        matching: find.byType(EditableText),
      ),
    )
    .map((field) => field.controller.text)
    .firstOrNull;

void main() {
  group(
    "Given harbor's #3410 at a glance, Docs pass's draft of your reply to it waiting for Post,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendWith([
          HarborPulls.glances[3410]!.replied(docsPassDraft),
        ]),
      );

      Future<void> open(WidgetTester tester) async {
        await startOnHarbor(tester, backend, window: tallWindow);
        await clickBadge(tester, 3410);
      }

      testWidgets(
        'when its ✎ is clicked, '
        "then its words stand in its card's box where they stood, and the issue's box isn't drawn (L727).",
        (tester) async {
          await open(tester);
          final stood = wordsAt(tester, _inGlance, 'Thanks for');

          await _edit(tester, _inGlance);

          expect(
            (
              holds: draftHolds(tester, _inGlance),
              stand: wordsAt(tester, _inGlance, 'Thanks for'),
              foot: _footHolds(tester),
            ),
            (holds: docsPassDraft.words, stand: stood, foot: null),
          );
        },
      );

      testWidgets(
        "when Is it in? waits in the issue's box, its ✎ is clicked, its words changed and Save clicked, "
        "then your reply reads them, and the issue's box is back with Is it in? (L727).",
        (tester) async {
          await open(tester);
          await tester.enterText(
            inGlance(find.byType(EditableText)),
            'Is it in?',
          );
          await waitOutMotion(tester);
          await _edit(tester, _inGlance);
          await writeInDraft(tester, _inGlance, 'It lands with #5690.');

          await pressInDraft(tester, _inGlance, DraftInPlace.saveLabel);
          await waitOutMotion(tester);

          expect(
            (
              reply: tester.widget<IssueReplyCard>(_inGlance).reply.words,
              editing: draftHolds(tester, _inGlance),
              foot: _footHolds(tester),
            ),
            (reply: 'It lands with #5690.', editing: null, foot: 'Is it in?'),
          );
        },
      );

      testWidgets(
        'when its ✎ is clicked, its words changed and Save clicked while the server takes them, '
        'then its card reads them meanwhile (L727).',
        (tester) async {
          await open(tester);
          await _edit(tester, _inGlance);
          await writeInDraft(tester, _inGlance, 'It lands with #5690.');
          holdReply(backend);

          await pressInDraft(tester, _inGlance, DraftInPlace.saveLabel);

          expect(
            (
              reads: find
                  .descendant(
                    of: _inGlance,
                    matching: find.textContaining(
                      'It lands with #5690.',
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
              editing: draftHolds(tester, _inGlance),
            ),
            (reads: 1, editing: null),
          );
        },
      );

      testWidgets(
        'when its ✎ is clicked, its words changed and Escape pressed, '
        "then your reply stands as it was, the glance still open (L727).",
        (tester) async {
          await open(tester);
          await _edit(tester, _inGlance);
          await writeInDraft(tester, _inGlance, 'Not this.');

          await pressKey(tester, LogicalKeyboardKey.escape);
          await waitOutMotion(tester);

          expect(
            (
              reply: tester.widget<IssueReplyCard>(_inGlance).reply.words,
              editing: draftHolds(tester, _inGlance),
              foot: _footHolds(tester),
            ),
            (reply: docsPassDraft.words, editing: null, foot: ''),
          );
        },
      );

      testWidgets(
        'when its ✎ is clicked, its words changed, ⤢ clicked, and Docs pass drafts it again, '
        "then yours stay in its card in the issue opened, and it says Docs pass changed the draft (L727).",
        (tester) async {
          await open(tester);
          await _edit(tester, _inGlance);
          await writeInDraft(tester, _inGlance, 'Mine, under database.');
          await clickInPlace(tester);

          backend.draftIssueReply(
            MadeUp.harbor.id,
            3410,
            'Thanks: the schema lands with #5690, today.',
            by: MadeUp.docsPass.id,
          );
          await waitOutMotion(tester);

          expect(
            (
              holds: draftHolds(tester, _inIssue),
              says: inDraftBox(
                _inIssue,
                find.text(DraftInPlace.changedLabel('Docs pass')),
              ).evaluate().length,
              foot: _footHolds(tester),
            ),
            (holds: 'Mine, under database.', says: 1, foot: null),
          );
        },
      );

      testWidgets(
        'when its ✎ is clicked, its words changed, and it is deleted from another device, '
        "then what you had changed waits in the issue's box (L727).",
        (tester) async {
          await open(tester);
          await _edit(tester, _inGlance);
          await writeInDraft(tester, _inGlance, 'Mine, under database.');

          await backend.discardIssueReply(MadeUp.harbor.id, 3410);
          await waitOutMotion(tester);
          // The issue's box is back before the card has gone.
          await waitOutMotion(tester);

          expect(
            (cards: _inGlance.evaluate().length, foot: _footHolds(tester)),
            (cards: 0, foot: 'Mine, under database.'),
          );
        },
      );

      testWidgets(
        'when its ✎ is clicked, nothing changed, Docs pass drafts it again, and that is deleted from another device, '
        "then the issue's box is empty (L727).",
        (tester) async {
          await open(tester);
          await _edit(tester, _inGlance);
          backend.draftIssueReply(
            MadeUp.harbor.id,
            3410,
            'Thanks: the schema lands with #5690, today.',
            by: MadeUp.docsPass.id,
          );
          await waitOutMotion(tester);

          await backend.discardIssueReply(MadeUp.harbor.id, 3410);
          await waitOutMotion(tester);

          expect(_footHolds(tester), '');
        },
      );
    },
  );
}
