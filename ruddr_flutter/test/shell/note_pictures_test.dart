import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show viewOfNote;
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/picture.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/notes_state.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/keys.dart' show findTip;
import '../support/motion.dart';
import '../support/notes.dart';
import '../support/picture_server.dart';
import 'note_images_test.dart'
    show keptFor, letItSave, openAtEnd, openNotes, shotsIn, textsOn;
import 'note_images_test.dart' as images show notesWithPicture, picture;
import 'notes_test.dart' show noteCard, titles;
import 'pictures_cross_once_test.dart' show inTheBox, noPicture;
import 'quick_note_test.dart'
    show inCorner, keepNote, noteBox, openNoteDialog, writeNote;

// A note's pictures go in it once they're up, beside its words, which wait for
// none (A608). One the server never takes stands in the note's box, dimmed, its
// clip saying why, as in a message's, and the words stay the server's newest
// beside it (A585). Notes show at once, each picture as it's drawn, as large as
// its place.

/// The belt's picture, as you paste it.
final belt = searchScreen(width: 320, height: 160);

/// The dial's, beside it.
final dial = searchScreen(width: 200, height: 100);

/// Why the server never takes a picture that isn't one.
const why = "it isn't a picture";

/// kestrel's three notes on a server that takes a picture as Ruddr's does.
FakeBackend kestrels() => FakeBackend(
  chats: ChatState.atRest,
  projects: ProjectState.projects,
  notes: {Projects.kestrel.id: NotesState.notes},
);

/// kestrel's three notes on a server from before S748, which takes a picture
/// only in the note it goes in; [refusing] says why it never takes one.
final class OlderServer extends FakeBackend {
  OlderServer({this.refusing})
    : super(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {Projects.kestrel.id: NotesState.notes},
      );

  final String? refusing;

  @override
  Future<String?> putUpImage(YourImage image) async => null;

  @override
  Future<Note> addNotePicture(
    String id,
    ProjectId project,
    String placement,
    YourImage image, {
    required String after,
    DraftPlace? box,
  }) async => refusing == null
      ? await super.addNotePicture(
          id,
          project,
          placement,
          image,
          after: after,
          box: box,
        )
      : throw Refused(refusing!);
}

/// kestrel's three notes on a server that never takes the belt's picture, and
/// takes any other.
final class NoBelt extends FakeBackend {
  NoBelt()
    : super(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {Projects.kestrel.id: NotesState.notes},
      );

  @override
  Future<String?> putUpImage(YourImage image) async =>
      listEquals(image.bytes, belt)
      ? throw const Refused(why)
      : await super.putUpImage(image);
}

/// kestrel's notes, one carrying a picture from before this device kept any,
/// which comes once the test lets it, and [asked] for in the rooms it was.
final class SlowPicture extends FakeBackend {
  SlowPicture()
    : super(
        chats: ChatState.atRest,
        projects: ProjectState.projects,
        notes: {
          Projects.kestrel.id: [...NotesState.notes, _withOldPicture],
        },
        noteImages: {(_withOldPicture.id, _oldId): images.picture},
      );

  final comes = Completer<void>();
  final asked = <PictureRoom?>[];

  @override
  FutureOr<Picture> readPicture(
    String id,
    PictureAt at, {
    PictureRoom? room,
  }) async {
    asked.add(room);
    await comes.future.timeout(const Duration(seconds: 30));
    return super.readPicture(id, at, room: room);
  }
}

/// The id a server from before A585 kept a picture by, which doesn't say what
/// it holds.
const _oldId = '20261106T143200.000Z-pasted-1432.png';

final _withOldPicture = Note(
  id: 'e1a2b3c4-5d6e-4f70-8a9b-0c1d2e3f4b11',
  project: Projects.kestrel.id,
  title: 'The hint under Search',
  text: 'It stands here [image 1] today.',
  images: const [NoteImage.kept(_oldId)],
  updatedAt: DateTime(2026, 11, 6, 14, 40),
);

