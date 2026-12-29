import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/note_boxes.dart';
import 'package:ruddr_flutter/src/shell/notes_state.dart';

import '../support/fake_api.dart';
import '../support/notes.dart';
import 'projects_test.dart' show pebbleSyncView;
import 'server_backend_test.dart' show backendOver;

// A change of a note reaches the server as what changed, and nothing else of
// the note (A608); and a server from before that, which takes a note whole
// alone, gets it on the note as it last told the notes' state it (A645).

const _pebbleSync = ProjectId(5);
const _id = '0b6f3c1e-8f2a-4d7b-9c55-3e1a2b4c6d70';

/// Retry window, on pebble_sync, with one picture, as the server lists it.
wire.NoteView _retryWindow({List<String>? placements}) => wire.NoteView(
  id: _id,
  projectId: _pebbleSync.value,
  title: 'Retry window',
  text: 'Three tries [image 1], a minute apart.',
  images: ['20261106T143200.000Z-tries.png'],
  placements: placements,
  updatedAt: DateTime.utc(2026, 11, 6, 14, 32),
);

final _dial = YourImage(
  name: 'dial.png',
  bytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2]),
);

void main() {
  group('Given pebble_sync\'s note Retry window, read, with one picture,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() async {
      api = FakeApi()
        ..noteViews[_pebbleSync.value] = [
          _retryWindow(placements: ['tries']),
        ];
      backend = backendOver(api);
      await backend.notes(_pebbleSync);
      api.calls.clear();
    });

    test('when its title is written, '
        'then the server gets the title alone.', () async {
      await backend.setNoteTitle(_id, _pebbleSync, 'Retries');

      expect(api.calls, [
        ['setNoteTitle', _id, 5, 'Retries'],
      ]);
    });

    test('when its words are written, '
        'then the server gets them with where its picture stands.', () async {
      await backend.setNoteWords(
        _id,
        _pebbleSync,
        const BoxDraft(
          text: 'Two tries.',
          images: [DraftImage(id: 'tries', name: 'tries.png', at: 9)],
        ),
      );

      expect(api.calls, [
        ['setNoteWords', _id, 5, 'Two tries.', 'tries@9'],
      ]);
    });

    test('when a picture is put in it, '
        'then the server gets it with the words before it.', () async {
      await backend.addNotePicture(
        _id,
        _pebbleSync,
        'dial',
        _dial,
        after: 'Three',
      );

      expect(api.calls.where((call) => call.first == 'addNotePicture'), [
        ['addNotePicture', _id, 5, 'dial', 'dial.png', 'Three'],
      ]);
    });

    test('when it was deleted on another device, and its title is written, '
        'then the app hears that it is gone.', () async {
      api.noteRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.gone,
        message: 'note $_id was deleted',
      );

      Object? refusal;
      try {
        await backend.setNoteTitle(_id, _pebbleSync, 'Retries');
      } on NoteGone catch (error) {
        refusal = error;
      }

      expect(refusal, isA<NoteGone>());
    });

    test('when it went to GitHub as an issue, and its title is written, '
        'then the app hears that it is an issue now.', () async {
      api.noteRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.gone,
        message: 'note $_id was deleted',
        issue: 'https://github.com/acme/pebble-sync/issues/9',
      );

      Object? refusal;
      try {
        await backend.setNoteTitle(_id, _pebbleSync, 'Retries');
      } on NoteGone catch (error) {
        refusal = error;
      }

      expect(
        refusal,
        isA<NoteGone>().having((gone) => gone.issue, 'issue', isTrue),
      );
    });
  });

  group(
    'Given the note Retry window, read, with one picture, on a server that takes a note whole alone,',
    () {
      late FakeApi api;
      late ProviderContainer app;
      late Note note;
      late String picture;

      setUp(() async {
        api = FakeApi()
          ..lacks.addAll([
            'notes.setTitle', 'notes.setWords', //
            'notes.addPicture', 'notes.takePicture',
          ])
          ..noteViews[_pebbleSync.value] = [_retryWindow()];
        app = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(backendOver(api))],
        );
        addTearDown(app.dispose);
        app.listen(notesProvider(_pebbleSync), (_, _) {});
        await pumpEventQueue();
        [note] = app.read(notesProvider(_pebbleSync)).notes;
        picture = app
            .read(composerImagesProvider)[wordsBoxOf(note)]!
            .single
            .mark;
        api.calls.clear();
      });

      /// What you wrote in the note goes now, and gets as far as it can.
      Future<void> goes() {
        app.read(noteSyncProvider.notifier).goesNow(_id);
        return pumpEventQueue();
      }

      Future<void> titles(String title) {
        app.read(notesProvider(_pebbleSync).notifier).writeTitle(_id, title);
        return goes();
      }

      Future<void> writes(String words) {
        writeWordsIn(app, note, words);
        return goes();
      }

      List<List<Object?>> saves() => [
        for (final call in api.calls)
          if (call.first == 'saveNote') call,
      ];

      test('when its title is written, '
          'then the note is saved with it, the rest as it was.', () async {
        await titles('Retries');

        expect(saves(), [
          [
            'saveNote',
            _id,
            5,
            'Retries',
            'Three tries [image 1], a minute apart.',
            '20261106T143200.000Z-tries.png',
          ],
        ]);
      });

      test('when its title is written, and then its words, '
          'then the note is saved with both.', () async {
        await titles('Retries');
        await writes('Two tries$picture.');

        expect(saves().last.skip(3), [
          'Retries',
          'Two tries[image 1].',
          '20261106T143200.000Z-tries.png',
        ]);
      });

      test('when its words are written with its title on its way, '
          'then the note is saved with both.', () async {
        final answer = api.holdsNoteSave = Completer<void>();
        await titles('Retries');
        await writes('Two tries$picture.');
        answer.complete();
        await pumpEventQueue();

        expect(saves().last.skip(3).take(2), [
          'Retries',
          'Two tries[image 1].',
        ]);
      });

      test(
        "when its words are written with its title on its way, and the title's save fails, "
        'then the note is saved with the words, its title as it was.',
        () async {
          final answer = api.holdsNoteSave = Completer<void>();
          await titles('Retries');
          await writes('Two tries$picture.');
          await _reported(() async {
            answer.completeError(StateError('The connection closed.'));
            await pumpEventQueue();
          });

          expect(saves()[1].skip(3).take(2), [
            'Retry window',
            'Two tries[image 1].',
          ]);
        },
      );

      test(
        "when its title is written while pebble_sync's notes are read again, and then its words, "
        'then the note is saved with both.',
        () async {
          final answer = api.holdsNotes = Completer<void>();
          await api.tellProjects(
            wire.ProjectEvent(
              kind: wire.ProjectEventKind.snapshot,
              projects: [
                pebbleSyncView(
                  notes: 1,
                ).copyWith(notesMovedAt: DateTime.utc(2026, 11, 9, 14)),
              ],
            ),
          );
          await titles('Retries');
          answer.complete();
          await pumpEventQueue();
          await writes('Two tries$picture.');

          expect(saves().last.skip(3).take(2), [
            'Retries',
            'Two tries[image 1].',
          ]);
        },
      );

      test('when a picture is put in it after Three, '
          'then the note is saved with it there, and stands so.', () async {
        final dial = pasteIn(app, note, _dial);
        await writes('Three$dial tries $picture, a minute apart.');

        const put = 'Three[image 1] tries [image 2], a minute apart.';
        expect([saves().last[4], shownIn(app, note)!.text], [put, put]);
      });

      test('when it is moved to Larch with a picture on its way, '
          'then it moves once it is saved with that.', () async {
        final answer = api.holdsNoteSave = Completer<void>();
        final dial = pasteIn(app, note, _dial);
        await writes('Three$dial tries $picture, a minute apart.');
        final moved = app
            .read(noteSyncProvider.notifier)
            .moves(_id, const ProjectId(1));
        await pumpEventQueue();
        answer.complete();
        await moved;

        expect([
          for (final call in api.calls) call.first,
        ], containsAllInOrder(['saveNote', 'moveNote']));
        expect(saves().map((save) => save[2]), everyElement(5));
      });

      test(
        'when it is moved to Larch as a picture goes in it, and the server says meanwhile that it takes none apart, '
        'then it is saved with that in Larch.',
        () async {
          final answer = api.holdsNotePicture = Completer<void>();
          final moves = api.holdsNoteMove = Completer<void>();
          final dial = pasteIn(app, note, _dial);
          await writes('Three$dial tries $picture, a minute apart.');
          final moved = app
              .read(noteSyncProvider.notifier)
              .moves(_id, const ProjectId(1));
          await pumpEventQueue();
          answer.complete();
          await pumpEventQueue();
          moves.complete();
          await moved;
          await pumpEventQueue();

          expect(saves().map((save) => save[2]), [1]);
        },
      );

      test(
        'when it is let go of with its title on its way and its words behind it, '
        'then its words go no more.',
        () async {
          final answer = api.holdsNoteSave = Completer<void>();
          await titles('Retries');
          await writes('Two tries$picture.');
          final gone = app.read(noteSyncProvider.notifier).letsGo(_id);
          answer.complete();
          await gone;

          expect(saves().map((save) => save[4]), [
            'Three tries [image 1], a minute apart.',
          ]);
        },
      );
    },
  );
}

/// What Ruddr reports as [act] runs, none of it a failure of the test.
Future<List<Object>> _reported(Future<void> Function() act) async {
  final reported = <Object>[];
  final before = FlutterError.onError;
  FlutterError.onError = (details) => reported.add(details.exception);
  try {
    await act();
  } finally {
    FlutterError.onError = before;
  }
  return reported;
}
