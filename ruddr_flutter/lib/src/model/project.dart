import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:ruddr_client/message_words.dart' show lineWordsOf;

import 'chat.dart';
import 'shortcuts.dart' show MessageChip;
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

  /// kestrel's, and that of a project the server hasn't named yet.
  static const teal = NamedPalette.teal;

  /// No project's greys (agents.md, *Chats with no project*; design page
  /// 64): a chat's in no project, which only such a chat is drawn in.
  static const noProject = NoProjectPalette._();
}

/// One of the five palettes the server names, by its key, as a project made
/// before New project has until you pick its colour.
enum NamedPalette implements ProjectPalette { warm, green, purple, blue, teal }

/// No project's greys, a chat's in no project ([ProjectPalette.noProject]):
/// no project's own, as no project has a colour to pick.
final class NoProjectPalette extends ProjectPalette {
  const NoProjectPalette._();

  @override
  String toString() => 'ProjectPalette.noProject';
}

/// No project's own folder, as a new chat's launch names it (S353;
/// agents.md, *Chats with no project*): under the home of the server's
/// machine, where the server makes the chat a folder of its own, by its
/// number, `~/.ruddr/agents/no_project/<its number>`.
const noProjectFolder = '~/.ruddr/agents/no_project';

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

/// What the server's work in a project's folder is (L199).
enum FolderWorkKind { land, review }

/// The server's work in a project's folder that its rename waits for
/// (L199): a land and its units, or a unit's review; a review of a PR or a
/// branch names no unit.
@immutable
class FolderWork {
  const FolderWork(this.kind, this.units);

  final FolderWorkKind kind;

  /// Its units' ids, as A126, in the order the land or review names them.
  final List<String> units;

  @override
  bool operator ==(Object other) =>
      other is FolderWork &&
      other.kind == kind &&
      listEquals(other.units, units);

  @override
  int get hashCode => Object.hash(kind, Object.hashAll(units));

  @override
  String toString() => 'FolderWork(${kind.name}, $units)';
}

/// A project's rename while it runs (S129; agents.md, *Rename*): the name
/// it takes, its folder's too, and whether it waits for a land or a review
/// running in it to end before anything moves, and which ([waitsFor],
/// L199) when the server says.
@immutable
class ProjectRenaming {
  const ProjectRenaming({
    required this.name,
    this.waiting = false,
    this.waitsFor,
  });

  final String name;
  final bool waiting;
  final FolderWork? waitsFor;

  @override
  bool operator ==(Object other) =>
      other is ProjectRenaming &&
      other.name == name &&
      other.waiting == waiting &&
      other.waitsFor == waitsFor;

  @override
  int get hashCode => Object.hash(name, waiting, waitsFor);

  @override
  String toString() =>
      'ProjectRenaming($name, waiting: $waiting, waitsFor: $waitsFor)';
}

/// A project's repository on GitHub beside the other one its folder holds
/// (S673; github.md, *Which repository a project reads*): your fork and its
/// source, both among the folder's remotes, as GitHub named the fork's
/// parent, each as `owner/name`, and which of the two gh reads in this
/// folder. The repository's name in its PRs' head opens these two.
@immutable
class GitHubFork {
  const GitHubFork({
    required this.source,
    required this.fork,
    required this.ghDefault,
  });

  /// The source of your fork.
  final String source;

  /// Your fork.
  final String fork;

  /// Which of the two gh reads in this folder: [source] or [fork]. gh
  /// keeps its own default; Ruddr writes nothing there.
  final String ghDefault;

  /// The two, the source first, as the door lists them.
  List<String> get both => [source, fork];

  @override
  bool operator ==(Object other) =>
      other is GitHubFork &&
      other.source == source &&
      other.fork == fork &&
      other.ghDefault == ghDefault;

  @override
  int get hashCode => Object.hash(source, fork, ghDefault);

  @override
  String toString() => 'GitHubFork($source, $fork, gh: $ghDefault)';
}

/// How many pull requests a repository has open (S673), `owner/name`, as
/// the door to a project's two repositories shows each: [open] is null
/// where GitHub can't say now.
@immutable
class RepositoryPulls {
  const RepositoryPulls(this.repository, {required this.open});

  final String repository;
  final int? open;

  @override
  bool operator ==(Object other) =>
      other is RepositoryPulls &&
      other.repository == repository &&
      other.open == open;

  @override
  int get hashCode => Object.hash(repository, open);

  @override
  String toString() => 'RepositoryPulls($repository, open: $open)';
}

