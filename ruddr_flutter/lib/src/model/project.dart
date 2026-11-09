import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// A project's id: the server's project row (SPEC §19).
extension type const ProjectId(int value) {}

/// The colours a project's avatars are drawn in, by the key the server gives
/// each project (shell.md, *Avatars*): the app maps each to its colours.
enum ProjectPalette {
  /// Larch's.
  warm,

  /// field_notebook's.
  green,

  /// pebble_sync's.
  purple,

  /// Basalt upkeep's.
  blue,

  /// herdr's, and that of a project the server hasn't named yet.
  teal,
}

/// A project (SPEC §19): a folder its chats run in, named after it, with its
/// palette and how many notes it has.
@immutable
class Project {
  const Project({
    required this.id,
    required this.name,
    required this.folder,
    required this.palette,
    this.notes = 0,
  });

  final ProjectId id;

  /// Its folder's name, as the server names it.
  final String name;

  /// Its folder, absolute, as the server has it.
  final String folder;

  final ProjectPalette palette;

  /// How many notes it has.
  final int notes;

  /// It with [notes] notes.
  Project withNotes(int notes) => Project(
    id: id,
    name: name,
    folder: folder,
    palette: palette,
    notes: notes,
  );

  @override
  bool operator ==(Object other) =>
      other is Project &&
      other.id == id &&
      other.name == name &&
      other.folder == folder &&
      other.palette == palette &&
      other.notes == notes;

  @override
  int get hashCode => Object.hash(id, name, folder, palette, notes);

  @override
  String toString() => 'Project(${id.value}, $name)';
}

/// A note of yours on a project (shell.md, *Notes stay plain*): a title and
/// some text, and when the server last saved it.
@immutable
class Note {
  const Note({
    required this.id,
    required this.project,
    this.title = '',
    this.text = '',
    this.updatedAt,
  });

  /// A new note on [project], with an id of its own, as the app makes one.
  Note.newOn(this.project)
    : id = newNoteId(),
      title = '',
      text = '',
      updatedAt = null;

  /// Its id: a UUID v4 the app made, never used again.
  final String id;

  final ProjectId project;
  final String title;
  final String text;

  /// When the server last saved it; null until it has.
  final DateTime? updatedAt;

  /// Whether it holds nothing: no title and no text.
  bool get isEmpty => title.trim().isEmpty && text.trim().isEmpty;

  Note copyWith({String? title, String? text, DateTime? updatedAt}) => Note(
    id: id,
    project: project,
    title: title ?? this.title,
    text: text ?? this.text,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  @override
  bool operator ==(Object other) =>
      other is Note &&
      other.id == id &&
      other.project == project &&
      other.title == title &&
      other.text == text &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, project, title, text, updatedAt);

  @override
  String toString() => 'Note($id, $title)';
}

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
