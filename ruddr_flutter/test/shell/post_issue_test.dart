import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/post_issue.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

import '../phone/note_images_test.dart' show openNotesOnPhone;
import '../phone/projects_test.dart' show tapAndSettle;
import '../support/app.dart';
import '../support/buttons.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/folder_named.dart' show noteOnGitHub;
import '../support/motion.dart';
import '../support/semantics.dart';
import 'copy_test.dart' show aMouse, click;
import 'note_undo_test.dart' show toastWords;
import 'notes_test.dart' show noteCard, textField, titles;

// A note goes to GitHub as a new issue, through Post as an issue (github.md,
// *A note as an issue*; design page 25's post state), where its project has
// a repository on GitHub.

/// kestrel, its repository on GitHub `ruddr-sh/ruddr`.
final kestrelOnGitHub = Project(
  id: Projects.kestrel.id,
  name: Projects.kestrel.name,
  folder: Projects.kestrel.folder,
  palette: Projects.kestrel.palette,
  gitHub: 'ruddr-sh/ruddr',
);

/// kestrel with no repository on GitHub.
final kestrelOffGitHub = Project(
  id: Projects.kestrel.id,
  name: Projects.kestrel.name,
  folder: Projects.kestrel.folder,
  palette: Projects.kestrel.palette,
);

/// Your first note in kestrel.
final fidelity = NotesState.notes.first;

/// The chats at rest, kestrel as [project], with your three notes.
FakeBackend kestrelsNotes(Project project) => FakeBackend(
  chats: ChatState.atRest,
  projects: [
    for (final each in ProjectState.projects)
      each.id == project.id ? project : each,
  ],
  notes: {Projects.kestrel.id: NotesState.notes},
);

/// Starts the app on [backend] in a desktop window and shows kestrel's Notes.
Future<void> openNotes(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, overrides: overrides);
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
  await settle(tester);
}

/// The card of your first note.
final fidelityCard = noteCard(fidelity.title);

/// The action labelled [label] of the note [card] finds.
Finder actionIn(Finder card, String label) => find.descendant(
  of: card,
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == label,
  ),
);

/// The note's actions' tips, as they stand from its start to its end.
List<String> actionsOf(WidgetTester tester, Finder card) {
  final tips = [
    for (final tip in tester.widgetList<Tip>(
      find.descendant(of: card, matching: find.byType(Tip)),
    ))
      (tip.tip!, tester.getRect(find.byWidget(tip)).left),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (message, _) in tips) message];
}

/// Post as an issue's sheet, its fields, and its Post.
Finder get postSheet => find.byType(PostIssueSheet);
Finder fieldOf(String label) => find.descendant(
  of: find.descendant(of: postSheet, matching: find.bySemanticsLabel(label)),
  matching: find.byType(EditableText),
);
Finder get post => find.descendant(
  of: postSheet,
  matching: find.byWidgetPredicate(
    (widget) => widget is Button && widget.label == 'Post',
  ),
);

/// Opens the note [card] finds and clicks its Post as an issue.
Future<void> openPost(WidgetTester tester, Finder card) async {
  final mouse = await aMouse(tester);
  await click(tester, mouse, textField(card));
  await settle(tester);
  await click(tester, mouse, actionIn(card, 'Post as an issue'));
  await settle(tester);
}

/// What the sheet's Title and its Text hold.
({String title, String text}) _fieldsRead(WidgetTester tester) => (
  title: tester.widget<EditableText>(fieldOf('Title')).controller.text,
  text: tester.widget<EditableText>(fieldOf('Text')).controller.text,
);

/// How many times the sheet says that the repository takes no issues.
int _refusals(WidgetTester tester) => find
    .descendant(
      of: postSheet,
      matching: find.text('Issues are disabled for this repository.'),
    )
    .evaluate()
    .length;

/// Opens Larch's note titled [title] on the phone, and its Post as an issue.
Future<void> _openPostOnPhone(
  WidgetTester tester,
  FakeBackend backend,
  String title,
) async {
  await openNotesOnPhone(tester, backend);
  await tapAndSettle(tester, textField(noteCard(title)));
  await tapAndSettle(tester, actionIn(noteCard(title), 'Post as an issue'));
}

