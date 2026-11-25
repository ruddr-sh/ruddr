import 'dart:io';

import 'package:flutter/material.dart' show Tooltip;
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart' show ProviderContainer;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/flags_fold.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart';
import 'package:ruddr_flutter/src/shell/post_issue.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/buttons.dart';
import 'copy_test.dart' show aMouse, click;
import 'note_to_agent_test.dart' show rowOf, sendIn;
import 'note_undo_test.dart' show toastWords;
import 'notes_test.dart' show noteCard, textField, titles;
import 'projects_rail_test.dart' show projectView;

// A project's flags fold under your notes (flags.md; design page 25, A130):
// the flags its chats left, each a note's card with its chat's face and the
// unit it came from, folded as the state panel folds its Flags, with how
// many came since you last looked; and any note goes to GitHub as a new
// issue, through Post as an issue.

/// When you last opened herdr's flags: before the two newest came.
final flagsSeenAt = DateTime(2026, 11, 20, 13);

/// herdr, its repository on GitHub `ruddr-sh/ruddr`, its flags last opened
/// at [flagsSeenAt].
final herdrOnGitHub = Project(
  id: Projects.herdr.id,
  name: Projects.herdr.name,
  folder: Projects.herdr.folder,
  palette: Projects.herdr.palette,
  gitHub: 'ruddr-sh/ruddr',
  flagsSeenAt: flagsSeenAt,
);

/// Design pages' flag of 16:12, from L186: new.
final busyFlag = Note(
  id: 'f1',
  project: Projects.herdr.id,
  title: 'A busy chat redraws as it opens',
  text:
      'A chat that wrote more than a page while it was closed opens on the '
      "page the app kept, then redraws from the server's newest page.",
  updatedAt: DateTime(2026, 11, 20, 16, 12),
  by: NoteBy(ChatState.designPages.id, unit: 'L186'),
);

/// Design pages' flag of 13:34, from A116: new.
final folderFlag = Note(
  id: 'f2',
  project: Projects.herdr.id,
  title: "A folder that joins a chat's work later",
  text:
      'A folder its agent starts writing in later shows only in its line\'s '
      'count of folders, with no line of its own in the chat.',
  updatedAt: DateTime(2026, 11, 20, 13, 34),
  by: NoteBy(ChatState.designPages.id, unit: 'A116'),
);

/// Design pages' flag of 12:26, from L181: seen.
final numberFlag = Note(
  id: 'f3',
  project: Projects.herdr.id,
  title: "A chat by its number, on the phone's notification",
  text:
      'The phone\'s notification reads "chat 26" as written, since it\'s '
      'posted before the app can name the chat.',
  updatedAt: DateTime(2026, 11, 20, 12, 26),
  by: NoteBy(ChatState.designPages.id, unit: 'L181'),
);

/// Design pages' state, holding the three flags it filed.
final flaggingState = StateView(
  blocks: [
    for (final flag in [numberFlag, folderFlag, busyFlag])
      StateBlock(
        id: flag.id,
        title: flag.title,
        kind: StateKind.flag,
        changedAt: flag.updatedAt!,
        lines: [StateLine(version: 1, text: flag.text, at: flag.updatedAt!)],
      ),
  ],
);

/// The projects, herdr [project] among them.
List<Project> projectsWith(Project project) => [
  for (final each in ProjectState.projects)
    each.id == project.id ? project : each,
];

/// The chats at rest, herdr as [project], with your three notes and Design
/// pages' three flags, filed in its state.
FakeBackend herdrsFlags({Project? project}) => FakeBackend(
  chats: ChatState.atRest,
  projects: projectsWith(project ?? herdrOnGitHub),
  notes: {
    Projects.herdr.id: [...NotesState.notes, numberFlag, folderFlag, busyFlag],
  },
  states: {ChatState.designPages.id: flaggingState},
);

