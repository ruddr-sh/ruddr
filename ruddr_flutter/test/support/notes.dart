import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/composer_images.dart';
import 'package:ruddr_flutter/src/shell/note_boxes.dart';
import 'package:ruddr_flutter/src/shell/notes_state.dart';

// A note's boxes in an app with no window, as a test writes in them.

/// The words' box of [note], as the app of [container] knows it.
NoteWordsBox wordsBoxOf(Note note) => NoteWordsBox(note.project, note.id);

/// What the words' box of [note] holds in the app of [container], its pictures'
/// marks in it.
String wordsIn(ProviderContainer container, Note note) =>
    container.read(composerDraftsProvider)[wordsBoxOf(note)] ?? '';

/// Writes [words] in the words' box of [note], in place of what it held.
void writeWordsIn(ProviderContainer container, Note note, String words) =>
    container
        .read(composerDraftsProvider.notifier)
        .write(wordsBoxOf(note), words);

/// Pastes [image] in [note], and returns the mark that stands for it: it's in
/// the note once its words hold that.
String pasteIn(ProviderContainer container, Note note, YourImage image) =>
    container
        .read(composerImagesProvider.notifier)
        .mark(wordsBoxOf(note), [image])
        .single
        .mark;

/// [note] as its project's Notes show it in the app of [container]; null where
/// they don't.
Note? shownIn(ProviderContainer container, Note note, {ProjectId? project}) =>
    container
        .read(notesProvider(project ?? note.project))
        .notes
        .where((each) => each.id == note.id)
        .firstOrNull;