/// A project (SPEC §19): a folder its chats run in, named after it, with its
/// palette, how many notes it has, its rename while one runs, whether its
/// folder is a git repository's, its repository on GitHub, with your fork's
/// source beside your fork where its folder holds both, and when you last
/// opened its flags (A130).
@immutable
class Project {
  const Project({
    required this.id,
    required this.name,
    required this.folder,
    required this.palette,
    this.notes = 0,
    this.renaming,
    this.gitHub,
    this.gitHubFork,
    this.repository = true,
    this.notesMovedAt,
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

  /// Its repository on GitHub, as `owner/name`, where Post as an issue
  /// sends a note (flags.md); null for none.
  final String? gitHub;

  /// Your fork and its source, where its folder holds both among its
  /// remotes (S673): [gitHub] is one of the two then, the source unless
  /// you picked your fork, and its PRs' head names it as a door to the
  /// two. Null for a project with one repository on GitHub, or none, and
  /// from a server before S673.
  final GitHubFork? gitHubFork;

  /// Whether its folder is a git repository's (S212): false for a folder
  /// in none, whose Files lists the folder as it stands, with no
  /// worktree to pick, and whose Work has no changes to show.
  final bool repository;

  /// When a note last moved into it or out of it, as the server tells it
  /// (S501); null for none since the server started. Its Notes are read
  /// again as it changes, though its count stays.
  final DateTime? notesMovedAt;

  /// Its repository's own name on GitHub, `ruddr` of `owner/ruddr`; null
  /// for none.
  String? get gitHubName => switch (gitHub) {
    final repository? => repository.substring(repository.indexOf('/') + 1),
    null => null,
  };

  /// It with [notes] notes.
  Project withNotes(int notes) => _with(notes: notes);

  /// It reading [repository] on GitHub, one of its [gitHubFork]'s two, as
  /// your pick of it leaves it (S673).
  Project readingGitHub(String repository) => Project(
    id: id,
    name: name,
    folder: folder,
    palette: palette,
    notes: notes,
    renaming: renaming,
    gitHub: repository,
    gitHubFork: gitHubFork,
    repository: this.repository,
    notesMovedAt: notesMovedAt,
  );

  /// It with [other]'s count of its notes, and when a note last moved in
  /// or out of it: the newer of two tellings of it (S501).
  Project withNotesOf(Project other) => Project(
    id: id,
    name: name,
    folder: folder,
    palette: palette,
    notes: other.notes,
    renaming: renaming,
    gitHub: gitHub,
    gitHubFork: gitHubFork,
    repository: repository,
    notesMovedAt: other.notesMovedAt,
  );

  /// It with a note moved into it or out of it at [at] (S501).
  Project withNoteMoved(DateTime at) => _with(notesMovedAt: at);

  /// It drawn in [palette], as a colour tried on it.
  Project withPalette(ProjectPalette palette) => _with(palette: palette);

  Project _with({
    ProjectPalette? palette,
    int? notes,
    DateTime? notesMovedAt,
  }) => Project(
    id: id,
    name: name,
    folder: folder,
    palette: palette ?? this.palette,
    notes: notes ?? this.notes,
    renaming: renaming,
    gitHub: gitHub,
    gitHubFork: gitHubFork,
    repository: repository,
    notesMovedAt: notesMovedAt ?? this.notesMovedAt,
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
    gitHub: gitHub,
    gitHubFork: gitHubFork,
    repository: repository,
    notesMovedAt: notesMovedAt,
  );

  @override
  bool operator ==(Object other) =>
      other is Project &&
      other.id == id &&
      other.name == name &&
      other.folder == folder &&
      other.palette == palette &&
      other.notes == notes &&
      other.renaming == renaming &&
      other.gitHub == gitHub &&
      other.gitHubFork == gitHubFork &&
      other.repository == repository &&
      other.notesMovedAt == notesMovedAt;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    folder,
    palette,
    notes,
    renaming,
    gitHub,
    gitHubFork,
    repository,
    notesMovedAt,
  );

  @override
  String toString() => 'Project(${id.value}, $name)';
}

/// A note on a project (shell.md, *Notes stay plain*): a title and some
/// text, with the images the text carries (L114), and when the server last
/// saved it. Yours has no author; one an agent left, a flag (flags.md), is
/// [by] its chat.
@immutable
class Note {
  const Note({
    required this.id,
    required this.project,
    this.title = '',
    this.text = '',
    this.images = const [],
    this.chips = const [],
    this.updatedAt,
    this.by,
  });

  /// A new note on [project], with an id of its own, as the app makes one.
  Note.newOn(this.project)
    : id = newNoteId(),
      title = '',
      text = '',
      images = const [],
      chips = const [],
      updatedAt = null,
      by = null;

  /// Its id: a UUID v4 the app made, never used again.
  final String id;

  final ProjectId project;
  final String title;

  /// Its words, each image's marker in them as its token, `[image 1]`, as
  /// a message's go (A66).
  final String text;

