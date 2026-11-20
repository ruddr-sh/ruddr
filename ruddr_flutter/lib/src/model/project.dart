import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import 'thread.dart';

/// A project's id: the server's project row (SPEC §19).
extension type const ProjectId(int value) {}

/// The colours a project's avatars are drawn in (shell.md, *Avatars*): one
/// of the five palettes the server names by their keys, or the five shades
/// of the one colour picked for it (agents.md, *A project of your own*;
/// S106). The app maps each to its colours (`AvatarPalettes`).
@immutable
sealed class ProjectPalette {
  const ProjectPalette();

  /// The five shades of [colour], the one picked for its project.
  const factory ProjectPalette.of(Color colour) = PickedPalette;

  /// Larch's.
  static const warm = NamedPalette.warm;

  /// field_notebook's.
  static const green = NamedPalette.green;

  /// pebble_sync's.
  static const purple = NamedPalette.purple;

  /// Basalt upkeep's.
  static const blue = NamedPalette.blue;

  /// herdr's, and that of a project the server hasn't named yet.
  static const teal = NamedPalette.teal;
}

/// One of the five palettes the server names, by its key, as a project made
/// before New project has until you pick its colour.
enum NamedPalette implements ProjectPalette { warm, green, purple, blue, teal }

/// The five shades of the one colour picked for a project, in New project
/// or from its Overview (S106).
final class PickedPalette extends ProjectPalette {
  const PickedPalette(this.colour);

  /// The colour picked, its shades' main one.
  final Color colour;

  @override
  bool operator ==(Object other) =>
      other is PickedPalette && other.colour == colour;

  @override
  int get hashCode => colour.hashCode;

  @override
  String toString() => 'PickedPalette($colour)';
}

/// A folder New project offers (S106; agents.md, *A project of your own*):
/// a repository on this machine with no project yet, as Bring in finds it,
/// by its folder's name and the folder, absolute.
@immutable
class ProjectFolder {
  const ProjectFolder({required this.name, required this.folder});

  final String name;
  final String folder;

  @override
  bool operator ==(Object other) =>
      other is ProjectFolder && other.name == name && other.folder == folder;

  @override
  int get hashCode => Object.hash(name, folder);

  @override
  String toString() => 'ProjectFolder($name, $folder)';
}

/// A project's rename while it runs (S129; agents.md, *Rename*): the name
/// it takes, its folder's too, and whether it waits for a land or a review
/// running in it to end before anything moves.
@immutable
class ProjectRenaming {
  const ProjectRenaming({required this.name, this.waiting = false});

  final String name;
  final bool waiting;

  @override
  bool operator ==(Object other) =>
      other is ProjectRenaming &&
      other.name == name &&
      other.waiting == waiting;

  @override
  int get hashCode => Object.hash(name, waiting);

  @override
  String toString() => 'ProjectRenaming($name, waiting: $waiting)';
}

/// A project (SPEC §19): a folder its chats run in, named after it, with its
/// palette, how many notes it has, and its rename while one runs.
@immutable
class Project {
  const Project({
    required this.id,
    required this.name,
    required this.folder,
    required this.palette,
    this.notes = 0,
    this.renaming,
  });

  final ProjectId id;

  /// Its folder's name, as the server names it.
  final String name;

  /// Its folder, absolute, as the server has it.
  final String folder;

  final ProjectPalette palette;

  /// How many notes it has.
  final int notes;

  /// Its rename while it runs; null otherwise.
  final ProjectRenaming? renaming;

  /// It with [notes] notes.
  Project withNotes(int notes) => Project(
    id: id,
    name: name,
    folder: folder,
    palette: palette,
    notes: notes,
    renaming: renaming,
  );

  /// It drawn in [palette], as a colour tried on it.
  Project withPalette(ProjectPalette palette) => Project(
    id: id,
    name: name,
    folder: folder,
    palette: palette,
    notes: notes,
    renaming: renaming,
  );

