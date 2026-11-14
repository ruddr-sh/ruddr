import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

import '../backend/backend.dart';
import '../model/project.dart';

// A project's notes as its Notes view shows and writes them (the shell page,
// notes; shell.md, *Notes stay plain* and *Notes show their last update*).

/// A project's notes, the last updated first, with what you wrote in them,
/// and the one open, which keeps its place while you write in it.
@immutable
class Notes {
  const Notes({
    this.notes = const [],
    this.read = false,
    this.open,
    this.added,
  });

  final List<Note> notes;

  /// Whether the server's notes were read, or failed to be: until then the
  /// list shows none, so that they show at once as they come.
  final bool read;

  /// The note open, by its id, whose title and text you write in.
  final String? open;

  /// The note + Note added last, by its id, whose title takes the focus.
  final String? added;
}

/// Each project's notes, read from the server as its Notes view opens. While
/// one of yours waits to be saved, or is being saved, they stay as you left
/// them, and Notes shows them so if it opens again meanwhile.
final notesProvider = NotifierProvider.autoDispose
    .family<NotesNotifier, Notes, ProjectId>(NotesNotifier.new);

class NotesNotifier extends Notifier<Notes> {
  NotesNotifier(this.project);

  final ProjectId project;

  /// How long after you stop writing in a note it is saved.
  static const saveAfter = Duration(seconds: 1);

  /// The backend the notes are read from and written to, kept for the saves
  /// that go as the view does.
  late Backend _backend;

  /// The notes as they are now, which [state] shows.
  var _notes = <Note>[];

  /// The notes written in since they were last saved, a save that failed
  /// included, by id.
  final _unsaved = <String>{};

  /// The notes the server has, or will once the save under way lands, by
  /// id: a delete of any other note asks nothing of it.
  final _known = <String>{};

  /// The save each note waits for, after you stop writing in it, by id.
  final _waits = <String, Timer>{};

  /// Each note's writes, one after another, in the order they were made.
  final _writes = <String, Future<void>>{};

  String? _open;
  String? _added;

  /// Whether the server's notes were read, or failed to be.
  var _wasRead = false;

  /// What keeps the notes while one of them waits to be saved, or is being
  /// saved, so that leaving Notes loses nothing.
  KeepAliveLink? _kept;

  @override
  Notes build() {
    _backend = ref.watch(backendProvider);
    ref
      // After the life-cycle's call, in which the notes can neither be kept
      // nor shown.
      ..onCancel(() => scheduleMicrotask(_gone))
      ..onDispose(_stopWaiting);
    unawaited(_read());
    return const Notes();
  }

  /// Reads the project's notes. The ones written here meanwhile stay as
  /// written, a new one too.
  Future<void> _read() async {
    final List<Note> read;
    try {
      read = await _backend.notes(project);
    } catch (error, stack) {
      _report(error, stack, 'while reading notes');
      if (!ref.mounted) return;
      _wasRead = true;
      _show(_notes);
      return;
    }
    if (!ref.mounted) return;
    _wasRead = true;
    final here = {for (final note in _notes) note.id: note};
    _known.addAll(read.map((note) => note.id));
    _show([
      for (final note in _notes)
        if (!read.any((each) => each.id == note.id)) note,
      for (final note in read)
        _unsaved.contains(note.id) ? here[note.id] ?? note : note,
    ]);
  }

  /// Adds a new note at the top, open, its title taking the focus, and
  /// returns its id. It is saved once you write in it; left empty, it goes
  /// away.
  String add() {
    _leave();
    final note = Note.newOn(project);
    _open = note.id;
    _added = note.id;
    _show([note, ..._notes]);
    return note.id;
  }

  /// Keeps a note of [title] and [text], written elsewhere, as the note
  /// dialog keeps one (design page 20, v2): saved at once, at the top until
  /// the server dates it, and opened nothing. Returns its id.
  String keep({required String title, required String text}) {
    final note = Note.newOn(project).copyWith(title: title, text: text);
    _notes = [note, ..._notes];
    _unsaved.add(note.id);
    _save(note.id);
    _show(_notes);
    return note.id;
  }

  /// Opens the note [id], leaving the one open.
  void open(String id) {
    if (_open == id) return;
    _leave();
    _open = id;
    _show(_notes);
  }

  /// Leaves the note [id], if it is the one open: it is saved now if you
  /// wrote in it, or goes away if it's new and empty, and it takes its place
  /// by its last update.
  void leave(String id) {
    if (_open != id) return;
    _leave();
    _show(_notes);
  }

  void _leave() {
    final id = _open;
    if (id == null) return;
    _open = null;
    if (_added == id) _added = null;
    final note = _noteOf(id);
    if (note == null) return;
    if (note.isEmpty && !_known.contains(id)) {
      _waits.remove(id)?.cancel();
      _unsaved.remove(id);
      _notes = [
        for (final each in _notes)
          if (each.id != id) each,
      ];
      _keep();
      return;
    }
    if (_unsaved.contains(id)) _save(id);
  }