  /// The images its [text] carries, image N the Nth (L114).
  final List<NoteImage> images;

  /// What a line that stands for its [text] says: its words, or with none
  /// that it's a picture, or how many (L684).
  String get lineText => lineWordsOf(text, images.length);

  /// What you picked in its [text] with $ and #, where each stands in it,
  /// kept for the message it's sent to an agent in (S757).
  final List<MessageChip> chips;

  /// When the server last saved it; null until it has.
  final DateTime? updatedAt;

  /// The chat that flagged it, with the unit it came from; null for yours.
  final NoteBy? by;

  /// Whether it is a flag, a note an agent left.
  bool get isFlag => by != null;

  /// Whether it holds nothing: no title, no text and no image.
  bool get isEmpty =>
      title.trim().isEmpty && text.trim().isEmpty && images.isEmpty;

  Note copyWith({
    ProjectId? project,
    String? title,
    String? text,
    List<NoteImage>? images,
    List<MessageChip>? chips,
    DateTime? updatedAt,
  }) => Note(
    id: id,
    project: project ?? this.project,
    title: title ?? this.title,
    text: text ?? this.text,
    images: images ?? this.images,
    chips: chips ?? this.chips,
    updatedAt: updatedAt ?? this.updatedAt,
    by: by,
  );

  @override
  bool operator ==(Object other) =>
      other is Note &&
      other.id == id &&
      other.project == project &&
      other.title == title &&
      other.text == text &&
      listEquals(other.images, images) &&
      listEquals(other.chips, chips) &&
      other.updatedAt == updatedAt &&
      other.by == by;

  @override
  int get hashCode => Object.hash(
    id,
    project,
    title,
    text,
    Object.hashAll(images),
    Object.hashAll(chips),
    updatedAt,
    by,
  );

  @override
  String toString() => 'Note($id, $title)';
}

/// Who left a flag (flags.md): its chat, and the unit it came from, as
/// `L186`, when it came from one.
@immutable
class NoteBy {
  const NoteBy(this.chat, {this.unit});

  final ChatId chat;
  final String? unit;

  @override
  bool operator ==(Object other) =>
      other is NoteBy && other.chat == chat && other.unit == unit;

  @override
  int get hashCode => Object.hash(chat, unit);

  @override
  String toString() => 'NoteBy(${chat.value}, $unit)';
}

/// An issue Post as an issue made on GitHub (flags.md): its number and its
/// page.
@immutable
class PostedIssue {
  const PostedIssue({required this.number, required this.url});

  final int number;
  final Uri url;

  @override
  bool operator ==(Object other) =>
      other is PostedIssue && other.number == number && other.url == url;

  @override
  int get hashCode => Object.hash(number, url);

  @override
  String toString() => 'PostedIssue(#$number)';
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

/// [note] with only those of its images that [goes] takes, as it's saved
/// without one that the server never takes (A585): the token of each left out
/// leaves its text, with the space that would be left doubled or at its line's
/// start, as a chip's × takes it; the others' are numbered anew, and each chip
/// stands where its words do.
Note noteWithOnly(Note note, bool Function(NoteImage image) goes) {
  if (note.images.every(goes)) return note;
  final numbers = <int, int>{};
  final images = <NoteImage>[];
  for (final (index, image) in note.images.indexed) {
    if (!goes(image)) continue;
    images.add(image);
    numbers[index + 1] = images.length;
  }
  final moved = <({int after, int by})>[];
  final text = note.text.replaceAllMapped(_tokenAndSpace, (token) {
    final number = int.parse(token[1]!);
    if (number > note.images.length) return token[0]!;
    final spaced =
        token.start == 0 || ' \n'.contains(note.text[token.start - 1]);
    final now = switch (numbers[number]) {
      final number? => '${imageToken(number)}${token[2]}',
      null => spaced ? '' : token[2]!,
    };
    moved.add((after: token.start, by: now.length - token[0]!.length));
    return now;
  });
  return note.copyWith(
    text: text,
    images: images,
    chips: [
      for (final chip in note.chips)
        chip.movedBy(
          moved
              .where((each) => each.after < chip.start)
              .fold(0, (sum, each) => sum + each.by),
        ),
    ],
  );
}

/// [note] with [held] after its words, images of yours that the server never
/// takes, each named there by its token (A585).
Note noteHolding(Note note, List<NoteImage> held) => note.copyWith(
  text: [
    if (note.text.isNotEmpty) note.text,
    for (final (index, _) in held.indexed)
      imageToken(note.images.length + index + 1),
  ].join(' '),
  images: [...note.images, ...held],
);

/// An image's token, and the space after it, if any.
final _tokenAndSpace = RegExp('${imageTokens.pattern}( ?)');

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