/// The app over [backend], with nothing open.
ProviderContainer appOver(Backend backend) {
  final container = ProviderContainer(
    overrides: [backendProvider.overrideWithValue(backend)],
  );
  addTearDown(container.dispose);
  return container;
}

/// Opens [project]'s Notes in the app of [container], until [leaveNotes].
Future<ProviderSubscription<Notes>> openNotesIn(
  ProviderContainer container, [
  Project project = Projects.kestrel,
]) async {
  final open = container.listen(notesProvider(project.id), (_, _) {});
  await pumpEventQueue();
  return open;
}

/// Leaves the Notes that are [open].
Future<void> leaveNotes(ProviderSubscription<Notes> open) async {
  open.close();
  await pumpEventQueue();
}

/// kestrel's Notes over [backend], open.
Future<ProviderContainer> notesOver(Backend backend) async {
  final container = appOver(backend);
  await openNotesIn(container);
  return container;
}

/// Writes [text] in Where the reviews page goes, on another device of yours.
Future<void> rewriteOnThePc(FakeBackend backend, String text) async {
  await backend.saveNote(NotesState.reviews.copyWith(text: text));
}

/// Where the reviews page goes, as kestrel's Notes show it.
Note reviewsShownIn(ProviderContainer container) => container
    .read(notesProvider(Projects.kestrel.id))
    .notes
    .singleWhere((note) => note.id == NotesState.reviews.id);

/// Writes [before], the picture [bytes] and [after] in Where the reviews page
/// goes, and leaves it.
Future<void> writeAround(
  ProviderContainer container, {
  required String before,
  required List<int> bytes,
  required String after,
}) async {
  final notes = container.read(notesProvider(Projects.kestrel.id).notifier)
    ..open(NotesState.reviews.id);
  final mark = pasteIn(
    container,
    NotesState.reviews,
    YourImage(name: 'belt.png', bytes: Uint8List.fromList(bytes)),
  );
  writeWordsIn(container, NotesState.reviews, '$before $mark $after');
  notes.leave(NotesState.reviews.id);
  await pumpEventQueue();
}

/// Where the reviews page goes' words and pictures, as [backend] keeps them
/// in [project]; null where it isn't there.
Future<(String, int)?> reviewsIn(FakeBackend backend, Project project) async {
  for (final note in await backend.notes(project.id)) {
    if (note.id == NotesState.reviews.id) {
      return (note.text, note.images.length);
    }
  }
  return null;
}

/// Why the server refused each picture of Where the reviews page goes, as
/// kestrel's Notes show it.
List<String?> refusedInReviews(ProviderContainer container) => [
  for (final note in container.read(notesProvider(Projects.kestrel.id)).notes)
    if (note.id == NotesState.reviews.id)
      for (final image in note.images) image.image?.refused,
];

