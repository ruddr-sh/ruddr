import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart'
    show BoxDraft, DraftPlace;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/mentions.dart' show MentionRow;
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyphs;

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/handed_view.dart' show closeRuddr;
import '../support/issue_posted.dart' show closesSheet, opensPost, sheetHolds;
import '../support/motion.dart' show settle;
import '../support/semantics.dart';
import 'answer_lost_test.dart' show builds;
import 'formatted_composer_test.dart' show Look, charsOfSpan, looksOf;
import 'notes_test.dart' show noteCard, titles;
import 'post_issue_pictures_test.dart' show PostedNotes, issue41;
import 'post_issue_test.dart';

// What you change in Post as an issue is kept by its note until the issue is
// posted (A702), as every box's words are, and its Text is the message box:
// its Markdown and its keys, with nothing GitHub doesn't take from here.

/// The Title and the Text the sheet's tests change your first note's to.
const title = 'Native fidelity';
const text = 'And its shadows.';

/// Where the server keeps what you change of the issue of note [id].
DraftPlace issueAt(String id) => DraftPlace.app('issue of:$id');

/// Writes [title] and [text] in the sheet open.
Future<void> writeIssue(
  WidgetTester tester, {
  required String title,
  required String text,
}) async {
  await tester.enterText(fieldOf('Title'), title);
  await tester.enterText(fieldOf('Text'), text);
  await settle(tester);
}

/// What the sheet open has in its Title and its Text.
({String title, String text}) issueRead(WidgetTester tester) => (
  title: tester.widget<EditableText>(fieldOf('Title')).controller.text,
  text: tester.widget<EditableText>(fieldOf('Text')).controller.text,
);