void main() {
  readsSemantics();

  group('Given kestrel on GitHub, with your three notes,', () {
    testWidgets(
      'when the pointer rests on your first note, '
      'then Copy, Send to an agent, Post as an issue, Move to another project and Delete show in that order (S501).',
      (tester) async {
        await openNotes(tester, kestrelsNotes(kestrelOnGitHub));
        final mouse = await aMouse(tester);

        await mouse.moveTo(tester.getCenter(fidelityCard));
        await settle(tester);

        expect(actionsOf(tester, fidelityCard), [
          'Copy',
          'Send to an agent',
          'Post as an issue',
          'Move to another project',
          'Delete',
        ]);
      },
    );

    testWidgets("when you click your first note's Post as an issue, "
        "then its sheet's Post stands on the ink with round ends, as Send.", (
      tester,
    ) async {
      await openNotes(tester, kestrelsNotes(kestrelOnGitHub));

      await openPost(tester, fidelityCard);

      expect(faceOf(tester, post), inkFace(paletteOf(tester, post)));
    });

    testWidgets("when you click your first note's Post as an issue, "
        'then its sheet says where it goes, as you.', (tester) async {
      await openNotes(tester, kestrelsNotes(kestrelOnGitHub));

      await openPost(tester, fidelityCard);

      expect(
        find.descendant(
          of: postSheet,
          matching: find.text(
            "One new issue, to ruddr, as you. GitHub tells the repository's watchers.",
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets("when you click your first note's Post as an issue, "
        "then its Title is the note's, and its Text its words.", (
      tester,
    ) async {
      await openNotes(tester, kestrelsNotes(kestrelOnGitHub));

      await openPost(tester, fidelityCard);

      expect(
        [
          tester.widget<EditableText>(fieldOf('Title')).controller.text,
          tester.widget<EditableText>(fieldOf('Text')).controller.text,
        ],
        [fidelity.title, fidelity.text],
      );
    });

    testWidgets('when you change its title and click Post, '
        'then the server posts the issue as you wrote it.', (tester) async {
      final backend = kestrelsNotes(kestrelOnGitHub);
      await openNotes(tester, backend);

      await openPost(tester, fidelityCard);
      await tester.enterText(fieldOf('Title'), 'Native fidelity');
      await tester.tap(post);
      await settle(tester);

      expect(backend.postedIssues, [
        (fidelity.id, title: 'Native fidelity', body: fidelity.text),
      ]);
    });

    testWidgets('when you click Post, '
        'then the sheet closes and the note goes from Notes.', (tester) async {
      await openNotes(tester, kestrelsNotes(kestrelOnGitHub));

      await openPost(tester, fidelityCard);
      await tester.tap(post);
      await settle(tester);

      expect((postSheet.evaluate().length, titles(tester).length), (0, 2));
    });

    testWidgets('when you click Post, '
        'then its toast names issue #41, its title, and Open.', (tester) async {
      await openNotes(tester, kestrelsNotes(kestrelOnGitHub));

      await openPost(tester, fidelityCard);
      await tester.tap(post);
      await settle(tester);

      expect(toastWords(tester), [
        'Posted as issue #41',
        fidelity.title,
        'Open',
      ]);
    });

    testWidgets('when you title it "Keep `--berth` on restart" and click Post, '
        "then its toast names the issue's title without its backticks.", (
      tester,
    ) async {
      await openNotes(tester, kestrelsNotes(kestrelOnGitHub));

      await openPost(tester, fidelityCard);
      await tester.enterText(fieldOf('Title'), 'Keep `--berth` on restart');
      await tester.tap(post);
      await settle(tester);

      expect(toastWords(tester), [
        'Posted as issue #41',
        'Keep --berth on restart',
        'Open',
      ]);
    });

    testWidgets(
      'when you click Post, and type in its Title and its Text while GitHub is slow to answer, '
      'then both hold still, reading what went.',
      (tester) async {
        final answer = Completer<void>();
        final backend = kestrelsNotes(kestrelOnGitHub)
          ..issuePostHeld = answer.future;
        await openNotes(tester, backend);

        await openPost(tester, fidelityCard);
        await tester.tap(post);
        await tester.pump();
        await tester.enterText(fieldOf('Title'), 'Native fidelity');
        await tester.enterText(fieldOf('Text'), 'And its shadows.');
        await tester.pump();
        final held = _fieldsRead(tester);
        answer.complete();
        await settle(tester);

        expect(held, (title: fidelity.title, text: fidelity.text));
      },
    );

    testWidgets(
      'when GitHub is slow to refuse the issue you post, and you type in its Title and its Text once its sheet says why, '
      'then both take your words again.',
      (tester) async {
        final answer = Completer<void>();
        final backend = kestrelsNotes(kestrelOnGitHub)
          ..issuePostHeld = answer.future
          ..issueRefusal = 'Issues are disabled for this repository.';
        await openNotes(tester, backend);

        await openPost(tester, fidelityCard);
        await tester.tap(post);
        await tester.pump();
        final before = _refusals(tester);
        answer.complete();
        await settle(tester);
        final said = _refusals(tester);
        await tester.enterText(fieldOf('Title'), 'Native fidelity');
        await tester.enterText(fieldOf('Text'), 'And its shadows.');
        await tester.pump();

        expect(
          (before: before, said: said, fields: _fieldsRead(tester)),
          (
            before: 0,
            said: 1,
            fields: (title: 'Native fidelity', text: 'And its shadows.'),
          ),
        );
      },
    );

    testWidgets('when GitHub refuses the issue, '
        'then the sheet stays open, saying why, and the note stays.', (
      tester,
    ) async {
      final backend = kestrelsNotes(kestrelOnGitHub)
        ..issueRefusal = 'Issues are disabled for this repository.';
      await openNotes(tester, backend);

      await openPost(tester, fidelityCard);
      await tester.tap(post);
      await settle(tester);

      expect(
        (
          find
              .descendant(
                of: postSheet,
                matching: find.text('Issues are disabled for this repository.'),
              )
              .evaluate()
              .length,
          titles(tester).length,
        ),
        (1, 3),
      );
    });
  });

  testWidgets(
    'Given kestrel with no repository on GitHub, with your three notes, '
    'when the pointer rests on your first note, '
    'then Copy, Send to an agent, Move to another project and Delete show, and no Post as an issue (S501).',
    (tester) async {
      await openNotes(tester, kestrelsNotes(kestrelOffGitHub));
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(fidelityCard));
      await settle(tester);

      expect(actionsOf(tester, fidelityCard), [
        'Copy',
        'Send to an agent',
        'Move to another project',
        'Delete',
      ]);
    },
  );

  group(
    "Given Larch's note \"Fix it\" on the phone, saying \"It stops at the third berth.\", its Post as an issue open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = noteOnGitHub(
          Projects.larch,
          title: 'Fix it',
          text: 'It stops at the third berth.',
        ),
      );

      testWidgets(
        'when you tap Post, and type in its Title and its Text while GitHub is slow to answer, '
        'then both hold still, reading what went.',
        (tester) async {
          final answer = Completer<void>();
          backend.issuePostHeld = answer.future;
          await _openPostOnPhone(tester, backend, 'Fix it');

          await tester.tap(post);
          await tester.pump();
          await tester.enterText(fieldOf('Title'), 'Fix the berth');
          await tester.enterText(fieldOf('Text'), 'And the fourth.');
          await tester.pump();
          final held = _fieldsRead(tester);
          answer.complete();
          await settle(tester);

          expect(held, (title: 'Fix it', text: 'It stops at the third berth.'));
        },
      );

      testWidgets(
        'when GitHub is slow to refuse the issue you post, and you type in its Title and its Text once its sheet says why, '
        'then both take your words again.',
        (tester) async {
          final answer = Completer<void>();
          backend
            ..issuePostHeld = answer.future
            ..issueRefusal = 'Issues are disabled for this repository.';
          await _openPostOnPhone(tester, backend, 'Fix it');

          await tester.tap(post);
          await tester.pump();
          final before = _refusals(tester);
          answer.complete();
          await settle(tester);
          final said = _refusals(tester);
          await tester.enterText(fieldOf('Title'), 'Fix the berth');
          await tester.enterText(fieldOf('Text'), 'And the fourth.');
          await tester.pump();

          expect(
            (before: before, said: said, fields: _fieldsRead(tester)),
            (
              before: 0,
              said: 1,
              fields: (title: 'Fix the berth', text: 'And the fourth.'),
            ),
          );
        },
      );
    },
  );
}
