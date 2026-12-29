import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import '../phone/note_images_test.dart' show openNotesOnPhone;
import '../phone/projects_test.dart' show tapAndSettle;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import 'answer_lost_test.dart' show builds;
import 'note_images_test.dart' show picture, pictureId;
import 'notes_test.dart' show noteCard, textField;
import 'post_issue_test.dart';

// A note with a picture that you post as an issue keeps its picture (A618),
// on the desktop and on the phone: GitHub takes none, so the picture's marker
// stays out of what's posted, the sheet says it stays, and so does the note,
// the issue's page after its words. And what you type while the sheet still
// reads is yours.

const pictureStays = 'Its picture stays in the note: GitHub takes none.';
const picturesStayed = 'Its pictures stay in the note: GitHub takes none.';
const issue41 = 'https://github.com/ruddr-sh/ruddr/issues/41';

/// [on], on GitHub, with one note, Retry chip, reading [text], which carries
/// [pictures] pictures (mechanics only).
class PostedNotes extends FakeBackend {
  PostedNotes(Project on, String text, {required int pictures, this.words})
    : super(
        chats: ChatState.atRest,
        projects: [
          for (final each in ProjectState.projects)
            each.id == on.id
                ? Project(
                    id: on.id,
                    name: on.name,
                    folder: on.folder,
                    palette: on.palette,
                    gitHub: 'ruddr-sh/ruddr',
                  )
                : each,
        ],
        notes: {
          on.id: [
            Note(
              id: noteId,
              project: on.id,
              title: 'Retry chip',
              text: text,
              images: [
                for (var at = 0; at < pictures; at++)
                  NoteImage.kept('$at-$pictureId'),
              ],
            ),
          ],
        },
        noteImages: {
          for (var at = 0; at < pictures; at++)
            (noteId, '$at-$pictureId'): picture,
        },
      );

  static const noteId = 'e1a2b3c4-5d6e-4f70-8a9b-0c1d2e3f4a18';

  /// What it waits for before it says what GitHub gets of words, when set.
  final Future<void>? words;

  @override
  Future<String> gitHubWords(ProjectId project, String said) async {
    await words;
    return super.gitHubWords(project, said);
  }

  /// What the note reads on the server, and how many pictures it has there.
  Future<({String reads, int pictures})> note(Project on) async {
    final note = (await notes(on.id)).single;
    return (reads: note.text, pictures: noteImagesOf(noteId).length);
  }
}

/// What the sheet's [field] holds.
String held(WidgetTester tester, String field) =>
    tester.widget<EditableText>(fieldOf(field)).controller.text;

/// How many times the sheet reads [words].
int says(String words) => find
    .descendant(of: postSheet, matching: find.text(words))
    .evaluate()
    .length;

/// Opens kestrel's Notes on the desktop, and Post as an issue on its note.
Future<void> openSheet(WidgetTester tester, PostedNotes backend) async {
  await openNotes(
    tester,
    backend,
    overrides: builds(backend, app: 1300, server: 1300),
  );
  await openPost(tester, noteCard('Retry chip'));
}

/// Opens Larch's Notes on the phone, and Post as an issue on its note.
Future<void> openSheetOnPhone(WidgetTester tester, PostedNotes backend) async {
  await openNotesOnPhone(
    tester,
    backend,
    overrides: builds(backend, app: 1300, server: 1300),
  );
  await tapAndSettle(tester, textField(noteCard('Retry chip')));
  await tapAndSettle(
    tester,
    actionIn(noteCard('Retry chip'), 'Post as an issue'),
  );
}

