@Tags(['server'])
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/pictures.dart' show pictureNameOf;
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart';
import 'package:ruddr_flutter/src/shell/note_boxes.dart';
import 'package:ruddr_flutter/src/shell/notes_state.dart';
import 'package:ruddr_flutter/src/widgets/beam.dart' show AvatarPalettes;

import '../support/begun.dart' show Device;
import '../support/images.dart' show gifDot;
import '../support/iroh.dart' show until;
import '../support/local_servers.dart' show reachLoopback;
import '../support/notes.dart';
import '../support/scratch_core.dart';
import '../support/started_server.dart';

final _dial = YourImage(name: 'dial.gif', bytes: gifDot);

/// A note as you write it on a phone whose PC's Ruddr is from before A608, and
/// takes it whole alone (A645): the phone's notes hold what the PC has of it,
/// and each change goes on that.
void main() {
  late ScratchCore core;
  late StartedServer server;
  late ServerBackend pc;
  late ServerBackend phones;
  late String token;
  late Project atlas;
  late Project tide;

  setUpAll(() async {
    reachLoopback();
    core = await ScratchCore.silent();
    addTearDown(core.stop);
    server = await StartedServer.start(
      core: core,
      lacks: {
        'notes.addPicture', 'notes.setTitle', //
        'notes.setWords', 'notes.takePicture',
      },
    );
    addTearDown(server.stop);
    ServerBackend app() {
      final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'))
        ..pairedToken = token;
      addTearDown(api.close);
      return ServerBackend(api, wait: (_) => const Duration(milliseconds: 20));
    }

    final pairing = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
    addTearDown(pairing.close);
    token = (await pairing.claimPairing(wire.DevicePlatform.linux, null)).token;
    pc = app();
    phones = app();
    Future<Project> made(String name) async => pc.makeProject(
      (await Directory('${core.home}/$name').create()).path,
      name: name,
      colour: AvatarPalettes.ruddr.first,
    );
    atlas = await made('atlas');
    tide = await made('tide');
  });

  /// Ruddr as it starts on [device], paired with the PC, no Notes of it open.
  Future<ProviderContainer> starts(Device device) async {
    final api = ClientApi.at(Uri.parse('http://127.0.0.1:${server.port}/'));
    addTearDown(api.close);
    final backend = ServerBackend(
      api,
      wait: (_) => const Duration(milliseconds: 20),
    );
    addTearDown(backend.end);
    await backend.startPairing(
      keep: MemoryTokens(token),
      platform: TargetPlatform.linux,
      phone: false,
    );
    final app = ProviderContainer(
      overrides: [backendProvider.overrideWithValue(backend), ...device.start],
    )..listen(boxDraftsProvider, (_, _) {});
    addTearDown(app.dispose);
    return app;
  }

  /// The note [id] as the PC keeps it in [project]; null where it isn't there.
  Future<Note?> kept(String id, Project project) async =>
      (await pc.notes(project.id)).where((note) => note.id == id).firstOrNull;

  /// The note [id] once the PC keeps it in [project] as [holds] says.
  Future<Note> keptOnce(
    String id,
    Project project,
    bool Function(Note note) holds,
  ) async {
    late Note note;
    await until(() async {
      final now = await kept(id, project);
      if (now == null || !holds(now)) return false;
      note = now;
      return true;
    }, what: 'the note on the PC');
    return note;
  }

  group(
    "Given atlas's Notes open on a phone, its PC's Ruddr taking a note whole alone,",
    () {
      late ProviderContainer phone;
      late ProviderSubscription<Notes> notes;

      setUp(() async {
        phone = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(phones)],
        );
        addTearDown(phone.dispose);
        notes = await _opens(phone, atlas);
      });

      test(
        'when you write the title and the words of a new note, a picture after them, all at once, '
        'then the PC has all three.',
        () async {
          final note = Note.newOn(atlas.id);
          phone.read(noteSyncProvider.notifier).begins(note);

          _titles(phone, note, 'Retries');
          writeWordsIn(
            phone,
            note,
            'Three tries.${pasteIn(phone, note, _dial)}',
          );
          _goes(phone, note);
          final has = await keptOnce(
            note.id,
            atlas,
            (kept) =>
                kept.title.isNotEmpty &&
                kept.text.isNotEmpty &&
                kept.images.isNotEmpty,
          );

          expect(
            (has.title, has.text, pictureNameOf(has.images.single.id!)),
            ('Retries', 'Three tries.[image 1]', 'dial.gif'),
          );
        },
      );

      test(
        'when you write its words as its picture goes, and then take the picture out, '
        'then the PC has the words without it.',
        () async {
          final note = await _saved(pc, Note.newOn(atlas.id), title: 'Dial');
          await until(() => shownIn(phone, note) != null, what: 'the note');

          final mark = pasteIn(phone, note, _dial);
          writeWordsIn(phone, note, 'The dial.$mark');
          _goes(phone, note);
          writeWordsIn(phone, note, 'The dial, close by.$mark');
          _goes(phone, note);
          await keptOnce(note.id, atlas, (kept) => kept.images.isNotEmpty);
          writeWordsIn(phone, note, 'The dial, close by.');
          _goes(phone, note);
          final has = await keptOnce(
            note.id,
            atlas,
            (kept) => kept.images.isEmpty && kept.text.contains('close by'),
          );

          expect((has.title, has.text), ('Dial', 'The dial, close by.'));
        },
      );

      test(
        'when its words are written on the PC, and then its title on the phone, '
        'then the PC has both.',
        () async {
          final note = await _saved(pc, Note.newOn(atlas.id), title: 'Window');
          await until(() => shownIn(phone, note) != null, what: 'the note');

          await _saved(pc, note, text: 'A minute apart.');
          await until(
            () => shownIn(phone, note)!.text.isNotEmpty,
            what: "the PC's words",
          );
          _titles(phone, note, 'Retry window');
          _goes(phone, note);
          final has = await keptOnce(
            note.id,
            atlas,
            (kept) => kept.title == 'Retry window',
          );

          expect(has.text, 'A minute apart.');
        },
      );

      test(
        "when its title is written on the phone, refused as the PC has just moved it to tide, and tide's Notes open there, "
        'then the PC has the title in tide, the words as they were.',
        () async {
          final note = await _saved(
            pc,
            Note.newOn(atlas.id),
            title: 'Window',
            text: 'A minute apart.',
          );
          await until(() => shownIn(phone, note) != null, what: 'the note');
          final refused = _refusals();

          // Its Notes put away, the phone hears nothing of the move.
          notes.close();
          await pumpEventQueue();
          await pc.moveNote(note.id, tide.id);
          _titles(phone, note, 'Retry window');
          _goes(phone, note);
          await until(() => refused.isNotEmpty, what: 'the refusal');
          await _opens(phone, tide);
          final has = await keptOnce(
            note.id,
            tide,
            (kept) => kept.title == 'Retry window',
          );

          expect(has.text, 'A minute apart.');
        },
      );
    },
  );

  group(
    'Given a phone closed after you wrote a title in one note, words in another and a new note, its PC away,',
    () {
      late Device device;
      late Note window;
      late Note dial;
      late Note retries;

      setUpAll(() async {
        window = await _saved(
          pc,
          Note.newOn(atlas.id),
          title: 'Window',
          text: 'A minute apart.[image 1]',
          image: _dial,
        );
        dial = await _saved(
          pc,
          Note.newOn(atlas.id),
          title: 'Dial',
          text: 'The dial.[image 1]',
          image: _dial,
        );
        retries = Note.newOn(atlas.id);
        device = Device();
        final phone = await starts(device);
        await _opens(phone, atlas);
        // What's on its way as the phone closes fails.
        _refusals();
        await server.restart(
          meanwhile: () async {
            _titles(phone, window, 'Retry window');
            writeWordsIn(
              phone,
              dial,
              wordsIn(phone, dial).replaceFirst('dial.', 'dial, close by.'),
            );
            phone.read(noteSyncProvider.notifier).begins(retries);
            _titles(phone, retries, 'Retries');
            writeWordsIn(phone, retries, 'Three tries.');
            await phone.read(draftSyncProvider).putDown();
            phone.dispose();
          },
        );
      });

      group('when it starts again with its PC back, its Notes closed,', () {
        late Note titled;
        late Note worded;
        late Note begun;

        setUpAll(() async {
          await starts(device);
          titled = await keptOnce(
            window.id,
            atlas,
            (kept) => kept.title == 'Retry window',
          );
          worded = await keptOnce(
            dial.id,
            atlas,
            (kept) => kept.text.startsWith('The dial, close by.'),
          );
          begun = await keptOnce(
            retries.id,
            atlas,
            (kept) => kept.title.isNotEmpty && kept.text.isNotEmpty,
          );
        });

        test(
          'then the PC has the title you wrote, with the words and the picture of its note.',
          () {
            expect(
              (titled.title, titled.text, titled.images.single.id),
              (
                'Retry window',
                'A minute apart.[image 1]',
                window.images.single.id,
              ),
            );
          },
        );

        test(
          'then the PC has the words you wrote, with the title and the picture of their note.',
          () {
            expect(
              (worded.title, worded.text, worded.images.single.id),
              ('Dial', 'The dial, close by.[image 1]', dial.images.single.id),
            );
          },
        );

        test('then the PC has the new note.', () {
          expect((begun.title, begun.text), ('Retries', 'Three tries.'));
        });
      });
    },
  );
}

