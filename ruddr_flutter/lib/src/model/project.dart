import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:ruddr_client/message_words.dart' show lineWordsOf;

import 'box_draft.dart' show DraftWrite;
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

/// A project's folder gone from where it stood (agents.md, *A project whose
/// folder is gone says so*): where the same repository stands now, among
/// those New project finds, and whether a link stays at the old place once
/// the project is pointed at another, as a rename leaves one.
@immutable
class FolderGone {
  const FolderGone({this.foundAt, this.leavesLink = true});

  /// Where the same repository stands, absolute; null where none was found.
  final String? foundAt;

  /// Whether a link stays at the old place: not where something new stands
  /// there.
  final bool leavesLink;

  @override
  bool operator ==(Object other) =>
      other is FolderGone &&
      other.foundAt == foundAt &&
      other.leavesLink == leavesLink;

  @override
  int get hashCode => Object.hash(foundAt, leavesLink);

  @override
  String toString() => 'FolderGone(found: $foundAt, link: $leavesLink)';
}

/// How a folder suits a project whose own is gone, as the server reads it
/// before you point the project at it: whether a folder is there; what it
/// [asks] you once where that isn't the project's own repository, a sentence
/// to draw as it is, and what it [holds], which your yes takes back to the
/// server and is never drawn; and why it would refuse it, in its words, as
/// another project's.
@immutable
class FolderFit {
  const FolderFit({this.there = true, this.asks, this.holds, this.refusal});

  /// No folder there.
  static const none = FolderFit(there: false);

  final bool there;
  final String? asks;
  final String? holds;
  final String? refusal;

  /// Whether the project can be pointed at it.
  bool get takes => there && refusal == null;

  @override
  bool operator ==(Object other) =>
      other is FolderFit &&
      other.there == there &&
      other.asks == asks &&
      other.holds == holds &&
      other.refusal == refusal;

  @override
  int get hashCode => Object.hash(there, asks, holds, refusal);

  @override
  String toString() =>
      'FolderFit(there: $there, asks: $asks, holds: $holds, $refusal)';
}

/// What goes with a project you delete, counted (agents.md, *A project
/// you're done with*): its [chats], each with its team, archived ones too,
/// its [decisions], [pages] and [notes].
@immutable
class ProjectDeletion {
  const ProjectDeletion({
    this.chats = 0,
    this.decisions = 0,
    this.pages = 0,
    this.notes = 0,
  });

  final int chats;
  final int decisions;
  final int pages;
  final int notes;

  @override
  bool operator ==(Object other) =>
      other is ProjectDeletion &&
      other.chats == chats &&
      other.decisions == decisions &&
      other.pages == pages &&
      other.notes == notes;

  @override
  int get hashCode => Object.hash(chats, decisions, pages, notes);

  @override
  String toString() =>
      'ProjectDeletion($chats chats, $decisions decisions, $pages pages, '
      '$notes notes)';
}

/// The projects you use, and those you put away, of a list of them in the
/// order they were made.
extension ProjectsPutAway on List<Project> {
  /// Those not archived, in their order.
  List<Project> get inUse => [
    for (final project in this)
      if (!project.archived) project,
  ];

  /// Those archived, the latest first, as archived chats stand.
  List<Project> get putAway => [
    for (final project in this)
      if (project.archived) project,
  ]..sort((a, b) => b.archivedAt!.compareTo(a.archivedAt!));
}