/// Starts the app on [backend] in a desktop window, herdr's flags open
/// when [open] says so, and shows herdr's Notes.
Future<void> openFlagsNotes(
  WidgetTester tester,
  FakeBackend backend, {
  bool open = false,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    overrides: [
      if (open) flagsOpenAtStartProvider.overrideWithValue({Projects.herdr.id}),
    ],
  );
  await showProject(tester, Projects.herdr.id, page: ProjectPage.notes);
  await settle(tester);
}

/// The Flags fold's head under your notes.
final Finder flagsFold = find.byWidgetPredicate(
  (widget) => widget is FoldHead && widget.title == 'Flags',
);

/// What the fold's head reads, start to end.
List<String> foldWords(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: flagsFold, matching: find.byType(Text)),
  ))
    text.data ?? '',
];

/// Opens herdr's flags with a click on the fold.
Future<void> unfold(WidgetTester tester) async {
  await tester.tap(flagsFold);
  await settle(tester);
}

/// The cards of herdr's flags.
final busy = noteCard(busyFlag.title);
final folder = noteCard(folderFlag.title);
final number = noteCard(numberFlag.title);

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
    for (final tip in tester.widgetList<Tooltip>(
      find.descendant(of: card, matching: find.byType(Tooltip)),
    ))
      (tip.message!, tester.getRect(find.byWidget(tip)).left),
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

/// Opens the flag [card] finds and clicks its Post as an issue.
Future<void> openPost(WidgetTester tester, Finder card) async {
  final mouse = await aMouse(tester);
  await click(tester, mouse, textField(card));
  await settle(tester);
  await click(tester, mouse, actionIn(card, 'Post as an issue'));
  await settle(tester);
}