  /// Writes [title] and [text] in the note [id], which is saved a moment
  /// after you stop.
  void write(String id, {String? title, String? text}) {
    final note = _noteOf(id);
    if (note == null) return;
    _notes = [
      for (final each in _notes)
        each.id == id ? each.copyWith(title: title, text: text) : each,
    ];
    _unsaved.add(id);
    _keep();
    _waits.remove(id)?.cancel();
    _waits[id] = Timer(saveAfter, () => _save(id));
    _show(_notes);
  }

  /// Deletes the note [id] at once. The server forgets it once any save of
  /// it under way has landed.
  void delete(String id) {
    _waits.remove(id)?.cancel();
    _unsaved.remove(id);
    if (_open == id) _open = null;
    if (_added == id) _added = null;
    _notes = [
      for (final each in _notes)
        if (each.id != id) each,
    ];
    _show(_notes);
    if (_known.remove(id)) {
      _write(id, () => _backend.deleteNote(id), 'while deleting a note');
    }
    _keep();
  }

  /// Saves the note [id] as it is now; the server's time dates it once the
  /// save lands. One that fails is still yours to save, kept as you wrote
  /// it, and saved again as you write in it or leave it, or as Notes goes.
  void _save(String id) {
    _waits.remove(id)?.cancel();
    final note = _noteOf(id);
    if (note == null || !_unsaved.remove(id)) return;
    _known.add(id);
    _write(id, () async {
      final Note saved;
      try {
        saved = await _backend.saveNote(note);
      } catch (_) {
        if (ref.mounted && _noteOf(id) != null) _unsaved.add(id);
        rethrow;
      }
      if (!ref.mounted) return;
      _notes = [
        for (final each in _notes)
          each.id == id ? each.copyWith(updatedAt: saved.updatedAt) : each,
      ];
      _show(_notes);
    }, 'while saving a note');
  }

  /// Runs [write] after the note [id]'s writes before it. One that fails is
  /// reported.
  void _write(String id, Future<void> Function() write, String doing) {
    final after = _writes[id] ?? Future<void>.value();
    final done = after.then((_) => write()).catchError((
      Object error,
      StackTrace stack,
    ) {
      _report(error, stack, doing);
    });
    _writes[id] = done;
    _keep();
    unawaited(
      done.whenComplete(() {
        if (identical(_writes[id], done)) _writes.remove(id);
        _keep();
      }),
    );
  }

  /// As Notes goes, leaves the note open and saves each written in since it
  /// was last saved.
  void _gone() {
    if (!ref.mounted) return;
    _leave();
    for (final id in [..._unsaved]) {
      _save(id);
    }
    _show(_notes);
  }

  /// Keeps the notes while one of them waits to be saved, or is being
  /// saved, and lets them go with Notes once none is.
  void _keep() {
    if (!ref.mounted) return;
    if (_unsaved.isNotEmpty || _writes.isNotEmpty) {
      _kept ??= ref.keepAlive();
    } else {
      _kept?.close();
      _kept = null;
    }
  }

  /// Stops the saves that wait for you to stop writing, as the notes go.
  void _stopWaiting() {
    for (final timer in _waits.values) {
      timer.cancel();
    }
    _waits.clear();
  }

  Note? _noteOf(String id) => _notes.where((note) => note.id == id).firstOrNull;

  /// Shows [notes], the last updated first, a new one before them, and the
  /// open one where it was.
  void _show(List<Note> notes) {
    final open = _open;
    final at = open == null
        ? -1
        : state.notes.indexWhere((note) => note.id == open);
    final kept = at < 0
        ? null
        : notes.where((note) => note.id == open).firstOrNull;
    final sorted = _byUpdate([
      for (final note in notes)
        if (note.id != kept?.id) note,
    ]);
    if (kept != null) sorted.insert(at.clamp(0, sorted.length), kept);
    _notes = sorted;
    state = Notes(
      notes: List.unmodifiable(sorted),
      read: _wasRead,
      open: open,
      added: _added,
    );
  }

  /// [notes], the one updated last first, one never saved before all, and
  /// those alike in the order they came.
  static List<Note> _byUpdate(List<Note> notes) {
    final indexed = notes.indexed.toList()
      ..sort((a, b) {
        final by = switch ((a.$2.updatedAt, b.$2.updatedAt)) {
          (null, null) => 0,
          (null, _) => -1,
          (_, null) => 1,
          (final a?, final b?) => b.compareTo(a),
        };
        return by != 0 ? by : a.$1.compareTo(b.$1);
      });
    return [for (final (_, note) in indexed) note];
  }
}

/// Reports [error], which came [doing], as the app's other refusals are.
void _report(Object error, StackTrace stack, String doing) {
  FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'ruddr',
      context: ErrorDescription(doing),
    ),
  );
}
