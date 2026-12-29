import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/picture.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/send_note.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'copy_test.dart' show aMouse, click;
import 'note_images_test.dart' show notesWithPicture, openNotes, picture;
import 'note_undo_test.dart'
    show deleteNote, openKestrelsNotes, toastWords, undo;
import 'notes_test.dart' show noteCard, reportedWhile, textField, titles;
import '../support/keys.dart' show findTip;
import '../support/mentions.dart' show groundOf;

// A note goes to an agent (shell.md, *A note goes to an agent*; L153): Send
// to an agent, between a note's Copy and Delete (design page 25), opens the
// project's chats, its coordinators and the chats on their own; a click on
// one sends the note there as your message, with its images, and the note
// goes as Delete takes it, its toast naming where it went.

/// kestrel's member of Design pages' team, writing the Notes view.
final implementer = TeamState.member(
  id: 40,
  name: 'app-implementer',
  of: ChatState.designPages,
  kind: AgentKind.claude,
  seed: 'a3k1',
);

/// kestrel's Design pages, the coordinator of [implementer], at rest.
final designPages = TeamState.teamOf(ChatState.designPages, [implementer]);

/// kestrel's chat on its own, last heard from at 14:10.
final releaseNotes = Chat(
  id: const ChatId(41),
  name: 'Release notes',
  project: Projects.kestrel.name,
  projectId: Projects.kestrel.id,
  palette: Projects.kestrel.palette,
  folder: '~/code/kestrel',
  latest: 'The entries for 0.4 are in.',
  latestAt: DateTime(2026, 11, 6, 14, 10),
  seed: 'a5r2',
);

/// kestrel's chat archived the day before.
final oldSpike = Chat(
  id: const ChatId(42),
  name: 'Old spike',
  project: Projects.kestrel.name,
  projectId: Projects.kestrel.id,
  palette: Projects.kestrel.palette,
  folder: '~/code/kestrel',
  latest: 'The spike is done.',
  latestAt: DateTime(2026, 11, 6, 14, 25),
  archivedAt: DateTime(2026, 11, 5, 18),
  seed: 'a7s4',
);

/// kestrel's three notes, with kestrel's chats [chats], Design pages holding
/// [drafts] in its box.
FakeBackend kestrelsNotesWith(
  List<Chat> chats, {
  Map<ChatId, ChatDraft> drafts = const {},
}) => FakeBackend(
  chats: chats,
  projects: ProjectState.projects,
  notes: {Projects.kestrel.id: NotesState.notes},
  drafts: drafts,
);

/// The first of kestrel's notes.
final emulator = noteCard('Native fidelity through the emulator');

/// The Copy, the Send to an agent, then the Delete, of the note [card]
/// finds.
Finder copyIn(Finder card) =>
    find.descendant(of: card, matching: find.bySemanticsLabel('Copy'));
Finder sendIn(Finder card) => find.descendant(
  of: card,
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == 'Send to an agent',
  ),
);
Finder deleteIn(Finder card) => find.descendant(
  of: card,
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == 'Delete',
  ),
);

/// Send to an agent's sheet.
Finder get sheet => find.byType(SendNoteSheet);

/// The chats the sheet lists, top to bottom.
List<String> listed(WidgetTester tester) => [
  for (final row in tester.widgetList<MentionRow>(
    find.descendant(of: sheet, matching: find.byType(MentionRow)),
  ))
    row.found.row.mention.name,
];

/// The sheet's row of the chat named [name].
Finder rowOf(String name) => find.descendant(
  of: sheet,
  matching: find.byWidgetPredicate(
    (widget) => widget is MentionRow && widget.found.row.mention.name == name,
  ),
);

/// A backend with every chat at rest and kestrel's three notes, whose
/// messages each wait for the test's answer, as a slow connection's do.
class AnswersLater extends FakeBackend {
  AnswersLater()
    : super(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {Projects.kestrel.id: NotesState.notes},
      );

  final _answers = <Completer<void>>[];

  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) async {
    final answer = Completer<void>();
    _answers.add(answer);
    await answer.future;
    return super.send(
      chat,
      text,
      images: images,
      keepsDraft: keepsDraft,
      chips: chips,
      sendId: sendId,
      stopsLoop: stopsLoop,
    );
  }

  /// The server takes the message, the [nth] sent, the first by default.
  void take([int nth = 0]) => _answers[nth].complete();

  /// The server refuses the message, the [nth] sent, with [error].
  void refuse(Object error, [int nth = 0]) =>
      _answers[nth].completeError(error);
}

