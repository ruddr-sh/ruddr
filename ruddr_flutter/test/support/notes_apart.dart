import 'dart:async';

import 'package:clock/clock.dart' show Clock;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/picture.dart' show InNote;
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart';
import 'package:ruddr_flutter/src/shell/notes_state.dart';
import 'package:ruddr_flutter/src/shell/sends_go_on.dart'
    show sendsGoOnProvider;
import 'package:ruddr_flutter/src/shell/time.dart' show clockProvider;

import 'app.dart' show drawingClock;
import 'begun.dart' show Device;
import 'cut_off.dart';
import 'fixtures.dart';
import 'notes.dart';

// One note on two of your devices, one of them out of the server's reach
// (A608): the phone, an app with no window, whose connection goes and comes
// back, and the PC, whose changes reach the server meanwhile.

/// kestrel's three notes on a server whose connection to the phone can go
/// ([CutOff.goAway]) and come back.
final class NotesApart extends CutOff {
  NotesApart()
    : super(
        chats: const [],
        projects: ProjectState.projects,
        notes: {Projects.kestrel.id: NotesState.notes},
        clock: drawingClock(),
      );

  var _onThePc = false;
  var _isAway = false;

  /// What the phone's next picture waits on, its connection there.
  Completer<void>? holdsPicture;

  /// What the phone's next read of its notes waits on, its connection there.
  Completer<void>? holdsRead;

  /// Whether the answer to the phone's next change of a note is lost, once the
  /// server took it.
  var losesNextNote = false;

  /// Makes [change] on the PC, which reaches the server at once.
  Future<Note> onThePc(Future<Note> Function(NotesApart server) change) {
    _onThePc = true;
    try {
      return change(this);
    } finally {
      _onThePc = false;
    }
  }

  @override
  Future<Note> takesNoteChange(
    String note,
    Future<Note> Function() change,
  ) async {
    if (_onThePc) return change();
    await reaches();
    final made = await change();
    if (losesNextNote) {
      losesNextNote = false;
      throw StateError('The connection closed.');
    }
    return made;
  }

  @override
  Future<String?> putUpImage(YourImage image) async {
    if (_onThePc) return boxDrafts.putUp(image);
    await holdsPicture?.future;
    return super.putUpImage(image);
  }

  @override
  Future<Note> moveNote(String id, ProjectId project) async {
    if (!_onThePc) await reaches();
    return super.moveNote(id, project);
  }

  @override
  Future<void> deleteNote(String id) async {
    await reaches();
    return super.deleteNote(id);
  }

  @override
  void goAway() {
    _isAway = true;
    super.goAway();
  }

  @override
  void comeBack() {
    _isAway = false;
    super.comeBack();
    projects = projects;
  }

  /// The projects as the phone hears them: what changed while its connection
  /// was gone, once it's back.
  @override
  Stream<List<Project>> watchProjects() =>
      super.watchProjects().where((_) => !_isAway);

  @override
  Future<List<Note>> notes(ProjectId project) async {
    final held = holdsRead;
    holdsRead = null;
    await held?.future;
    await reaches();
    return super.notes(project);
  }

  /// How many bytes [note]'s picture [id] is on the server.
  Future<int> sizeOf(Note note, String id) async =>
      (await readPicture(id, InNote(note.id))).bytes.length;

  /// The notes the server has in [project].
  Future<List<Note>> notesIn(Project project) => super.notes(project.id);

  /// The note [of]'s title and text as the server has them in [project], its
  /// own unless given; null where it isn't there.
  Future<(String, String)?> has(Note of, {Project? project}) async {
    for (final note in await super.notes(project?.id ?? of.project)) {
      if (note.id == of.id) return (note.title, note.text);
    }
    return null;
  }
}

/// The phone, its kestrel's Notes open.
final class Phone {
  Phone(this.server) : _clock = drawingClock();

  final NotesApart server;
  final Clock _clock;
  final _device = Device();
  late ProviderContainer app;

  /// Whether the phone keeps anything of yours on it.
  bool get keeps => _device.keeps;

  /// Starts Ruddr on it, and opens [project]'s Notes.
  Future<void> opens(
    WidgetTester tester, {
    Project project = Projects.kestrel,
  }) async {
    app =
        ProviderContainer(
            overrides: [
              backendProvider.overrideWithValue(server),
              clockProvider.overrideWithValue(_clock),
              ...cutOffStart(server, sends: _device.file),
            ],
          )
          ..listen(boxDraftsProvider, (_, _) {})
          ..listen(sendsGoOnProvider, (_, _) {});
    await shows(tester, project);
  }

  /// Opens [project]'s Notes on it.
  Future<void> shows(WidgetTester tester, Project project) async {
    app.listen(notesProvider(project.id), (_, _) {});
    await goes(tester);
  }

  /// Quits it, what it has yet to send staying on it.
  Future<void> quits(WidgetTester tester) async {
    await app.read(draftSyncProvider).putDown();
    app.dispose();
    await tester.pump();
  }

  NotesNotifier notesOf(Project project) =>
      app.read(notesProvider(project.id).notifier);

  /// Writes [title] as [note]'s on it.
  void titles(Note note, String title) =>
      app.read(notesProvider(note.project).notifier).writeTitle(note.id, title);

  /// Writes [words] as [note]'s on it, its pictures' marks in them.
  void writes(Note note, String words) => writeWordsIn(app, note, words);

  /// Pastes [image] after [note]'s words on it, and returns its mark.
  String pastes(Note note, YourImage image) {
    final mark = pasteIn(app, note, image);
    writes(note, '${wordsIn(app, note)}$mark');
    return mark;
  }

  /// [note]'s title and text as it shows them; null where [project]'s Notes, or
  /// its own, don't.
  (String, String)? reads(Note note, {Project? project}) =>
      switch (shownIn(app, note, project: project?.id)) {
        Note(:final title, :final text) => (title, text),
        null => null,
      };
}

/// The connection to the phone goes, and it hears so.
Future<void> goAway(WidgetTester tester, NotesApart server) async {
  server.goAway();
  await tester.pump(const Duration(seconds: 5));
}

/// The connection to the phone is back, and what waited for it gets there.
Future<void> comesBack(WidgetTester tester, NotesApart server) async {
  server.comeBack();
  await goes(tester);
}

/// What you did a moment ago goes, and what that brings settles.
Future<void> goes(WidgetTester tester) async {
  await tester.pump(draftPause);
  await tester.pump();
  await tester.pump(draftPause);
  await tester.pump();
}