void main() {
  group(
    "Given herdr's three notes and Design pages' three flags, two of them since you last looked, herdr's flags folded,",
    () {
      testWidgets('when its Notes opens, '
          'then your three notes show, the flags folded under them.', (
        tester,
      ) async {
        await openFlagsNotes(tester, herdrsFlags());

        expect(titles(tester), [
          'Native fidelity through the emulator',
          'Where the reviews page goes',
          'Threads that fork and fold back',
        ]);
      });

      testWidgets('when its Notes opens, '
          'then the fold reads Flags, 3, and 2 new.', (tester) async {
        await openFlagsNotes(tester, herdrsFlags());

        expect(foldWords(tester), [
          'FLAGS',
          '3',
          '· 2 new',
          'from your agents, newest first',
        ]);
      });

      testWidgets('when its Notes opens, '
          'then the server is told of no look at its flags.', (tester) async {
        final backend = herdrsFlags();
        await openFlagsNotes(tester, backend);

        expect(backend.flagsOpened, isEmpty);
      });

      testWidgets('when you click the fold, '
          'then the flags show under your notes, the newest first.', (
        tester,
      ) async {
        await openFlagsNotes(tester, herdrsFlags());

        await unfold(tester);

        expect(titles(tester), [
          'Native fidelity through the emulator',
          'Where the reviews page goes',
          'Threads that fork and fold back',
          'A busy chat redraws as it opens',
          "A folder that joins a chat's work later",
          "A chat by its number, on the phone's notification",
        ]);
      });

      testWidgets('when you click the fold, '
          'then the server is told you looked at herdr\'s flags.', (
        tester,
      ) async {
        final backend = herdrsFlags();
        await openFlagsNotes(tester, backend);

        await unfold(tester);

        expect(backend.flagsOpened, [Projects.herdr.id]);
      });

      testWidgets('when you click the fold, '
          'then the two new flags carry a dot, and the one you saw none.', (
        tester,
      ) async {
        await openFlagsNotes(tester, herdrsFlags());

        await unfold(tester);

        expect(
          [
            for (final card in [busy, folder, number])
              find
                  .descendant(of: card, matching: find.bySemanticsLabel('New'))
                  .evaluate()
                  .length,
          ],
          [1, 1, 0],
        );
      });

      testWidgets(
        'when you click the fold, '
        "then the newest flag's card shows Design pages' face, its name and L186 under its words.",
        (tester) async {
          await openFlagsNotes(tester, herdrsFlags());

          await unfold(tester);

          final face = tester.widget<ChatAvatar>(
            find.descendant(of: busy, matching: find.byType(ChatAvatar)),
          );
          expect(
            (
              face.chat.id,
              find
                  .descendant(
                    of: busy,
                    matching: find.textContaining(
                      'Design pages  · L186',
                      findRichText: true,
                    ),
                  )
                  .evaluate()
                  .length,
            ),
            (ChatState.designPages.id, 1),
          );
        },
      );

      testWidgets("when you click the fold, "
          'then none of your notes shows a face.', (tester) async {
        await openFlagsNotes(tester, herdrsFlags());

        await unfold(tester);

        expect(
          find.descendant(
            of: noteCard('Native fidelity through the emulator'),
            matching: find.byType(ChatAvatar),
          ),
          findsNothing,
        );
      });

      testWidgets('when you click the fold twice, '
          'then the flags fold away again.', (tester) async {
        await openFlagsNotes(tester, herdrsFlags());

        await unfold(tester);
        await unfold(tester);

        expect(titles(tester), [
          'Native fidelity through the emulator',
          'Where the reviews page goes',
          'Threads that fork and fold back',
        ]);
      });

      testWidgets(
        'when you click the fold, leave Notes for the Overview and come back, '
        'then the flags stand open, none of them new any more.',
        (tester) async {
          await openFlagsNotes(tester, herdrsFlags());

          await unfold(tester);
          await tester.tap(projectView('Overview'));
          await settle(tester);
          await tester.tap(projectView('Notes'));
          await settle(tester);

          expect(
            (titles(tester).length, foldWords(tester).join(' | ')),
            (6, 'FLAGS | 3 | from your agents, newest first'),
          );
        },
      );
    },
  );

  group(
    "Given herdr's flags left open, two of them since you last looked,",
    () {
      testWidgets('when its Notes opens, '
          'then the flags show under your notes.', (tester) async {
        await openFlagsNotes(tester, herdrsFlags(), open: true);

        expect(titles(tester).length, 6);
      });

      testWidgets('when its Notes opens, '
          'then the server is told you looked at herdr\'s flags.', (
        tester,
      ) async {
        final backend = herdrsFlags();
        await openFlagsNotes(tester, backend, open: true);

        expect(backend.flagsOpened, [Projects.herdr.id]);
      });
    },
  );

  group('Given herdr on GitHub, its flags open,', () {
    testWidgets('when its Notes opens, '
        "then the newest flag's day, after its new dot, ends where a seen "
        "flag's does.", (tester) async {
      await openFlagsNotes(tester, herdrsFlags(), open: true);

      double dayEnd(Finder card) => tester
          .getRect(find.descendant(of: card, matching: find.text('Nov 20')))
          .right;

      expect(dayEnd(busy), dayEnd(number));
    });

    testWidgets(
      'when the pointer rests on the newest flag, '
      'then Copy, Send to an agent, Post as an issue and Delete show in that order.',
      (tester) async {
        await openFlagsNotes(tester, herdrsFlags(), open: true);
        final mouse = await aMouse(tester);

        await mouse.moveTo(tester.getCenter(busy));
        await settle(tester);

        expect(actionsOf(tester, busy), [
          'Copy',
          'Send to an agent',
          'Post as an issue',
          'Delete',
        ]);
      },
    );

    testWidgets('when the pointer rests on your first note, '
        'then it shows Post as an issue too.', (tester) async {
      await openFlagsNotes(tester, herdrsFlags(), open: true);
      final card = noteCard('Native fidelity through the emulator');
      final mouse = await aMouse(tester);

      await mouse.moveTo(tester.getCenter(card));
      await settle(tester);

      expect(actionIn(card, 'Post as an issue'), findsOneWidget);
    });

    testWidgets("when you click the newest flag's Post as an issue, "
        "then its sheet's Post stands on the ink with round ends, as Send.", (
      tester,
    ) async {
      await openFlagsNotes(tester, herdrsFlags(), open: true);

      await openPost(tester, busy);

      expect(faceOf(tester, post), inkFace(paletteOf(tester, post)));
    });

    testWidgets("when you click the newest flag's Post as an issue, "
        'then its sheet says where it goes, as you.', (tester) async {
      await openFlagsNotes(tester, herdrsFlags(), open: true);

      await openPost(tester, busy);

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

    testWidgets(
      "when you click the newest flag's Post as an issue, "
      'then its Title is the flag\'s, and its Text its words, then who flagged it with which unit.',
      (tester) async {
        await openFlagsNotes(tester, herdrsFlags(), open: true);

        await openPost(tester, busy);

        expect(
          [
            tester.widget<EditableText>(fieldOf('Title')).controller.text,
            tester.widget<EditableText>(fieldOf('Text')).controller.text,
          ],
          [
            'A busy chat redraws as it opens',
            '${busyFlag.text}\n\nFlagged by Design pages with L186.',
          ],
        );
      },
    );

    testWidgets('when you change its title and click Post, '
        'then the server posts the issue as you wrote it.', (tester) async {
      final backend = herdrsFlags();
      await openFlagsNotes(tester, backend, open: true);

      await openPost(tester, busy);
      await tester.enterText(fieldOf('Title'), 'A busy chat redraws');
      await tester.tap(post);
      await settle(tester);

      expect(backend.postedIssues, [
        (
          busyFlag.id,
          title: 'A busy chat redraws',
          body: '${busyFlag.text}\n\nFlagged by Design pages with L186.',
        ),
      ]);
    });

    testWidgets('when you click Post, '
        'then the sheet closes and the flag goes from Notes.', (tester) async {
      await openFlagsNotes(tester, herdrsFlags(), open: true);

      await openPost(tester, busy);
      await tester.tap(post);
      await settle(tester);

      expect((postSheet.evaluate().length, titles(tester).length), (0, 5));
    });

    testWidgets('when you click Post, '
        'then its toast names issue #41, its title, and Open.', (tester) async {
      await openFlagsNotes(tester, herdrsFlags(), open: true);

      await openPost(tester, busy);
      await tester.tap(post);
      await settle(tester);

      expect(toastWords(tester), [
        'Posted as issue #41',
        'A busy chat redraws as it opens',
        'Open',
      ]);
    });

    testWidgets('when you click Post, '
        "then the flag is out of Design pages' state too.", (tester) async {
      final backend = herdrsFlags();
      await openFlagsNotes(tester, backend, open: true);

      await openPost(tester, busy);
      await tester.tap(post);
      await settle(tester);

      expect(
        backend
            .stateOf(ChatState.designPages.id)
            .flags
            .map((block) => block.id),
        [numberFlag.id, folderFlag.id],
      );
    });

    testWidgets('when GitHub refuses the issue, '
        'then the sheet stays open, saying why, and the flag stays.', (
      tester,
    ) async {
      final backend = herdrsFlags()
        ..issueRefusal = 'Issues are disabled for this repository.';
      await openFlagsNotes(tester, backend, open: true);

      await openPost(tester, busy);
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
        (1, 6),
      );
    });

    testWidgets(
      "when you send the newest flag to Design pages, "
      'then Design pages gets its title and its words as your message, and the flag goes.',
      (tester) async {
        final backend = herdrsFlags();
        await openFlagsNotes(tester, backend, open: true);
        final mouse = await aMouse(tester);

        await click(tester, mouse, textField(busy));
        await settle(tester);
        await click(tester, mouse, sendIn(busy));
        await settle(tester);
        await tester.tap(rowOf('Design pages'));
        await settle(tester);

        expect(
          (backend.sent.single, titles(tester).length),
          (
            (ChatState.designPages.id, '${busyFlag.title}\n\n${busyFlag.text}'),
            5,
          ),
        );
      },
    );

    testWidgets("when you delete the newest flag and its toast's time passes, "
        "then it is out of Design pages' state too.", (tester) async {
      final backend = herdrsFlags();
      await openFlagsNotes(tester, backend, open: true);
      final mouse = await aMouse(tester);

      await click(tester, mouse, textField(busy));
      await settle(tester);
      await click(tester, mouse, actionIn(busy, 'Delete'));
      await settle(tester);
      await tester.pump(toastStays);
      await settle(tester);

      expect(
        backend
            .stateOf(ChatState.designPages.id)
            .flags
            .map((block) => block.id),
        [numberFlag.id, folderFlag.id],
      );
    });

    testWidgets("when Design pages takes its newest flag out of its state, "
        'and you open Notes again, '
        'then that flag is gone from Notes.', (tester) async {
      final backend = herdrsFlags();
      await openFlagsNotes(tester, backend, open: true);

      await tester.tap(projectView('Overview'));
      await settle(tester);
      backend.tellState(
        ChatState.designPages.id,
        flaggingState.copyWith(
          blocks: [
            for (final block in flaggingState.blocks)
              block.id == busyFlag.id
                  ? block.copyWith(droppedAt: DateTime(2026, 11, 20, 17))
                  : block,
          ],
        ),
      );
      await tester.tap(projectView('Notes'));
      await settle(tester);

      expect(titles(tester), [
        'Native fidelity through the emulator',
        'Where the reviews page goes',
        'Threads that fork and fold back',
        "A folder that joins a chat's work later",
        "A chat by its number, on the phone's notification",
      ]);
    });
  });

  group('Given herdr with no repository on GitHub, its flags open,', () {
    testWidgets(
      'when the pointer rests on the newest flag, '
      'then Copy, Send to an agent and Delete show, and no Post as an issue.',
      (tester) async {
        await openFlagsNotes(
          tester,
          herdrsFlags(
            project: Project(
              id: Projects.herdr.id,
              name: Projects.herdr.name,
              folder: Projects.herdr.folder,
              palette: Projects.herdr.palette,
              flagsSeenAt: flagsSeenAt,
            ),
          ),
          open: true,
        );
        final mouse = await aMouse(tester);

        await mouse.moveTo(tester.getCenter(busy));
        await settle(tester);

        expect(actionsOf(tester, busy), ['Copy', 'Send to an agent', 'Delete']);
      },
    );
  });

  group('Given a folder this device keeps the open folds in,', () {
    late Directory folder;
    late FlagsFoldFile kept;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('flags_fold.');
      kept = FlagsFoldFile(File('${folder.path}/flags_fold.json'));
    });

    tearDown(() {
      folder.deleteSync(recursive: true);
    });

    test("when you open herdr's flags, "
        'then the device keeps them open for the next window.', () async {
      final container = ProviderContainer(
        overrides: [flagsFoldFileProvider.overrideWithValue(kept)],
      );
      addTearDown(container.dispose);

      container.read(flagsFoldProvider.notifier).toggle(Projects.herdr.id);
      await container.read(flagsFoldProvider.notifier).kept();

      expect(await kept.read(), {Projects.herdr.id});
    });

    test("when you open herdr's flags, then fold them, "
        'then the device keeps none open.', () async {
      final container = ProviderContainer(
        overrides: [flagsFoldFileProvider.overrideWithValue(kept)],
      );
      addTearDown(container.dispose);

      container.read(flagsFoldProvider.notifier)
        ..toggle(Projects.herdr.id)
        ..toggle(Projects.herdr.id);
      await container.read(flagsFoldProvider.notifier).kept();

      expect(await kept.read(), isEmpty);
    });
  });
}