/// A backend whose server loses its answer to the first message sent, on
/// its way back, as to a restart, having typed it when it [typesIt], else
/// never having got it (S301); it types each send's id once, as the server
/// does, and keeps the id each send carried.
class LosesFirstAnswer extends FakeBackend {
  LosesFirstAnswer({required this.typesIt, super.drafts})
    : super(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {Projects.kestrel.id: NotesState.notes},
      );

  final bool typesIt;

  /// The id each send carried, in order.
  final sendIds = <String?>[];

  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) async {
    sendIds.add(sendId);
    final first = sendIds.length == 1;
    if (!first || typesIt) {
      await super.send(
        chat,
        text,
        images: images,
        keepsDraft: keepsDraft,
        chips: chips,
        sendId: sendId,
        stopsLoop: stopsLoop,
      );
    }
    if (first) throw StateError('The connection closed.');
  }
}

/// Sends the first of kestrel's notes, open on its Notes, to Design pages.
Future<void> sendFirstToDesignPages(WidgetTester tester) async {
  await openSendTo(tester, emulator);
  await tester.tap(rowOf('Design pages'));
  await settle(tester);
}

/// The picture before, and the one after, of [comparing].
final before = searchScreen();
final after = searchScreen(dark: true);

/// The ids the server keeps [before] and [after] by.
const beforeId = '20261106T143200.000Z-pasted-before.png';
const afterId = '20261106T143300.000Z-pasted-after.png';

/// kestrel's note comparing [before] with [after], each by its token.
final comparing = Note(
  id: 'c0a1b2c3-4d5e-4f60-8a7b-9c0d1e2f3a40',
  project: Projects.kestrel.id,
  title: 'Search before and after',
  text: 'Compare before [image 1] with after [image 2].',
  images: const [NoteImage.kept(beforeId), NoteImage.kept(afterId)],
  updatedAt: DateTime(2026, 11, 6, 14, 50),
);

/// A backend with every chat at rest and kestrel's note [comparing], which
/// gives [before] only once it has refused it [times] times, as a
/// connection that drops does.
class RefusesBefore extends FakeBackend {
  RefusesBefore({required this.times})
    : super(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {
          Projects.kestrel.id: [comparing],
        },
        noteImages: {
          (comparing.id, beforeId): before,
          (comparing.id, afterId): after,
        },
      );

  /// How many times it refuses [before] yet.
  int times;

  /// What it refuses [before] with.
  final refused = StateError('The picture did not come.');

  @override
  FutureOr<Picture> readPicture(
    String id,
    PictureAt at, {
    PictureRoom? room,
  }) async {
    if (id == beforeId && times > 0) {
      times--;
      throw refused;
    }
    return super.readPicture(id, at, room: room);
  }
}

/// [RefusesBefore] refusing [before] once, which then waits to give it
/// until the test lets it [arrive], as a slow connection does.
class HoldsBefore extends RefusesBefore {
  HoldsBefore() : super(times: 1);

  final _arrives = Completer<void>();

  @override
  FutureOr<Picture> readPicture(
    String id,
    PictureAt at, {
    PictureRoom? room,
  }) async {
    if (id == beforeId && times == 0) await _arrives.future;
    return super.readPicture(id, at, room: room);
  }

  /// Lets [before] come.
  void arrive() => _arrives.complete();
}

/// Sends the first of kestrel's notes to Design pages, on [backend], which
/// holds its answer.
Future<void> sendHeld(WidgetTester tester, AnswersLater backend) async {
  await openKestrelsNotes(tester, backend);
  await openSendTo(tester, emulator);
  await tester.tap(rowOf('Design pages'));
  await settle(tester);
}