/// The pause passes after which what's in a box goes to the server.
Future<void> isKept(WidgetTester tester) async {
  await tester.pump(draftPause);
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given your first note's Post as an issue open, its Title changed to Native fidelity and its Text to And its shadows.,",
    () {
      late FakeBackend backend;

      setUp(() => backend = kestrelsNotes(kestrelOnGitHub));

      Future<void> given(WidgetTester tester) async {
        await openNotes(tester, backend);
        await opensPost(tester, fidelityCard);
        await writeIssue(tester, title: title, text: text);
      }

      testWidgets('when Cancel is clicked and it is opened again, '
          'then it holds both.', (tester) async {
        await given(tester);

        await closesSheet(tester);
        await opensPost(tester, fidelityCard);

        expect(issueRead(tester), (title: title, text: text));
      });

      testWidgets('when Escape is pressed and it is opened again, '
          'then it holds both.', (tester) async {
        await given(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        final open = postSheet.evaluate().length;
        await opensPost(tester, fidelityCard);

        expect(
          (open: open, holds: issueRead(tester)),
          (open: 0, holds: (title: title, text: text)),
        );
      });

      testWidgets('when you click outside it and it is opened again, '
          'then it holds both.', (tester) async {
        await given(tester);

        await tester.tapAt(const Offset(4, 4));
        await settle(tester);
        final open = postSheet.evaluate().length;
        await opensPost(tester, fidelityCard);

        expect(
          (open: open, holds: issueRead(tester)),
          (open: 0, holds: (title: title, text: text)),
        );
      });

      testWidgets('when you quit Ruddr and open it again, '
          'then it holds both.', (tester) async {
        await given(tester);

        await closeRuddr(tester);
        await openNotes(tester, backend);
        await opensPost(tester, fidelityCard);

        expect(issueRead(tester), (title: title, text: text));
      });

      testWidgets('when Post is clicked and GitHub takes it, '
          'then the server keeps nothing of it.', (tester) async {
        await given(tester);
        await isKept(tester);

        await tester.tap(post);
        await settle(tester);
        await isKept(tester);

        expect(backend.postedIssues, [(fidelity.id, title: title, body: text)]);
        expect(backend.boxDrafts.heldAt(issueAt(fidelity.id)), isNull);
      });

      testWidgets(
        'when GitHub refuses it, Cancel is clicked and it is opened again, '
        'then it holds both.',
        (tester) async {
          backend.issueRefusal = 'Issues are disabled for this repository.';
          await given(tester);

          await tester.tap(post);
          await settle(tester);
          await closesSheet(tester);
          await opensPost(tester, fidelityCard);

          expect(issueRead(tester), (title: title, text: text));
        },
      );
    },
  );

  testWidgets(
    'Given Post as an issue open on the PC on a note with a picture, its Title changed to Native fidelity and its Text to And its shadows., '
    'when it is posted from your phone, '
    'then both are the note\'s again, with nothing of what went.',
    (tester) async {
      final backend = PostedNotes(
        Projects.kestrel,
        'Its chip [image 1] stays red.',
        pictures: 1,
      );
      await openNotes(
        tester,
        backend,
        overrides: builds(backend, app: 1300, server: 1300),
      );
      await opensPost(tester, noteCard('Retry chip'));
      await writeIssue(tester, title: title, text: text);
      await isKept(tester);

      backend.boxDrafts.write(issueAt(PostedNotes.noteId), BoxDraft.none);
      await settle(tester);

      expect(issueRead(tester), (
        title: 'Retry chip',
        text: 'Its chip stays red.',
      ));
    },
  );

  testWidgets(
    'Given the issue of a note with a picture changed and posted, the note still there, '
    'when its Post as an issue is opened again, '
    'then it starts from the note, with nothing of what went.',
    (tester) async {
      final backend = PostedNotes(
        Projects.kestrel,
        'Its chip [image 1] stays red.',
        pictures: 1,
      );
      await openNotes(
        tester,
        backend,
        overrides: builds(backend, app: 1300, server: 1300),
      );
      await opensPost(tester, noteCard('Retry chip'));
      await writeIssue(tester, title: title, text: text);
      await tester.tap(post);
      await settle(tester);

      await opensPost(tester, noteCard('Retry chip'));

      expect(issueRead(tester), (
        title: 'Retry chip',
        text: 'Its chip stays red.\n\n$issue41',
      ));
    },
  );

  group(
    'Given the issue of a note with a picture changed to Native fidelity and And its shadows. and posted, GitHub slow to take it, and its sheet closed and opened again,',
    () {
      late PostedNotes backend;
      late Completer<void> answer;

      setUp(
        () => backend = PostedNotes(
          Projects.kestrel,
          'Its chip [image 1] stays red.',
          pictures: 1,
        ),
      );

      Future<void> given(WidgetTester tester) async {
        // Made in the test's own zone, where its frames run.
        answer = Completer<void>();
        backend.issuePostHeld = answer.future;
        await openNotes(
          tester,
          backend,
          overrides: builds(backend, app: 1300, server: 1300),
        );
        await opensPost(tester, noteCard('Retry chip'));
        await writeIssue(tester, title: title, text: text);
        await tester.tap(post);
        await settle(tester);
        await closesSheet(tester);
        await opensPost(tester, noteCard('Retry chip'));
      }

      Future<void> gitHubTakesIt(WidgetTester tester) async {
        answer.complete();
        await deliver(tester);
        await settle(tester);
      }

      testWidgets(
        'when Its corners is typed in its Title, and And its corners. in its Text, '
        'then both hold still, reading what went.',
        (tester) async {
          await given(tester);

          await writeIssue(
            tester,
            title: 'Its corners',
            text: 'And its corners.',
          );

          expect(issueRead(tester), (title: title, text: text));
        },
      );

      testWidgets(
        'when Post is clicked in it again, and GitHub takes the first, '
        'then one issue is made, and the sheet closes.',
        (tester) async {
          await given(tester);

          await tester.tap(post);
          await settle(tester);
          await gitHubTakesIt(tester);

          expect(backend.postedIssues, [
            (PostedNotes.noteId, title: title, body: text),
          ]);
          expect(postSheet, findsNothing);
        },
      );

      testWidgets(
        'when GitHub refuses it, and Its corners is typed in its Title, '
        'then it says why, and holds that Title, and the Text as it went.',
        (tester) async {
          await given(tester);
          backend.issueRefusal = 'Issues are disabled for this repository.';

          answer.complete();
          await deliver(tester);
          await settle(tester);
          await tester.enterText(fieldOf('Title'), 'Its corners');
          await settle(tester);

          expect(
            sheetHolds(
              tester,
              says: 'Issues are disabled for this repository.',
            ),
            (title: 'Its corners', text: text, says: true),
          );
        },
      );

      testWidgets(
        'when GitHub refuses it, And its corners. is typed in its Text, and Post is clicked again, '
        'then it goes with that Text, under the Title it had.',
        (tester) async {
          await given(tester);
          backend.issueRefusal = 'Issues are disabled for this repository.';

          answer.complete();
          await deliver(tester);
          await settle(tester);
          backend.issueRefusal = null;
          await tester.enterText(fieldOf('Text'), 'And its corners.');
          await settle(tester);
          await tester.tap(post);
          await settle(tester);

          expect(backend.postedIssues, [
            (PostedNotes.noteId, title: title, body: text),
            (PostedNotes.noteId, title: title, body: 'And its corners.'),
          ]);
        },
      );

      testWidgets('when GitHub takes it, and it is opened once more, '
          'then it starts from the note.', (tester) async {
        await given(tester);

        await gitHubTakesIt(tester);
        await opensPost(tester, noteCard('Retry chip'));

        expect(issueRead(tester), (
          title: 'Retry chip',
          text: 'Its chip stays red.\n\n$issue41',
        ));
      });

      testWidgets(
        'when its Title is changed to Its corners on your phone, GitHub takes the first, and it is opened once more, '
        'then it holds that Title, and the Text as it went.',
        (tester) async {
          await given(tester);
          await isKept(tester);
          final at = issueAt(PostedNotes.noteId);
          final BoxDraft(text: words, :extra) = backend.boxDrafts
              .heldAt(at)!
              .box;

          backend.boxDrafts.write(
            at,
            BoxDraft(text: words, title: 'Its corners', extra: extra),
          );
          await settle(tester);
          await gitHubTakesIt(tester);
          await opensPost(tester, noteCard('Retry chip'));

          expect(issueRead(tester), (title: 'Its corners', text: text));
        },
      );
    },
  );

  group(
    'Given the issue of your first note, which has no picture, changed to Native fidelity and And its shadows. and posted, GitHub slow to take it, and its sheet closed,',
    () {
      late FakeBackend backend;
      late Completer<void> answer;

      setUp(() => backend = kestrelsNotes(kestrelOnGitHub));

      Future<void> given(WidgetTester tester) async {
        // Made in the test's own zone, where its frames run.
        answer = Completer<void>();
        backend.issuePostHeld = answer.future;
        await openNotes(tester, backend);
        await opensPost(tester, fidelityCard);
        await writeIssue(tester, title: title, text: text);
        await tester.tap(post);
        await settle(tester);
        await closesSheet(tester);
      }

      testWidgets(
        'when it is opened again, Its corners typed in its Title, and GitHub takes it, '
        'then the issue is as it went, the note is gone, and the sheet closes.',
        (tester) async {
          await given(tester);

          await opensPost(tester, fidelityCard);
          await tester.enterText(fieldOf('Title'), 'Its corners');
          await settle(tester);
          answer.complete();
          await deliver(tester);
          await settle(tester);

          expect(backend.postedIssues, [
            (fidelity.id, title: title, body: text),
          ]);
          expect(titles(tester), isNot(contains(fidelity.title)));
          expect(postSheet, findsNothing);
        },
      );

      testWidgets(
        'when you go to its Decisions and back to its Notes, open it again, and type Its corners in its Title, '
        'then it holds still, reading what went.',
        (tester) async {
          await given(tester);

          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.decisions,
          );
          await settle(tester);
          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.notes,
          );
          await settle(tester);
          await opensPost(tester, fidelityCard);
          await tester.enterText(fieldOf('Title'), 'Its corners');
          await settle(tester);

          expect(issueRead(tester), (title: title, text: text));
        },
      );
    },
  );

  group("Given your first note's Post as an issue open,", () {
    late FakeBackend backend;

    setUp(() => backend = kestrelsNotes(kestrelOnGitHub));

    // In a desktop window, whose Enter sends from a box that has it so.
    Future<void> given(WidgetTester tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      await settle(tester);
      await opensPost(tester, fidelityCard);
    }

    testWidgets(
      'when its Title alone is changed to Native fidelity, and you quit Ruddr and open it again, '
      "then its Title is that, and its Text the note's.",
      (tester) async {
        await given(tester);

        await tester.enterText(fieldOf('Title'), title);
        await settle(tester);
        await closeRuddr(tester);
        await given(tester);

        expect(issueRead(tester), (title: title, text: fidelity.text));
      },
    );

    testWidgets(
      'when its Title is emptied, Cancel clicked and it is opened again, '
      "then its Title is empty, and its Text the note's.",
      (tester) async {
        await given(tester);

        await tester.enterText(fieldOf('Title'), '');
        await settle(tester);
        await closesSheet(tester);
        await opensPost(tester, fidelityCard);

        expect(issueRead(tester), (title: '', text: fidelity.text));
      },
    );

    testWidgets(
      'when its Text is emptied, Cancel clicked and it is opened again, '
      "then its Text is empty, and its Title the note's.",
      (tester) async {
        await given(tester);

        await tester.enterText(fieldOf('Text'), '');
        await settle(tester);
        await closesSheet(tester);
        await opensPost(tester, fidelityCard);

        expect(issueRead(tester), (title: fidelity.title, text: ''));
      },
    );

    testWidgets('when both are emptied, and you quit Ruddr and open it again, '
        'then both are empty.', (tester) async {
      await given(tester);

      await writeIssue(tester, title: '', text: '');
      await closeRuddr(tester);
      await given(tester);

      expect(issueRead(tester), (title: '', text: ''));
    });

    testWidgets('when its Title is changed to Native fidelity and back, '
        'then the server keeps nothing of it.', (tester) async {
      await given(tester);

      await tester.enterText(fieldOf('Title'), title);
      await isKept(tester);
      await tester.enterText(fieldOf('Title'), fidelity.title);
      await isKept(tester);

      expect(backend.boxDrafts.heldAt(issueAt(fidelity.id)), isNull);
    });

    testWidgets(
      'when And its shadows. is written in its Text and Ctrl+Enter pressed, '
      'then the issue is posted with it, and the note goes.',
      (tester) async {
        await given(tester);

        await tester.enterText(fieldOf('Text'), text);
        await ctrlEnter(tester);
        await settle(tester);

        expect(backend.postedIssues, [
          (fidelity.id, title: fidelity.title, body: text),
        ]);
        expect(titles(tester), isNot(contains(fidelity.title)));
      },
    );

    testWidgets(
      'when Native fidelity is written in its Title and Ctrl+Enter pressed there, '
      'then the issue is posted under it.',
      (tester) async {
        await given(tester);

        await tester.enterText(fieldOf('Title'), title);
        await ctrlEnter(tester);
        await settle(tester);

        expect(backend.postedIssues, [
          (fidelity.id, title: title, body: fidelity.text),
        ]);
      },
    );

    testWidgets('when Enter is pressed in its Text, '
        'then nothing is posted, and the sheet stays.', (tester) async {
      await given(tester);

      await tester.showKeyboard(fieldOf('Text'));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);

      expect(
        (
          posted: backend.postedIssues.length,
          open: postSheet.evaluate().length,
        ),
        (posted: 0, open: 1),
      );
    });

    testWidgets('when "Go with **B**." is written in its Text, '
        'then B is drawn bold as you write it.', (tester) async {
      await given(tester);

      await tester.enterText(fieldOf('Text'), 'Go with **B**.');
      await settle(tester);

      final field = fieldOf('Text');
      expect(
        looksOf(
          charsOfSpan(
            tester.state<EditableTextState>(field).renderEditable.text!,
          ),
          muted: Palette.of(tester.element(field)).ink4,
        )[Look.bold],
        [(10, 'B')],
      );
    });

    testWidgets('when @ is written in its Text, '
        'then it lists no agent.', (tester) async {
      await given(tester);

      await tester.enterText(fieldOf('Text'), '@');
      await settle(tester);

      expect(find.byType(MentionRow), findsNothing);
    });

    testWidgets('when its Text is clicked, '
        'then it has no clip to put a picture in with.', (tester) async {
      await given(tester);

      await tester.tap(fieldOf('Text'));
      await settle(tester);

      expect(
        find.descendant(of: postSheet, matching: findGlyph(Glyphs.clip)),
        findsNothing,
      );
    });
  });
}