/// Opens [project]'s Notes on [phone], and waits until they're read.
Future<ProviderSubscription<Notes>> _opens(
  ProviderContainer phone,
  Project project,
) async {
  final notes = phone.listen(notesProvider(project.id), (_, _) {});
  await until(() => notes.read().read, what: "the project's notes");
  return notes;
}

/// Writes [title] as [note]'s on [phone].
void _titles(ProviderContainer phone, Note note, String title) =>
    phone.read(notesProvider(note.project).notifier).writeTitle(note.id, title);

/// What you wrote in [note] on [phone] goes, as once you pause.
void _goes(ProviderContainer phone, Note note) =>
    phone.read(noteSyncProvider.notifier).goesNow(note.id);

/// Saves [note] whole on [pc] with [title], [text] and [image], as its own app
/// does.
Future<Note> _saved(
  ServerBackend pc,
  Note note, {
  String? title,
  String? text,
  YourImage? image,
}) => pc.saveNote(
  note.copyWith(
    title: title,
    text: text,
    images: image == null ? null : [NoteImage.added(image)],
  ),
);

/// What Ruddr reports from here on, none of it a failure of the test.
List<Object> _refusals() {
  final reported = <Object>[];
  final before = FlutterError.onError;
  FlutterError.onError = (details) => reported.add(details.exception);
  addTearDown(() => FlutterError.onError = before);
  return reported;
}