/// Opens the note [card] finds and clicks its Send to an agent, with a
/// mouse: [mouse], or a new one.
Future<void> openSendTo(
  WidgetTester tester,
  Finder card, {
  TestGesture? mouse,
}) async {
  mouse ??= await aMouse(tester);
  await click(tester, mouse, textField(card));
  await settle(tester);
  await click(tester, mouse, sendIn(card));
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given kestrel's chats Design pages and its member, Release notes, and Old spike archived, "
    'and its three notes open on its Notes,',
    () {
      testWidgets(
        'when the pointer rests on the first note, '
        'then Send to an agent shows between Copy and Delete, with its tip.',
        (tester) async {
          await openKestrelsNotes(
            tester,
            kestrelsNotesWith([
              designPages,
              implementer,
              releaseNotes,
              oldSpike,
            ]),
          );
          final mouse = await aMouse(tester);

          await mouse.moveTo(tester.getCenter(emulator));
          await settle(tester);

          expect(
            find.descendant(
              of: emulator,
              matching: findTip('Send to an agent'),
            ),
            findsOneWidget,
          );
          expect(
            (
              tester.getRect(sendIn(emulator)).left >=
                  tester.getRect(copyIn(emulator)).right,
              tester.getRect(sendIn(emulator)).right <=
                  tester.getRect(deleteIn(emulator)).left,
            ),
            (true, true),
          );
        },
      );

      testWidgets(
        'when you click the first note\'s Send to an agent, '
        'then its sheet lists Design pages and Release notes as the rail does, with neither the member nor the archived chat.',
        (tester) async {
          await openKestrelsNotes(
            tester,
            kestrelsNotesWith([
              designPages,
              implementer,
              releaseNotes,
              oldSpike,
            ]),
          );

          await openSendTo(tester, emulator);

          expect(listed(tester), ['Design pages', 'Release notes']);
        },
      );

      testWidgets('when you send the first note to Release notes, '
          'then Release notes gets its title and its text as your message.', (
        tester,
      ) async {
        final backend = kestrelsNotesWith([
          designPages,
          implementer,
          releaseNotes,
          oldSpike,
        ]);
        await openKestrelsNotes(tester, backend);

        await openSendTo(tester, emulator);
        await tester.tap(rowOf('Release notes'));
        await settle(tester);

        expect(backend.sent, [
          (
            releaseNotes.id,
            'Native fidelity through the emulator\n\n'
                'If Flutter web falls short on a real Larch screen, show the '
                "Android emulator's own screen stream instead. It needs "
                'gigabytes of RAM.',
          ),
        ]);
      });

      testWidgets('when you send the first note to Release notes, '
          'then the note goes from Notes.', (tester) async {
        await openKestrelsNotes(
          tester,
          kestrelsNotesWith([designPages, implementer, releaseNotes, oldSpike]),
        );

        await openSendTo(tester, emulator);
        await tester.tap(rowOf('Release notes'));
        await settle(tester);

        expect(titles(tester), [
          'Where the reviews page goes',
          'Threads that fork and fold back',
        ]);
      });

      testWidgets('when you send the first note to Release notes, '
          'then the sheet closes.', (tester) async {
        await openKestrelsNotes(
          tester,
          kestrelsNotesWith([designPages, implementer, releaseNotes, oldSpike]),
        );

        await openSendTo(tester, emulator);
        await tester.tap(rowOf('Release notes'));
        await settle(tester);

        expect(sheet, findsNothing);
      });

      testWidgets('when you send the first note to Release notes, '
          'then its toast reads Sent to Release notes, its title and Undo.', (
        tester,
      ) async {
        await openKestrelsNotes(
          tester,
          kestrelsNotesWith([designPages, implementer, releaseNotes, oldSpike]),
        );

        await openSendTo(tester, emulator);
        await tester.tap(rowOf('Release notes'));
        await settle(tester);

        expect(toastWords(tester), [
          'Sent to Release notes',
          'Native fidelity through the emulator',
          'Undo',
        ]);
      });

      testWidgets(
        'when you send the first note to Release notes and click Undo, '
        'then the note shows again where it stood.',
        (tester) async {
          await openKestrelsNotes(
            tester,
            kestrelsNotesWith([
              designPages,
              implementer,
              releaseNotes,
              oldSpike,
            ]),
          );

          await openSendTo(tester, emulator);
          await tester.tap(rowOf('Release notes'));
          await settle(tester);
          await tester.tap(undo);
          await settle(tester);

          expect(titles(tester), [
            'Native fidelity through the emulator',
            'Where the reviews page goes',
            'Threads that fork and fold back',
          ]);
        },
      );

      testWidgets(
        'when you send the first note to Release notes and click Undo, '
        'then its message stays sent.',
        (tester) async {
          final backend = kestrelsNotesWith([
            designPages,
            implementer,
            releaseNotes,
            oldSpike,
          ]);
          await openKestrelsNotes(tester, backend);

          await openSendTo(tester, emulator);
          await tester.tap(rowOf('Release notes'));
          await settle(tester);
          await tester.tap(undo);
          await settle(tester);

          expect(
            [for (final (chat, _) in backend.sent) chat],
            [releaseNotes.id],
          );
        },
      );

      testWidgets('when you open the first note\'s sheet and press Escape, '
          'then the sheet closes, sending nothing.', (tester) async {
        final backend = kestrelsNotesWith([
          designPages,
          implementer,
          releaseNotes,
          oldSpike,
        ]);
        await openKestrelsNotes(tester, backend);

        await openSendTo(tester, emulator);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(sheet, findsNothing);
        expect(backend.sent, isEmpty);
      });

      testWidgets('when you open the first note\'s sheet and click outside it, '
          'then the sheet closes, sending nothing.', (tester) async {
        final backend = kestrelsNotesWith([
          designPages,
          implementer,
          releaseNotes,
          oldSpike,
        ]);
        await openKestrelsNotes(tester, backend);

        await openSendTo(tester, emulator);
        await tester.tapAt(const Offset(640, 40));
        await settle(tester);

        expect(sheet, findsNothing);
        expect(backend.sent, isEmpty);
      });
    },
  );

  testWidgets("Given kestrel's three notes, open on its Notes, "
      'and Design pages holding Half a thought in its box, '
      'when you send the first note to Design pages, '
      "then Design pages' box still holds Half a thought.", (tester) async {
    final backend = kestrelsNotesWith(
      [designPages, implementer],
      drafts: {
        designPages.id: const ChatDraft(text: 'Half a thought', version: 3),
      },
    );
    await openKestrelsNotes(tester, backend);

    await openSendTo(tester, emulator);
    await tester.tap(rowOf('Design pages'));
    await settle(tester);

    expect(backend.draftOf(designPages.id)?.text, 'Half a thought');
  });

  testWidgets(
    "Given kestrel's notes with Search's empty state, whose text names its picture, "
    'and open on its Notes, '
    "when you send Search's empty state to Design pages, "
    'then its picture goes with the message, its token in the words.',
    (tester) async {
      final backend = notesWithPicture();
      await openNotes(tester, backend);
      final card = noteCard("Search's empty state");

      await openSendTo(tester, card);
      await tester.tap(rowOf('Design pages'));
      await settle(tester);

      expect(backend.sent.single.$2, contains('Its empty state [image 1]'));
      expect(backend.sentImages.single.$1, ChatState.designPages.id);
      expect(backend.sentImages.single.$2.bytes, picture);
    },
  );

  testWidgets("Given kestrel's three notes, open on its Notes, "
      'and kestrel with no chat, '
      "when you click the first note's Send to an agent, "
      'then its sheet says no chat is open in kestrel, and to start one.', (
    tester,
  ) async {
    await openKestrelsNotes(tester, kestrelsNotesWith([ChatState.search]));

    await openSendTo(tester, emulator);

    expect(
      find.descendant(
        of: sheet,
        matching: find.text(
          'No open chat in kestrel. Start one, then send it.',
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    "Given kestrel's three notes, open on its Notes, and the first sent to Design pages, which its agent got, its answer lost on its way back, as to a restart, "
    "when you open Search, come back to kestrel's Notes, and 10 s pass, "
    "then Design pages' agent got it once, and the note stays gone.",
    (tester) async {
      final backend = LosesFirstAnswer(typesIt: true);
      await openKestrelsNotes(tester, backend);
      await sendFirstToDesignPages(tester);

      await showChat(tester, ChatState.search.id);
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      await tester.pump(const Duration(seconds: 10));
      await settle(tester);

      expect(
        (
          typed: backend.sent
              .where((each) => each.$1 == ChatState.designPages.id)
              .length,
          shown: titles(tester).contains(NotesState.emulator.title),
        ),
        (typed: 1, shown: false),
      );
    },
  );

  group(
    "Given kestrel's three notes, open on its Notes, and the first sent to Design pages, its answer lost on its way, the server never having got it,",
    () {
      late LosesFirstAnswer backend;

      setUp(() => backend = LosesFirstAnswer(typesIt: false));

      testWidgets('when 10 s pass and you open Design pages, '
          'then its message there says Not sent, with Send again.', (
        tester,
      ) async {
        await openKestrelsNotes(tester, backend);
        await sendFirstToDesignPages(tester);

        await tester.pump(const Duration(seconds: 10));
        await showChat(tester, ChatState.designPages.id);

        expect(find.text('Send again'), findsOneWidget);
      });

      testWidgets(
        'when 10 s pass, you open Design pages, and press its Send again, '
        "then its agent gets it, under the id it first went with.",
        (tester) async {
          await openKestrelsNotes(tester, backend);
          await sendFirstToDesignPages(tester);

          await tester.pump(const Duration(seconds: 10));
          await showChat(tester, ChatState.designPages.id);
          await tester.tap(find.text('Send again'));
          await settle(tester);

          expect(
            (
              typed: backend.sent
                  .where((each) => each.$1 == ChatState.designPages.id)
                  .length,
              ids: backend.sendIds.toSet().length,
              sends: backend.sendIds.length,
            ),
            (typed: 1, ids: 1, sends: 2),
          );
        },
      );
    },
  );

  testWidgets(
    "Given kestrel's three notes, open on its Notes, Design pages holding Half a thought in its box, and the first note sent to Design pages, its answer lost on its way, the server never having got it, "
    'when 10 s pass, you open Design pages, and press its Send again, '
    "then Design pages' box still holds Half a thought.",
    (tester) async {
      final backend = LosesFirstAnswer(
        typesIt: false,
        drafts: {
          ChatState.designPages.id: const ChatDraft(
            text: 'Half a thought',
            version: 3,
          ),
        },
      );
      await openKestrelsNotes(tester, backend);
      await sendFirstToDesignPages(tester);

      await tester.pump(const Duration(seconds: 10));
      await showChat(tester, ChatState.designPages.id);
      await tester.tap(find.text('Send again'));
      await settle(tester);

      expect(backend.draftOf(ChatState.designPages.id)?.text, 'Half a thought');
    },
  );

  group("Given kestrel's three notes, open on its Notes, "
      'and the first sent to Design pages, the server holding its answer,', () {
    testWidgets('when the server refuses it, '
        'then the note shows again, and the refusal is reported.', (
      tester,
    ) async {
      final backend = AnswersLater();
      await sendHeld(tester, backend);
      const refusal = Refused('The agent refused it.');

      final reported = await reportedWhile(() async {
        backend.refuse(refusal);
        await settle(tester);
      });

      expect(titles(tester), contains(NotesState.emulator.title));
      expect(reported, [refusal]);
    });

    testWidgets('when its toast goes and the server then refuses it, '
        'then the note shows again, and the refusal is reported.', (
      tester,
    ) async {
      final backend = AnswersLater();
      await sendHeld(tester, backend);
      await tester.pump(toastStays);
      await settle(tester);
      const refusal = Refused('The agent refused it.');

      final reported = await reportedWhile(() async {
        backend.refuse(refusal);
        await settle(tester);
      });

      expect(titles(tester), contains(NotesState.emulator.title));
      expect(reported, [refusal]);
    });

    testWidgets(
      'when its toast goes and its answer is then lost on its way, as the server restarts, '
      'then the note stays gone, with nothing reported, as its message waits on its way in Design pages.',
      (tester) async {
        final backend = AnswersLater();
        await sendHeld(tester, backend);
        await tester.pump(toastStays);
        await settle(tester);

        final reported = await reportedWhile(() async {
          backend.refuse(StateError('The connection closed.'));
          await settle(tester);
        });

        expect(
          (
            shown: titles(tester).contains(NotesState.emulator.title),
            reported: reported.length,
          ),
          (shown: false, reported: 0),
        );
      },
    );

    testWidgets('when its toast goes and the server then refuses it, '
        'then the server still keeps the note.', (tester) async {
      final backend = AnswersLater();
      await sendHeld(tester, backend);
      await tester.pump(toastStays);
      await settle(tester);

      await reportedWhile(() async {
        backend.refuse(const Refused('The agent refused it.'));
        await settle(tester);
      });

      expect(backend.deletedNotes, isEmpty);
    });

    testWidgets('when another note is deleted and the server then refuses it, '
        'then the note shows again, and the server still keeps it.', (
      tester,
    ) async {
      final backend = AnswersLater();
      await sendHeld(tester, backend);
      await deleteNote(tester, noteCard(NotesState.reviews.title));
      await settle(tester);

      await reportedWhile(() async {
        backend.refuse(const Refused('The agent refused it.'));
        await settle(tester);
      });

      expect(titles(tester), contains(NotesState.emulator.title));
      expect(backend.deletedNotes, isNot(contains(NotesState.emulator.id)));
    });

    testWidgets('when its toast goes, '
        'then the server keeps the note while its message waits.', (
      tester,
    ) async {
      final backend = AnswersLater();
      await sendHeld(tester, backend);

      await tester.pump(toastStays);
      await settle(tester);

      expect(backend.deletedNotes, isEmpty);
    });

    testWidgets(
      'when you click Undo, revise its text and send it again, '
      "the server taking the first message, the second's toast going, and the server then refusing the second, "
      'then the revised note shows again, and the server still keeps it.',
      (tester) async {
        final backend = AnswersLater();
        await sendHeld(tester, backend);
        await tester.tap(undo);
        await settle(tester);
        await tester.enterText(
          textField(emulator),
          'Send the corrected instructions instead.',
        );
        await tester.tap(sendIn(emulator));
        await settle(tester);
        await tester.tap(rowOf('Design pages'));
        await settle(tester);

        backend.take();
        await settle(tester);
        await tester.pump(toastStays);
        await settle(tester);
        await reportedWhile(() async {
          backend.refuse(const Refused('The agent refused it.'), 1);
          await settle(tester);
        });

        expect(
          find.descendant(
            of: emulator,
            matching: find.text('Send the corrected instructions instead.'),
          ),
          findsOneWidget,
        );
        expect(backend.deletedNotes, isEmpty);
      },
    );

    testWidgets('when its toast goes and the server then takes it, '
        'then the server forgets the note.', (tester) async {
      final backend = AnswersLater();
      await sendHeld(tester, backend);
      await tester.pump(toastStays);
      await settle(tester);

      backend.take();
      await settle(tester);

      expect(backend.deletedNotes, [NotesState.emulator.id]);
    });
  });

  testWidgets("Given kestrel's note comparing two pictures, open on its Notes, "
      'and the picture before refused once as Notes read it, '
      'when you send the note to Design pages, '
      'then both pictures go with the message, before then after.', (
    tester,
  ) async {
    final backend = RefusesBefore(times: 1);
    await reportedWhile(() => openKestrelsNotes(tester, backend));

    await openSendTo(tester, noteCard(comparing.title));
    await tester.tap(rowOf('Design pages'));
    await settle(tester);

    expect(
      [for (final (_, image) in backend.sentImages) image.bytes],
      [before, after],
    );
  });

  testWidgets(
    "Given kestrel's note comparing two pictures, open on its Notes, "
    'and the picture before refused once as Notes read it, then slow to come, '
    'when you send the note to Design pages and open Design pages before the picture comes, '
    'then the message still reaches Design pages with both pictures.',
    (tester) async {
      final backend = HoldsBefore();
      await reportedWhile(() => openKestrelsNotes(tester, backend));
      await openSendTo(tester, noteCard(comparing.title));
      await tester.tap(rowOf('Design pages'));
      await settle(tester);

      await showChat(tester, ChatState.designPages.id);
      backend.arrive();
      await settle(tester);

      expect(
        [for (final (chat, image) in backend.sentImages) (chat, image.bytes)],
        [(ChatState.designPages.id, before), (ChatState.designPages.id, after)],
      );
    },
  );

  group("Given kestrel's note comparing two pictures, open on its Notes, "
      'and the picture before refused every time,', () {
    testWidgets('when you send the note to Design pages, '
        'then no message goes, and the refusal is reported.', (tester) async {
      final backend = RefusesBefore(times: 100);
      await reportedWhile(() => openKestrelsNotes(tester, backend));
      await openSendTo(tester, noteCard(comparing.title));

      final reported = await reportedWhile(() async {
        await tester.tap(rowOf('Design pages'));
        await settle(tester);
      });

      expect(backend.sent, isEmpty);
      expect(reported, [backend.refused]);
    });

    testWidgets('when you send the note to Design pages, '
        'then the note stays in Notes.', (tester) async {
      final backend = RefusesBefore(times: 100);
      await reportedWhile(() => openKestrelsNotes(tester, backend));
      await openSendTo(tester, noteCard(comparing.title));

      await reportedWhile(() async {
        await tester.tap(rowOf('Design pages'));
        await settle(tester);
      });

      expect(titles(tester), [comparing.title]);
    });
  });

  group(
    "Given kestrel's chats Design pages and its member, Release notes, and Old spike archived, "
    'and its three notes open on its Notes, '
    "and the pointer resting on the first note's Send to an agent,",
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openKestrelsNotes(
          tester,
          kestrelsNotesWith([designPages, implementer, releaseNotes, oldSpike]),
        );
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(emulator));
        await settle(tester);
        await mouse.moveTo(tester.getCenter(sendIn(emulator)));
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);

        expect(
          await captureWindow(tester, 'l153/actions.light'),
          desktopDrawing,
        );
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openKestrelsNotes(
          tester,
          kestrelsNotesWith([designPages, implementer, releaseNotes, oldSpike]),
        );
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(emulator));
        await settle(tester);
        await mouse.moveTo(tester.getCenter(sendIn(emulator)));
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);

        expect(
          await captureWindow(tester, 'l153/actions.dark'),
          desktopDrawing,
        );
      });
    },
  );

  group(
    "Given kestrel's chats Design pages and its member, Release notes, and Old spike archived, "
    'and its three notes open on its Notes, '
    "and the first note's sheet open,",
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openKestrelsNotes(
          tester,
          kestrelsNotesWith([designPages, implementer, releaseNotes, oldSpike]),
        );
        await openSendTo(tester, emulator);

        expect(await captureWindow(tester, 'l153/sheet.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openKestrelsNotes(
          tester,
          kestrelsNotesWith([designPages, implementer, releaseNotes, oldSpike]),
        );
        await openSendTo(tester, emulator);

        expect(await captureWindow(tester, 'l153/sheet.dark'), desktopDrawing);
      });
    },
  );

  group("Given kestrel's chats Design pages and its member, "
      'and its three notes open on its Notes, '
      'and the first sent to Design pages,', () {
    testWidgets('when it is captured in the light theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openKestrelsNotes(
        tester,
        kestrelsNotesWith([designPages, implementer]),
      );
      await openSendTo(tester, emulator);
      await tester.tap(rowOf('Design pages'));
      await settle(tester);

      expect(await captureWindow(tester, 'l153/sent.light'), desktopDrawing);
    });

    testWidgets('when it is captured in the dark theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openKestrelsNotes(
        tester,
        kestrelsNotesWith([designPages, implementer]),
      );
      await openSendTo(tester, emulator);
      await tester.tap(rowOf('Design pages'));
      await settle(tester);

      expect(await captureWindow(tester, 'l153/sent.dark'), desktopDrawing);
    });
  });

  testWidgets(
    "Given kestrel's chats Design pages and Release notes, its three notes open on its Notes in the light theme, "
    "when the first note's Send to an agent opens and the pointer rests on Release notes, "
    "then Release notes' row stands on the surface's raised hover, apart from its sheet's ground (L512).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openKestrelsNotes(
        tester,
        kestrelsNotesWith([designPages, implementer, releaseNotes, oldSpike]),
      );
      final mouse = await aMouse(tester);
      await openSendTo(tester, emulator, mouse: mouse);

      await mouse.moveTo(tester.getCenter(rowOf('Release notes')));
      await settle(tester);

      final ground = groundOf(tester, rowOf('Release notes'));
      expect(
        (ground: ground, apart: ground != Palette.light.surface),
        (ground: Palette.light.hoverRaised, apart: true),
      );
    },
  );

  testWidgets(
    "Given kestrel's chats Design pages and Release notes, its three notes open on its Notes in the dark theme, "
    "when the first note's Send to an agent opens and the pointer rests on Release notes, "
    "then Release notes' row stands on the surface's raised hover, apart from its sheet's ground (L512).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openKestrelsNotes(
        tester,
        kestrelsNotesWith([designPages, implementer, releaseNotes, oldSpike]),
      );
      final mouse = await aMouse(tester);
      await openSendTo(tester, emulator, mouse: mouse);

      await mouse.moveTo(tester.getCenter(rowOf('Release notes')));
      await settle(tester);

      final ground = groundOf(tester, rowOf('Release notes'));
      expect(
        (ground: ground, apart: ground != Palette.dark.surface),
        (ground: Palette.dark.hoverRaised, apart: true),
      );
    },
  );
}