  /// It renamed [name], its folder [folder], as the server keeps it once
  /// it moved, or with its [renaming] while it does.
  Project renamed({
    String? name,
    String? folder,
    required ProjectRenaming? renaming,
  }) => Project(
    id: id,
    name: name ?? this.name,
    folder: folder ?? this.folder,
    palette: palette,
    notes: notes,
    renaming: renaming,
  );

  @override
  bool operator ==(Object other) =>
      other is Project &&
      other.id == id &&
      other.name == name &&
      other.folder == folder &&
      other.palette == palette &&
      other.notes == notes &&
      other.renaming == renaming;

  @override
  int get hashCode => Object.hash(id, name, folder, palette, notes, renaming);

  @override
  String toString() => 'Project(${id.value}, $name)';
}

/// A note of yours on a project (shell.md, *Notes stay plain*): a title and
/// some text, with the images the text carries (L114), and when the server
/// last saved it.
@immutable
class Note {
  const Note({
    required this.id,
    required this.project,
    this.title = '',
    this.text = '',
    this.images = const [],
    this.updatedAt,
  });

  /// A new note on [project], with an id of its own, as the app makes one.
  Note.newOn(this.project)
    : id = newNoteId(),
      title = '',
      text = '',
      images = const [],
      updatedAt = null;

  /// Its id: a UUID v4 the app made, never used again.
  final String id;

  final ProjectId project;
  final String title;

  /// Its words, each image's marker in them as its token, `[image 1]`, as
  /// a message's go (A66).
  final String text;

  /// The images its [text] carries, image N the Nth (L114).
  final List<NoteImage> images;

  /// When the server last saved it; null until it has.
  final DateTime? updatedAt;

  /// Whether it holds nothing: no title, no text and no image.
  bool get isEmpty =>
      title.trim().isEmpty && text.trim().isEmpty && images.isEmpty;

  Note copyWith({
    String? title,
    String? text,
    List<NoteImage>? images,
    DateTime? updatedAt,
  }) => Note(
    id: id,
    project: project,
    title: title ?? this.title,
    text: text ?? this.text,
    images: images ?? this.images,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  @override
  bool operator ==(Object other) =>
      other is Note &&
      other.id == id &&
      other.project == project &&
      other.title == title &&
      other.text == text &&
      listEquals(other.images, images) &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode =>
      Object.hash(id, project, title, text, Object.hashAll(images), updatedAt);

  @override
  String toString() => 'Note($id, $title)';
}

/// An image a note's text carries (L114): one the server keeps, by its
/// [id], with its [image] once this device has read it, or one you put in
/// it here, its [image] alone until a save of it lands. Each is its own, as
/// each chip is.
@immutable
final class NoteImage {
  /// One the server keeps as [id], read as [image] when it is.
  const NoteImage.kept(String this.id, {this.image});

  /// One you put in the note, which the next save carries.
  const NoteImage.added(YourImage this.image) : id = null;

  /// Its id where the server keeps it; null until a save lands it.
  final String? id;

  /// Its name and bytes, once this device has them.
  final YourImage? image;

  @override
  String toString() => 'NoteImage(${id ?? image?.name})';
}

/// [sent]'s images as a save of it landed, the server naming them [saved],
/// in the same places: each new one kept by the id it got there, with its
/// bytes still (L114).
List<NoteImage> keptImagesOf(Note sent, List<NoteImage> saved) => [
  for (final (index, image) in sent.images.indexed)
    switch ((image.id, index < saved.length ? saved[index].id : null)) {
      (null, final id?) => NoteImage.kept(id, image: image.image),
      _ => image,
    },
];

final _random = math.Random.secure();

/// A UUID v4, in lower case, as a new note's id (SPEC §19: the app makes
/// it).
String newNoteId() {
  final bytes = List.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = [
    for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0'),
  ];
  return [
    hex.sublist(0, 4).join(),
    hex.sublist(4, 6).join(),
    hex.sublist(6, 8).join(),
    hex.sublist(8, 10).join(),
    hex.sublist(10).join(),
  ].join('-');
}