void main() {
  readsSemantics();

  group("Given kestrel's Notes on the desktop, on GitHub,", () {
    testWidgets(
      'when Post as an issue opens on a note that reads "Its chip [image 1] stays red.", '
      'then its Text reads "Its chip stays red.", and it says the picture stays.',
      (tester) async {
        await openSheet(
          tester,
          PostedNotes(
            Projects.kestrel,
            'Its chip [image 1] stays red.',
            pictures: 1,
          ),
        );

        expect(
          (held(tester, 'Text'), says(pictureStays)),
          ('Its chip stays red.', 1),
        );
      },
    );

    testWidgets(
      'when Post as an issue opens on a note of two pictures, each on a line of its own between its words, '
      'then its Text has no line of theirs, and it says the pictures stay.',
      (tester) async {
        await openSheet(
          tester,
          PostedNotes(
            Projects.kestrel,
            'It stays red:\n[image 1]\n[image 2]\nOn Mondays.',
            pictures: 2,
          ),
        );

        expect(
          (held(tester, 'Text'), says(picturesStayed)),
          ('It stays red:\nOn Mondays.', 1),
        );
      },
    );

    testWidgets(
      'when a note that reads "Its chip [image 1] stays red." is posted, '
      "then it stays with its picture, the issue's page after its words.",
      (tester) async {
        final backend = PostedNotes(
          Projects.kestrel,
          'Its chip [image 1] stays red.',
          pictures: 1,
        );
        await openSheet(tester, backend);

        await tester.tap(post);
        await settle(tester);

        expect(
          (
            server: await backend.note(Projects.kestrel),
            sheet: postSheet.evaluate().length,
            shows: find
                .textContaining(issue41, findRichText: true)
                .evaluate()
                .isNotEmpty,
          ),
          (
            server: (
              reads: 'Its chip [image 1] stays red.\n\n$issue41',
              pictures: 1,
            ),
            sheet: 0,
            shows: true,
          ),
        );
      },
    );

    testWidgets(
      'when GitHub refuses a note with a picture that you post, '
      'then the note is as it was, and the sheet still says its picture stays.',
      (tester) async {
        final backend = PostedNotes(
          Projects.kestrel,
          'Its chip [image 1] stays red.',
          pictures: 1,
        )..issueRefusal = 'Issues are disabled for this repository.';
        await openSheet(tester, backend);

        await tester.tap(post);
        await settle(tester);

        expect(
          (await backend.note(Projects.kestrel), says(pictureStays)),
          ((reads: 'Its chip [image 1] stays red.', pictures: 1), 1),
        );
      },
    );

    testWidgets('when Post as an issue opens on a note with no picture, '
        'then it says nothing of one.', (tester) async {
      await openSheet(
        tester,
        PostedNotes(Projects.kestrel, 'It stays red.', pictures: 0),
      );

      expect((says(pictureStays), says(picturesStayed)), (0, 0));
    });

    testWidgets(
      'when Post as an issue opens on a note that reads "See [image 1], and more (as [image 2]).", '
      'then its Text reads "See, and more (as).".',
      (tester) async {
        await openSheet(
          tester,
          PostedNotes(
            Projects.kestrel,
            'See [image 1], and more (as [image 2]).',
            pictures: 2,
          ),
        );

        expect(held(tester, 'Text'), 'See, and more (as).');
      },
    );
  });

  group(
    "Given Post as an issue open on kestrel's note on a file on the desktop, and the server yet to say what GitHub gets,",
    () {
      Future<(PostedNotes, Completer<void>)> given(WidgetTester tester) async {
        final said = Completer<void>();
        final backend = PostedNotes(
          Projects.kestrel,
          'See #/work/spare/a.dart',
          pictures: 0,
          words: said.future,
        );
        await openSheet(tester, backend);
        return (backend, said);
      }

      testWidgets('when a title is typed, and the server says it, '
          "then the title stays, and the Text is the note's.", (tester) async {
        final (_, said) = await given(tester);

        await tester.enterText(fieldOf('Title'), 'The chip stays red');
        await tester.pump();
        said.complete();
        await deliver(tester);
        await settle(tester);

        expect(
          (title: held(tester, 'Title'), text: held(tester, 'Text')),
          (title: 'The chip stays red', text: 'See `a.dart`'),
        );
      });

      testWidgets(
        'when a title is typed, Post is clicked, and the server says it, '
        "then the issue has the note's words.",
        (tester) async {
          final (backend, said) = await given(tester);

          await tester.enterText(fieldOf('Title'), 'The chip stays red');
          await tester.pump();
          await tester.tap(post);
          await tester.pump();
          said.complete();
          await deliver(tester);
          await settle(tester);

          expect(backend.postedIssues, [
            (
              PostedNotes.noteId,
              title: 'The chip stays red',
              body: 'See `a.dart`',
            ),
          ]);
        },
      );

      testWidgets(
        'when a title is typed, Post is clicked, then Cancel, and the server says it, '
        'then nothing is posted.',
        (tester) async {
          final (backend, said) = await given(tester);

          await tester.enterText(fieldOf('Title'), 'The chip stays red');
          await tester.pump();
          await tester.tap(post);
          await tester.pump();
          await tester.tap(
            find.descendant(of: postSheet, matching: find.text('Cancel')),
          );
          await settle(tester);
          said.complete();
          await deliver(tester);
          await settle(tester);

          expect(backend.postedIssues, isEmpty);
        },
      );
    },
  );

  group("Given Larch's Notes on the phone, on GitHub,", () {
    testWidgets(
      'when a note of a picture alone is posted, '
      "then its Text was empty, its sheet said the picture stays, and the note stays with it, the issue's page under it.",
      (tester) async {
        final backend = PostedNotes(Projects.larch, '[image 1]', pictures: 1);
        await openSheetOnPhone(tester, backend);

        final text = held(tester, 'Text');
        final said = says(pictureStays);
        await tester.tap(post);
        await settle(tester);

        expect(
          (text: text, said: said, note: await backend.note(Projects.larch)),
          (
            text: '',
            said: 1,
            note: (reads: '[image 1]\n\n$issue41', pictures: 1),
          ),
        );
      },
    );

    testWidgets(
      'when a title is typed on a note that names a file, before the server says what GitHub gets, '
      'then the title stays.',
      (tester) async {
        final said = Completer<void>();
        final backend = PostedNotes(
          Projects.larch,
          'See #/home/you/larch/lib/a.dart',
          pictures: 0,
          words: said.future,
        );
        await openSheetOnPhone(tester, backend);

        await tester.enterText(fieldOf('Title'), 'The chip stays red');
        await tester.pump();
        said.complete();
        await deliver(tester);
        await settle(tester);

        expect(held(tester, 'Title'), 'The chip stays red');
      },
    );
  });
}