/// A project (SPEC §19): a folder its chats run in, named after it, with its
/// palette, how many notes it has, its rename while one runs, whether its
/// folder is a git repository's, its repository on GitHub, with your fork's
/// source beside your fork where its folder holds both, when you last
/// opened its flags (A130), when you archived it, and what's known of its
/// folder once it's gone.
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
    this.archivedAt,
    this.gone,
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

  /// When a note of its last changed (A608), or moved into it or out of it
  /// (S501), as the server tells it; null for none since the server started.
  /// Its Notes are read again as it changes, though its count stays.
  final DateTime? notesMovedAt;

  /// When you archived it (agents.md, *A project you're done with*): it
  /// waits at the foot of the projects' list, its chats out of Chats and its
  /// questions out of Needs you, until Reopen. Each chat that Archive put
  /// away has this for its own [Chat.archivedAt]; one you had archived
  /// before keeps its own. Null for every project not archived.
  final DateTime? archivedAt;

  /// Whether it is archived.
  bool get archived => archivedAt != null;

  /// What the server knows of its folder once it's gone from [folder]; null
  /// while it's there.
  final FolderGone? gone;

  /// Whether its Archive put [chat] away, one of its own: it comes back with
  /// it, and stands in its Overview as it was meanwhile.
  bool putAway(Chat chat) =>
      archivedAt != null &&
      chat.projectId == id &&
      chat.archivedAt == archivedAt;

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
  Project readingGitHub(String repository) => _with(gitHub: repository);

  /// It with [other]'s count of its notes, and when a note last moved in
  /// or out of it: the newer of two tellings of it (S501).
  Project withNotesOf(Project other) =>
      _with(notes: other.notes, notesMovedAt: other.notesMovedAt);

  /// It with a note changed in it, or moved into it or out of it, at [at].
  Project withNoteMoved(DateTime at) => _with(notesMovedAt: at);

  /// It drawn in [palette], as a colour tried on it.
  Project withPalette(ProjectPalette palette) => _with(palette: palette);

  /// It renamed [name], its folder [folder], as the server keeps it once
  /// it moved, or with its [renaming] while it does.
  Project renamed({
    String? name,
    String? folder,
    required ProjectRenaming? renaming,
  }) => _with(name: name, folder: folder, renaming: renaming);

  /// It put away [at], or with null brought back, as your Archive and your
  /// Reopen leave it.
  Project archivedSince(DateTime? at) => _with(archivedAt: at);

  /// It at [folder], which is there, as it's pointed at one.
  Project standingAt(String folder) => _with(folder: folder, gone: null);

  /// It with its folder gone, as [gone] says, or with null back in its place.
  Project withGone(FolderGone? gone) => _with(gone: gone);

  static const _same = Object();

  Project _with({
    String? name,
    String? folder,
    ProjectPalette? palette,
    int? notes,
    Object? renaming = _same,
    Object? gitHub = _same,
    Object? notesMovedAt = _same,
    Object? archivedAt = _same,
    Object? gone = _same,
  }) => Project(
    id: id,
    name: name ?? this.name,
    folder: folder ?? this.folder,
    palette: palette ?? this.palette,
    notes: notes ?? this.notes,
    renaming: identical(renaming, _same)
        ? this.renaming
        : renaming as ProjectRenaming?,
    gitHub: identical(gitHub, _same) ? this.gitHub : gitHub as String?,
    gitHubFork: gitHubFork,
    repository: repository,
    notesMovedAt: identical(notesMovedAt, _same)
        ? this.notesMovedAt
        : notesMovedAt as DateTime?,
    archivedAt: identical(archivedAt, _same)
        ? this.archivedAt
        : archivedAt as DateTime?,
    gone: identical(gone, _same) ? this.gone : gone as FolderGone?,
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
      other.notesMovedAt == notesMovedAt &&
      other.archivedAt == archivedAt &&
      other.gone == gone;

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
    archivedAt,
    gone,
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
    this.rev,
    this.by,
    this.titleWrite,
    this.wordsWrite,
  });

  /// A new note on [project], with an id of its own, as the app makes one.
  Note.newOn(this.project)
    : id = newNoteId(),
      title = '',
      text = '',
      images = const [],
      chips = const [],
      updatedAt = null,
      rev = null,
      by = null,
      titleWrite = null,
      wordsWrite = null;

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

  /// Its revision as the server told it, which only rises, one more with each
  /// change of it from any device (A608); null for one the server doesn't have
  /// yet.
  final int? rev;

  /// The chat that flagged it, with the unit it came from; null for yours.
  final NoteBy? by;

  /// Which write of which device's its title and its words are, as the server
  /// told it ([ChatDraft.write]).
  final DraftWrite? titleWrite, wordsWrite;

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
    int? rev,
    ({DraftWrite? title, DraftWrite? words})? writes,
  }) => Note(
    id: id,
    project: project ?? this.project,
    title: title ?? this.title,
    text: text ?? this.text,
    images: images ?? this.images,
    chips: chips ?? this.chips,
    updatedAt: updatedAt ?? this.updatedAt,
    rev: rev ?? this.rev,
    by: by,
    titleWrite: writes == null ? titleWrite : writes.title,
    wordsWrite: writes == null ? wordsWrite : writes.words,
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
/// page, and whether its note stays, as it holds pictures, which GitHub takes
/// none of (A618).
@immutable
class PostedIssue {
  const PostedIssue({
    required this.number,
    required this.url,
    this.noteStays = false,
  });

  final int number;
  final Uri url;
  final bool noteStays;

  @override
  bool operator ==(Object other) =>
      other is PostedIssue &&
      other.number == number &&
      other.url == url &&
      other.noteStays == noteStays;

  @override
  int get hashCode => Object.hash(number, url, noteStays);

  @override
  String toString() => 'PostedIssue(#$number)';
}

/// An image a note's text carries (L114): one the server keeps, by its
/// [id], with its [image] as this device draws it, or one you put in it here,
/// its [image] alone until the server has it. Each is its own, as each chip is,
/// by its [placement].
@immutable
final class NoteImage {
  /// One the server keeps as [id], drawn as [image] where it is.
  const NoteImage.kept(String this.id, {this.image, this._placement});

  /// One you put in the note, which the server doesn't have yet.
  const NoteImage.added(YourImage this.image) : id = null, _placement = null;

  /// Its id where the server keeps it; null until it does.
  final String? id;

  /// Its name, and its bytes or where they're read from.
  final YourImage? image;

  final String? _placement;

  /// Which of its note's pictures it is (A608); null for one read off a note
  /// from before them, which [NoteParts] names.
  String? get placement => _placement ?? image?.placement;

  @override
  String toString() => 'NoteImage(${id ?? image?.name})';
}

/// [sent]'s images as a save of it landed, the server naming them [saved],
/// in the same places: each new one kept by the id it got there, with its
/// bytes still (L114).
List<NoteImage> keptImagesOf(Note sent, List<NoteImage> saved) => [
  for (final (index, image) in sent.images.indexed)
    switch ((image.id, index < saved.length ? saved[index].id : null)) {
      (null, final id?) => NoteImage.kept(
        id,
        image: image.image,
        placement: image.placement,
      ),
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