void main() {
  group(
    "Given Where the reviews page goes in kestrel's Notes, on a server that never takes the belt's picture,",
    () {
      late FakeBackend backend;
      late ProviderContainer container;

      setUp(() async {
        backend = kestrels()..boxDrafts.neverTakes = why;
        container = await notesOver(backend);
      });

      group(
        'when you write Like this:, the picture and Soon., and leave it,',
        () {
          setUp(
            () => writeAround(
              container,
              before: 'Like this:',
              bytes: belt,
              after: 'Soon.',
            ),
          );

          test('then the server keeps the words alone.', () async {
            expect(await reviewsIn(backend, Projects.kestrel), (
              'Like this:  Soon.',
              0,
            ));
          });

          test('then the note still holds the picture, with why.', () {
            expect(refusedInReviews(container), [why]);
          });
        },
      );
    },
  );

  group(
    "Given Where the reviews page goes in the phone's Notes, holding Like this:, a picture the server refused and Soon.,",
    () {
      late FakeBackend backend;
      late ProviderContainer phone;
      late ProviderSubscription<Notes> open;

      setUp(() async {
        backend = kestrels()..boxDrafts.neverTakes = why;
        phone = appOver(backend);
        open = await openNotesIn(phone);
        await writeAround(
          phone,
          before: 'Like this:',
          bytes: belt,
          after: 'Soon.',
        );
      });

      test('when you leave Notes and open it again, '
          'then the picture stands where you put it, with why.', () async {
        await leaveNotes(open);
        await openNotesIn(phone);

        expect(
          [reviewsShownIn(phone).text, refusedInReviews(phone)],
          [
            'Like this: [image 1] Soon.',
            [why],
          ],
        );
      });

      group(
        'when you leave Notes, write Beside the chats. in the note on the PC, and open Notes again on the phone,',
        () {
          setUp(() async {
            await leaveNotes(open);
            await rewriteOnThePc(backend, 'Beside the chats.');
            await openNotesIn(phone);
          });

          test(
            "then the note has the PC's words, and the picture after them, with why.",
            () {
              expect(
                [reviewsShownIn(phone).text, refusedInReviews(phone)],
                [
                  'Beside the chats.[image 1]',
                  [why],
                ],
              );
            },
          );

          test("then the server still has the PC's words.", () async {
            expect(await reviewsIn(backend, Projects.kestrel), (
              'Beside the chats.',
              0,
            ));
          });
        },
      );

      test(
        'when you write Beside the chats. in the note on the PC, and then Settled. after it on the phone, its Notes opened again, '
        'then the server has both.',
        () async {
          await leaveNotes(open);
          await rewriteOnThePc(backend, 'Beside the chats.');
          await openNotesIn(phone);

          final words = wordsIn(phone, NotesState.reviews);
          final notes = phone.read(notesProvider(Projects.kestrel.id).notifier)
            ..open(NotesState.reviews.id);
          writeWordsIn(phone, NotesState.reviews, '$words Settled.');
          notes.leave(NotesState.reviews.id);
          await pumpEventQueue();

          expect(await reviewsIn(backend, Projects.kestrel), (
            'Beside the chats. Settled.',
            0,
          ));
        },
      );
    },
  );

  group(
    "Given Where the reviews page goes in kestrel's Notes, left with Like this:, the belt's picture on its way up, and Soon.,",
    () {
      late FakeBackend backend;
      late Completer<void> there;
      late ProviderContainer container;

      setUp(() async {
        there = Completer<void>();
        backend = kestrels()..boxDrafts.putUpsWait.add(there.future);
        container = await notesOver(backend);
        await writeAround(
          container,
          before: 'Like this:',
          bytes: belt,
          after: 'Soon.',
        );
      });

      test(
        'when the picture gets there, '
        'then the server keeps the note with it, where you put it.',
        () async {
          there.complete();
          await pumpEventQueue();

          expect(
            [
              await reviewsIn(backend, Projects.kestrel),
              await keptFor(backend, NotesState.reviews.id),
            ],
            [
              ('Like this: [image 1] Soon.', 1),
              [belt],
            ],
          );
        },
      );

      test('when you move it to Basalt upkeep, and the picture gets there, '
          "then Basalt upkeep's Notes have it with the picture.", () async {
        container
            .read(notesProvider(Projects.kestrel.id).notifier)
            .moveTo(NotesState.reviews.id, Projects.basalt.id);
        await pumpEventQueue();
        there.complete();
        await pumpEventQueue();

        expect(
          [
            await reviewsIn(backend, Projects.kestrel),
            await reviewsIn(backend, Projects.basalt),
          ],
          [null, ('Like this: [image 1] Soon.', 1)],
        );
      });

      test(
        'when you move it to Basalt upkeep, and the server then refuses the picture, '
        "then Basalt upkeep's Notes have it, the picture where you put it with why.",
        () async {
          backend.boxDrafts.neverTakes = why;
          container
              .read(notesProvider(Projects.kestrel.id).notifier)
              .moveTo(NotesState.reviews.id, Projects.basalt.id);
          await pumpEventQueue();
          there.complete();
          await pumpEventQueue();

          await openNotesIn(container, Projects.basalt);

          final moved = shownIn(
            container,
            NotesState.reviews,
            project: Projects.basalt.id,
          )!;
          expect(
            [moved.text, moved.images.single.image!.refused],
            ['Like this: [image 1] Soon.', why],
          );
        },
      );
    },
  );

  test(
    "Given Where the reviews page goes in kestrel's Notes on Ruddr's server, left with Like this:, the belt's picture on its way up, and Soon., "
    'when you send the note to Search, and the picture gets there, '
    'then its agent gets it with the picture, which crossed once.',
    () async {
      final there = Completer<void>();
      final server = PictureServer()
        ..noteViews[Projects.kestrel.id.value] = [
          viewOfNote(NotesState.reviews),
        ]
        ..upsWait.add(there.future);
      final backend = ServerBackend(server);
      addTearDown(backend.end);
      final container = await notesOver(backend);
      await writeAround(
        container,
        before: 'Like this:',
        bytes: belt,
        after: 'Soon.',
      );

      container
          .read(notesProvider(Projects.kestrel.id).notifier)
          .sendTo(
            NotesState.reviews.id,
            chat: ChatState.search.id,
            name: 'Search',
          );
      await pumpEventQueue();
      final before = server.got.length;
      there.complete();
      await pumpEventQueue();

      expect(
        [before, server.got.single.pictures, server.up],
        [
          0,
          [belt],
          belt.length,
        ],
      );
    },
  );

  test(
    "Given Where the reviews page goes in kestrel's Notes, on a server that never takes the belt's picture and takes the dial's, "
    'when you write Belt: and its picture, Dial: and its picture, and leave it, '
    "then the server keeps the words with the dial's, and the note the belt's, with why.",
    () async {
      final backend = NoBelt();
      final container = await notesOver(backend);
      final id = NotesState.reviews.id;
      final notes = container.read(notesProvider(Projects.kestrel.id).notifier)
        ..open(id);
      final first = pasteIn(
        container,
        NotesState.reviews,
        YourImage(name: 'belt.png', bytes: belt),
      );
      final second = pasteIn(
        container,
        NotesState.reviews,
        YourImage(name: 'dial.png', bytes: dial),
      );

      writeWordsIn(container, NotesState.reviews, 'Belt: $first Dial: $second');
      notes.leave(id);
      await pumpEventQueue();

      expect(
        [
          await reviewsIn(backend, Projects.kestrel),
          await keptFor(backend, id),
          refusedInReviews(container),
        ],
        [
          ('Belt:  Dial: [image 1]', 1),
          [dial],
          [why, null],
        ],
      );
    },
  );

  test(
    "Given Where the reviews page goes in kestrel's Notes, on a server that takes a picture only in the note it goes in, "
    "when you write Like this:, the belt's picture and Soon., and leave it, "
    'then the server keeps the note with the picture.',
    () async {
      final backend = OlderServer();
      final container = await notesOver(backend);

      await writeAround(
        container,
        before: 'Like this:',
        bytes: belt,
        after: 'Soon.',
      );

      expect(
        [
          await reviewsIn(backend, Projects.kestrel),
          await keptFor(backend, NotesState.reviews.id),
        ],
        [
          ('Like this: [image 1] Soon.', 1),
          [belt],
        ],
      );
    },
  );

  test(
    "Given Where the reviews page goes in kestrel's Notes, on a server that refuses the belt's picture only in the note it goes in, "
    'when you write Like this:, the picture and Soon., and leave it, '
    'then the server keeps the words, and the note the picture, with why.',
    () async {
      final backend = OlderServer(refusing: why);
      final container = await notesOver(backend);

      await writeAround(
        container,
        before: 'Like this:',
        bytes: belt,
        after: 'Soon.',
      );

      expect(
        [
          await reviewsIn(backend, Projects.kestrel),
          refusedInReviews(container),
        ],
        [
          ('Like this:  Soon.', 0),
          [why],
        ],
      );
    },
  );

  group(
    "Given Where the reviews page goes open in the window, its server never taking the picture you pasted in it, and a moment passed,",
    () {
      final card = noteCard('Where the reviews page goes');

      Future<void> pasteRefused(WidgetTester tester) async {
        await openNotes(
          tester,
          kestrels()..boxDrafts.neverTakes = why,
          images: GivenImages(clipboard: belt),
        );
        await openAtEnd(tester, card);
        await pasteWithCtrlV(tester);
        await letItSave(tester);
      }

      testWidgets('when nothing else is done, '
          'then the picture stands over its words, and the clip says why.', (
        tester,
      ) async {
        await pasteRefused(tester);

        expect(inTheBox(noPicture), (pictures: 1, says: true));
      });

      testWidgets(
        'when you leave the note, '
        'then its picture stands dimmed under its words, and the clip still says why.',
        (tester) async {
          await pasteRefused(tester);

          FocusManager.instance.primaryFocus?.unfocus();
          await settle(tester);

          final shown = drawnOpacityOf(
            tester,
            imageOf(belt, within: shotsIn(card)),
          );
          expect(
            (dimmed: shown < 1, says: find.text(noPicture).evaluate().length),
            (dimmed: true, says: 1),
          );
        },
      );

      testWidgets('when you leave Notes and open it again, '
          'then the clip still says why.', (tester) async {
        await pasteRefused(tester);

        await showProject(tester, Projects.kestrel.id);
        await settle(tester);
        await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
        await settle(tester);

        expect(find.text(noPicture), findsOneWidget);
      });

      testWidgets('when you take the picture out, '
          'then nothing says why any more.', (tester) async {
        final semantics = tester.ensureSemantics();
        await pasteRefused(tester);

        await tester.tap(find.bySemanticsLabel('Remove image 1'));
        await settle(tester);

        expect(inTheBox(noPicture), (pictures: 0, says: false));
        await letItSave(tester);
        semantics.dispose();
      });
    },
  );

  testWidgets(
    'Given the note dialog open with The empty state needs a hint. and a picture the server never takes, '
    'when you click Keep, '
    'then the project keeps the words.',
    (tester) async {
      final backend = images.notesWithPicture()..boxDrafts.neverTakes = why;
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        overrides: [
          GivenImages(
            files: [YourImage(name: 'belt.png', bytes: belt)],
          ).override,
        ],
      );
      await deliver(tester);
      await showChat(tester, ChatState.retryFix.id);
      await openNoteDialog(tester);
      await writeNote(tester, 'The empty state needs a hint.');
      await tester.showKeyboard(noteBox);
      await tester.tap(inCorner(findTip('Attach an image')));
      await tester.pump();
      await tester.pump();

      await keepNote(tester);
      await settle(tester);

      expect(await textsOn(backend, Projects.pebbleSync), [
        ('The empty state needs a hint.', 0),
      ]);
    },
  );

  group(
    "Given kestrel's notes, one carrying a picture from before, slow to come,",
    () {
      final card = noteCard(_withOldPicture.title);

      testWidgets('when its Notes opens, '
          'then every note shows before the picture does.', (tester) async {
        final backend = SlowPicture();
        await openNotes(tester, backend);

        expect(
          (
            notes: titles(tester).length,
            picture: imageOf(
              images.picture,
              within: shotsIn(card),
            ).evaluate().length,
          ),
          (notes: NotesState.notes.length + 1, picture: 0),
        );
        backend.comes.complete();
        await settle(tester);
      });

      testWidgets('when its Notes opens and the picture comes, '
          'then it shows, read no larger than its place.', (tester) async {
        final backend = SlowPicture();
        await openNotes(tester, backend);

        backend.comes.complete();
        await settle(tester);

        expect(imageOf(images.picture, within: shotsIn(card)), findsOneWidget);
        expect(backend.asked, [isNotNull]);
      });
    },
  );
}
