import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show NoteGone;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/note_parts.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

// A change of a note reaches the server as what changed, and nothing else of
// the note (A608); and a server from before that, which takes a note whole
// alone, gets it on the note as it last told it.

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
      late ServerBackend backend;
      late String placement;

      setUp(() async {
        api = FakeApi()
          ..lacks.addAll([
            'notes.setTitle', 'notes.setWords', //
            'notes.addPicture', 'notes.takePicture',
          ])
          ..noteViews[_pebbleSync.value] = [_retryWindow()];
        backend = backendOver(api);
        final [note] = await backend.notes(_pebbleSync);
        [placement] = NoteParts.placementsOf(note);
        api.calls.clear();
      });

      /// Two tries. written as its words, its picture before the period.
      Future<Note> twoTries() => backend.setNoteWords(
        _id,
        _pebbleSync,
        BoxDraft(
          text: 'Two tries.',
          images: [DraftImage(id: placement, name: 'tries.png', at: 9)],
        ),
      );

      List<Object?> saved() =>
          api.calls.lastWhere((call) => call.first == 'saveNote');

      test('when its title is written, '
          'then the note is saved with it, the rest as it was.', () async {
        await backend.setNoteTitle(_id, _pebbleSync, 'Retries');

        expect(saved(), [
          'saveNote',
          _id,
          5,
          'Retries',
          'Three tries [image 1], a minute apart.',
          '20261106T143200.000Z-tries.png',
        ]);
      });

      test('when its title is written, and then its words, '
          'then the note is saved with both.', () async {
        await backend.setNoteTitle(_id, _pebbleSync, 'Retries');
        await twoTries();

        expect(saved().skip(3), [
          'Retries',
          'Two tries[image 1].',
          '20261106T143200.000Z-tries.png',
        ]);
      });

      test('when its words are written with its title on its way, '
          'then the note is saved with both.', () async {
        final answer = api.holdsNoteSave = Completer<void>();
        final titled = backend.setNoteTitle(_id, _pebbleSync, 'Retries');
        await pumpEventQueue();
        final worded = twoTries();
        await pumpEventQueue();
        answer.complete();
        await Future.wait([titled, worded]);

        expect(saved().skip(3).take(2), ['Retries', 'Two tries[image 1].']);
      });

      test(
        "when its words are written with its title on its way, and the title's save fails, "
        'then the note is saved with the words, its title as it was.',
        () async {
          final answer = api.holdsNoteSave = Completer<void>();
          Object? failure;
          final titled = backend
              .setNoteTitle(_id, _pebbleSync, 'Retries')
              .then<void>((_) {}, onError: (Object error) => failure = error);
          await pumpEventQueue();
          final worded = twoTries();
          answer.completeError(StateError('The connection closed.'));
          await Future.wait([titled, worded]);

          expect(failure, isA<StateError>());
          expect(saved().skip(3).take(2), [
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
          final read = backend.notes(_pebbleSync);
          await backend.setNoteTitle(_id, _pebbleSync, 'Retries');
          answer.complete();
          await read;
          await twoTries();

          expect(saved().skip(3).take(2), ['Retries', 'Two tries[image 1].']);
        },
      );

      test('when a picture is put in it after Three, '
          'then the note is saved with it there, and known as put.', () async {
        final note = await backend.addNotePicture(
          _id,
          _pebbleSync,
          'dial',
          _dial,
          after: 'Three',
        );

        expect(
          [saved()[4], NoteParts.placementsOf(note).first],
          ['Three[image 1] tries [image 2], a minute apart.', 'dial'],
        );
      });
    },
  );
}
