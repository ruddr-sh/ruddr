import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/note_words.dart' show placeAfter;
import 'package:ruddr_client/server_lacks.dart';

import '../backend/backend.dart';
import '../model/box_draft.dart';
import '../model/chat.dart' show ChatDraft;
import '../model/note_parts.dart';
import '../model/picture.dart' show InNote;
import '../model/project.dart';
import '../model/shortcuts.dart' show ChipKind, MessageChip;
import '../model/thread.dart';
import '../widgets/reported.dart';
import 'composer.dart' show composerDraftsProvider;
import 'composer_images.dart';
import 'draft_sync.dart';
import 'image_marks.dart';
import 'kept_box_draft.dart' show placeFromJson, placeToJson;
import 'kept_boxes.dart';
import 'kept_sends.dart';
import 'mentions.dart' show mentionMarksProvider;
import 'menu_toast.dart' show menuToastProvider;
import 'send_to.dart';
import 'time.dart' show clockProvider;

// A note of a project's, as you write it (A608; shell.md, *Notes stay plain*):
// its title and its words are a box each, whose draft is the note's own
// ([DraftSync]), so that each is saved, kept on this device while the server
// can't be reached, and told from what another device typed, by itself. Each
// picture put in it or taken out is a send of its own ([ToNote]), which goes
// again until the server has it, and touches no word.

const _titleKey = 'notes:title:';
const _wordsKey = 'notes:words:';

/// A box of the note [id]'s, one of its title's and its words', known by the
/// note alone wherever it is moved. [project] is where a note that the server
/// doesn't have yet starts.
sealed class NoteBox extends KeptBox {
  const NoteBox(this.project, this.id);

  /// The one that stands at [place]; null for a box of any other kind.
  static NoteBox? at(DraftPlace place) => switch (place) {
    DraftPlace(kind: DraftPlaceKind.project, id: final project, :final key)
        when key.startsWith(_titleKey) =>
      NoteTitleBox(ProjectId(project), key.substring(_titleKey.length)),
    DraftPlace(kind: DraftPlaceKind.project, id: final project, :final key)
        when key.startsWith(_wordsKey) =>
      NoteWordsBox(ProjectId(project), key.substring(_wordsKey.length)),
    _ => null,
  };

  final ProjectId project;
  final String id;

  @override
  bool get goesUntold => true;

  @override
  bool keepsHere(Ref ref) => ref.read(noteSyncProvider.notifier)._keepsHere(id);

  @override
  KeepsDraft? keeper(Ref ref) =>
      ref.read(noteSyncProvider.notifier)._keeperOf(this);
}

/// The note [id]'s title.
final class NoteTitleBox extends NoteBox {
  const NoteTitleBox(super.project, super.id);

  @override
  DraftPlace get place => DraftPlace.project(project, '$_titleKey$id');

  @override
  bool operator ==(Object other) => other is NoteTitleBox && other.id == id;

  @override
  int get hashCode => Object.hash(NoteTitleBox, id);
}

/// The note [id]'s words, with its pictures in their places.
final class NoteWordsBox extends NoteBox {
  const NoteWordsBox(super.project, super.id);

  @override
  DraftPlace get place => DraftPlace.project(project, '$_wordsKey$id');

  @override
  bool get sendsPictures => true;

  @override
  void typed(Ref ref) => ref.read(noteSyncProvider.notifier)._typed(this);

  @override
  List<KeptPicture> lays(Ref ref, BoxDraft draft, List<KeptPicture>? kept) =>
      ref.read(noteSyncProvider.notifier)._lays(this, draft, kept);

  @override
  bool operator ==(Object other) => other is NoteWordsBox && other.id == id;

  @override
  int get hashCode => Object.hash(NoteWordsBox, id);
}

/// The box that keeps what you change of the note [note]'s Title and Text in
/// Post as an issue ([IssueEdits]), by the note alone, wherever it is moved.
KeptBox issueBoxOf(String note) => PlaceBox(DraftPlace.app('issue of:$note'));

/// A note's Title and Text in Post as an issue as you have them, emptied too,
/// each null while you changed nothing of it.
typedef IssueEdit = ({String? title, String? text});

/// What you change of a note's issue, by the note's id (A702), on every device
/// until it's posted, or the note goes ([IssueEdits]).
final issueEditProvider = Provider.family<IssueEdit, String>((ref, note) {
  final box = issueBoxOf(note);
  final held = ref.watch(composerDraftsProvider.select((all) => all[box]));
  final called = ref.watch(boxTitlesProvider.select((all) => all[box]));
  final (:title, :text) = ref.watch(
    boxBesideProvider.select(
      (all) => (
        title: all[box]?[IssueEdits._titleIsYours] == true,
        text: all[box]?[IssueEdits._textIsYours] == true,
      ),
    ),
  );
  if (held == null || held.isEmpty) return (title: null, text: null);
  const end = IssueEdits._end;
  return (
    title: title ? called ?? '' : null,
    text: !text
        ? null
        : held.endsWith(end)
        ? held.substring(0, held.length - end.length)
        : held,
  );
});

/// Keeps what you change of the notes' issues ([issueEditProvider]).
final issueEditsProvider = Provider<IssueEdits>(IssueEdits.new);

class IssueEdits {
  IssueEdits(this._ref);

  final Ref _ref;

  /// What the box keeps beside them: which of the two are yours.
  static const _titleIsYours = 'title';
  static const _textIsYours = 'text';

  /// What ends the Text in the box, so that it holds your change where you
  /// emptied both, as the server keeps no box with nothing in it.
  static const _end = '\n';

  /// You have [note]'s as [edit] now.
  void write(String note, IssueEdit edit) {
    final (:title, :text) = edit;
    if (title == null && text == null) return went(note);
    final box = issueBoxOf(note);
    _ref.read(boxBesideProvider.notifier)
      ..put(box, _titleIsYours, title == null ? null : true)
      ..put(box, _textIsYours, text == null ? null : true);
    _ref.read(boxTitlesProvider.notifier).write(box, title ?? '');
    _ref.read(composerDraftsProvider.notifier).write(box, '${text ?? ''}$_end');
  }

  /// [note] was posted as an issue, or is gone: nothing of it is yours any
  /// more, on any device; but where it stays, and you changed it on another
  /// since it went, [as] it stood then, that's your next one's.
  void went(String note, {IssueEdit? as}) {
    if (!_ref.mounted) return;
    if (as != null && _ref.read(issueEditProvider(note)) != as) return;
    final box = issueBoxOf(note);
    final drafts = _ref.read(draftSyncProvider);
    if (!drafts.holds(box).holds) return;
    _ref.read(boxBesideProvider.notifier)
      ..put(box, _titleIsYours, null)
      ..put(box, _textIsYours, null);
    _ref.read(boxTitlesProvider.notifier).write(box, '');
    drafts
      ..empties(box, _ref.read(composerDraftsProvider)[box] ?? '')
      ..writesNow(box);
  }
}

/// Your notes as this device knows them.
@immutable
class NotesHere {
  const NotesHere({
    this.told = const {},
    this.begun = const {},
    this.goesOn = const {},
  });

  /// Each note as the server last told it, by its id.
  final Map<String, Note> told;

  /// Each you began here that the server doesn't have yet, by its id, empty: its
  /// boxes hold it.
  final Map<String, Note> begun;

  /// The new note that what you wrote in each that went elsewhere is in now, by
  /// that one's id (A635).
  final Map<String, String> goesOn;

  NotesHere copyWith({
    Map<String, Note>? told,
    Map<String, Note>? begun,
    Map<String, String>? goesOn,
  }) => NotesHere(
    told: told ?? this.told,
    begun: begun ?? this.begun,
    goesOn: goesOn ?? this.goesOn,
  );
}

/// Your notes as the server last told them, whichever project's Notes read
/// them, and what of them is on its way there.
final noteSyncProvider = NotifierProvider<NoteSync, NotesHere>(NoteSync.new);

class NoteSync extends Notifier<NotesHere> {
  /// Where a change of each note goes from here, by its id: the project one
  /// starts in that the server doesn't have.
  final _projects = <String, ProjectId>{};

  /// Each note's pictures that this device alone has, by which of its pictures
  /// each is: those on their way, and those the server never takes.
  final _own = <String, Map<String, _Own>>{};

  /// Which pictures each note's words' box held as you last typed in it, or as
  /// it last took what the server has.
  final _shown = <String, Set<String>>{};

  /// Those you took out of each note that the server may still have.
  final _left = <String, Set<String>>{};

  /// The takes of them on their way.
  final _taking = <(String, String), Future<void>>{};

  /// Each note's calls to the server on their way.
  final _calls = <String, Set<Future<void>>>{};

  /// The move of each note on its way to the server, which its changes wait
  /// for (S501).
  final _moves = <String, Future<void>>{};

  /// The last of each note's changes on its way whole, which the next, and a
  /// move of the note, wait for ([_savesWhole]).
  final _wholeSaves = <String, Future<void>>{};

  /// The notes out of their lists while their toast shows, whose boxes wait.
  final _out = <String>{};

  /// The notes let go of for good, by their ids, each with whether the server
  /// took a change of it after that.
  final _over = <String, bool>{};

  final _drawn = <String, _Drawn>{};

  @override
  NotesHere build() => const NotesHere();

  Backend get _backend => ref.read(backendProvider);
  DraftSync get _drafts => ref.read(draftSyncProvider);
  ComposerImages get _images => ref.read(composerImagesProvider.notifier);

  ProjectId _projectOf(String id) => _projects[id] ?? const ProjectId(0);
  NoteTitleBox _titleOf(String id) => NoteTitleBox(_projectOf(id), id);
  NoteWordsBox _wordsOf(String id) => NoteWordsBox(_projectOf(id), id);

  // What the notes are here.

  /// The note [id] as it reads here: what the server has, with what its boxes
  /// hold; null for one this device knows nothing of.
  Note? drawn(String id) {
    final base = state.told[id] ?? state.begun[id];
    if (base == null) return null;
    final box = _wordsOf(id);
    final drafts = ref.read(composerDraftsProvider);
    final title = drafts[_titleOf(id)] ?? '';
    final words = drafts[box] ?? '';
    final images = ref.read(composerImagesProvider)[box] ?? const [];
    if (_drawn[id] case final had?
        when identical(had.base, base) &&
            had.title == title &&
            had.words == words &&
            listEquals(had.images, images)) {
      return had.note;
    }
    final (:text, images: placed) = keptForm(words, images);
    final note = base.copyWith(
      title: title,
      text: text,
      images: [
        for (final MarkedImage(:image) in placed)
          if (image case YourImage(
            id: final kept?,
            :final placement?,
          ) when _has(id, placement))
            NoteImage.kept(kept, image: image)
          else
            NoteImage.added(image),
      ],
      chips: _picked(ref.read(mentionMarksProvider).chipsIn(text)),
    );
    _drawn[id] = (
      base: base,
      title: title,
      words: words,
      images: images,
      note: note,
    );
    return note;
  }

  /// What the agent you send a note to takes of [chips], but for a command,
  /// which runs nothing in a note.
  static List<MessageChip> _picked(List<MessageChip> chips) => [
    for (final chip in chips)
      if (chip.kind != ChipKind.command) chip,
  ];

  /// Whether the note [id] holds nothing here: none is saved so (L133).
  bool isEmptied(String id) {
    final drafts = ref.read(composerDraftsProvider);
    final box = _wordsOf(id);
    final words = drafts[box] ?? '';
    return (drafts[_titleOf(id)] ?? '').trim().isEmpty &&
        withoutImageMarks(words).trim().isEmpty &&
        placedIn(
          words,
          ref.read(composerImagesProvider)[box] ?? const [],
        ).isEmpty;
  }

  bool _keepsHere(String id) => !_out.contains(id) && !isEmptied(id);

  /// Whether the server has all of the note [id] as it reads here, none of it
  /// on its way.
  bool settled(String id) =>
      state.told.containsKey(id) && !unwritten(id) && !isGoing(id);

  /// Whether a change of the note [id] is on its way to the server.
  bool isGoing(String id) => _calls[id]?.isNotEmpty ?? false;

  /// Whether the note [id]'s title or words are still to write.
  bool unwritten(String id) =>
      _drafts.unwritten(_titleOf(id)) || _drafts.unwritten(_wordsOf(id));

  // What the server says.

  /// The server has [said] so: an older word than this device knows changes
  /// nothing. Each of its boxes takes its own, as any box takes a draft, but
  /// for [but], whose own answer this is.
  void tell(Note said, {NoteBox? but}) {
    final note = _placed(said);
    final id = note.id;
    if (_over.containsKey(id)) {
      _over[id] = true;
      return;
    }
    if (state.told[id] case final had? when had.rev! > note.rev!) return;
    _projects[id] = note.project;
    state = state.copyWith(
      told: {...state.told, id: note},
      begun: _without(state.begun, id),
    );
    final title = _titleOf(id);
    final words = _wordsOf(id);
    for (final NoteImage(id: kept, :placement) in note.images) {
      if (kept == null || placement == null) continue;
      // One this device named and has none of, as after a restart.
      _images.becomes(
        words,
        placement,
        (image) => image.read || image.id != null
            ? image
            : _there(id, kept, placement, image.name),
      );
    }
    for (final box in [title, words]) {
      if (box != but) _drafts.heardIn(box, _draftOf(box, note));
    }
  }

  /// [note], each of its pictures the one it was as the server last told it.
  Note _placed(Note note) => NoteParts.placed(note, known: state.told[note.id]);

  /// The note [id] is in no list of its project's any more, moved or deleted on
  /// another device. What of it is on its way stays so, and finds it where it
  /// is.
  void went(String id) {
    state = state.copyWith(told: _without(state.told, id));
    if (_own[id]?.isNotEmpty ?? false) return;
    _forgetBoxes(id);
  }

  static Map<String, Note> _without(Map<String, Note> notes, String id) =>
      notes.containsKey(id) ? ({...notes}..remove(id)) : notes;

  /// [note] as the draft of its [box].
  ChatDraft _draftOf(NoteBox box, Note note) => ChatDraft.of(
    switch (box) {
      NoteTitleBox() => BoxDraft(text: note.title, extra: _extraOf(box)),
      NoteWordsBox() => _wordsHere(box, note),
    },
    version: note.rev!,
    at: note.updatedAt,
    write: switch (box) {
      NoteTitleBox() => note.titleWrite,
      NoteWordsBox() => note.wordsWrite,
    },
  );

  String? _extraOf(NoteBox box) =>
      ref.read(boxBesideProvider.notifier).extraOf(box);

  /// [note]'s words and pictures as its [box] holds them: as you typed them
  /// where they're yours, the blank lines at their ends too, since only what's
  /// saved goes without; without the pictures you took out; and with those this
  /// device alone has, where you put them, or after the words once these
  /// changed ([placeAfter]).
  BoxDraft _wordsHere(NoteWordsBox box, Note note) {
    final NoteParts(words: theirs, :chips, :pictures) = NoteParts.of(note);
    final (:text, :images) = draftForm(
      ref.read(composerDraftsProvider)[box] ?? '',
      ref.read(composerImagesProvider)[box] ?? const [],
    );
    int leading(String words) => words.length - words.trimLeft().length;
    final same = text.trim() == theirs.trim();
    final words = same ? text : theirs;
    final by = same ? leading(text) - leading(theirs) : 0;
    final left = _left[note.id] ?? const <String>{};
    final own = _own[note.id] ?? const <String, _Own>{};
    // How each stands in the box, and what it's called there.
    final here = {
      for (final (index, (:image, :at)) in images.indexed)
        ?image.placement: (
          index: index,
          name: image.name,
          at: at ?? text.length,
        ),
    };
    final laid = [
      for (final (:placement, :id, :at) in pictures)
        if (!left.contains(placement) && !own.containsKey(placement))
          DraftImage(
            id: placement,
            name: here[placement]?.name ?? imageNameOf(id),
            at: math.min(math.max(at + by, 0), words.length),
          ),
    ];
    for (final MapEntry(key: placement, value: mine) in own.entries) {
      final held = here[placement];
      final at = switch (held) {
        final held? when same => held.at,
        final held? => placeAfter(text.substring(0, held.at), words),
        null => placeAfter(mine.before, words),
      };
      final next = laid.indexWhere(
        (each) =>
            each.at! > at ||
            each.at == at &&
                held != null &&
                (here[each.id]?.index ?? -1) > held.index,
      );
      laid.insert(
        next < 0 ? laid.length : next,
        DraftImage(id: placement, name: mine.image.name, at: at),
      );
    }
    return BoxDraft(
      text: words,
      images: laid,
      chips: [for (final chip in chips) chip.movedBy(by)],
      extra: _extraOf(box),
    );
  }

  YourImage _there(String note, String id, String placement, String name) =>
      YourImage.kept(
        id: id,
        name: name,
        at: InNote(note),
        placement: placement,
      );

  /// The pictures of [box] as it takes [draft]: each this device alone has as
  /// it has it, any other as the server does. Of [kept], those this device kept
  /// with it, one the server never takes is this device's alone.
  List<KeptPicture> _lays(
    NoteWordsBox box,
    BoxDraft draft,
    List<KeptPicture>? kept,
  ) {
    final id = box.id;
    _projects.putIfAbsent(id, () => box.project);
    final named = {
      for (final (:image, at: _) in kept ?? const <KeptPicture>[])
        ?image.placement: image,
    };
    for (final MapEntry(key: placement, value: image) in named.entries) {
      if (image.refused != null) {
        _ownOf(id).putIfAbsent(placement, () => _Own(image));
      }
    }
    _shown[id] = {for (final DraftImage(id: each) in draft.images) each};
    final there = {
      for (final NoteImage(:id, :placement) in [...?state.told[id]?.images])
        ?placement: id,
    };
    return [
      for (final DraftImage(id: placement, :name, :at) in draft.images)
        (
          image:
              _own[id]?[placement]?.image ??
              switch (there[placement] ?? named[placement]?.id) {
                final kept? => _there(id, kept, placement, name),
                // Its send, which goes on, has its bytes.
                null => YourImage(
                  name: name,
                  bytes: Uint8List(0),
                  placement: placement,
                ),
              },
          at: at,
        ),
    ];
  }

  Map<String, _Own> _ownOf(String id) => _own[id] ??= {};

  // What you do.

  /// [note], a new one of yours, begins, for its boxes to hold.
  void begins(Note note) {
    _projects[note.id] = note.project;
    state = state.copyWith(begun: {...state.begun, note.id: note});
  }

  /// A new note of [project]'s begins with [title] and [text], written
  /// elsewhere, with the [images] its tokens name: its own boxes hold it from
  /// then on, and save it at once, which empties the box at [from] it was
  /// written in, if one (A533). Its id.
  String writes(
    ProjectId project, {
    required String title,
    required String text,
    List<YourImage> images = const [],
    DraftPlace? from,
  }) {
    final note = Note.newOn(project);
    begins(note);
    isFrom(note.id, from);
    final words = NoteWordsBox(project, note.id);
    final field = _images.placeBack(words, text.trim(), images);
    ref.read(composerDraftsProvider.notifier)
      ..write(NoteTitleBox(project, note.id), title)
      ..write(words, field);
    goesNow(note.id);
    return note.id;
  }

  /// The note [id], kept from the box at [from], empties that as the server
  /// takes it (A533); none from then on.
  void isFrom(String id, DraftPlace? from) {
    // Beside each of its boxes, for this device to keep it with either.
    for (final box in [_titleOf(id), _wordsOf(id)]) {
      ref
          .read(boxBesideProvider.notifier)
          .take(
            box,
            from == null ? null : jsonEncode({_from: placeToJson(from)}),
          );
    }
  }

  /// You typed in the words' [box]: each picture that came into it goes on its
  /// way, and each that left it is taken out with the next write of the words.
  void _typed(NoteWordsBox box) {
    final id = box.id;
    _projects.putIfAbsent(id, () => box.project);
    final shown = _shown[id] ?? const <String>{};
    final now = <String>{};
    final came = <String>[];
    for (final MarkedImage(:mark, :image) in _images.waiting(
      box,
      ref.read(composerDraftsProvider)[box] ?? '',
    )) {
      final placement = image.placement ?? newNoteId();
      if (image.placement == null) _images.placedAs(box, mark, placement);
      now.add(placement);
      if (!shown.contains(placement)) {
        _comes(id, placement, image.placedAs(placement));
        came.add(placement);
      }
    }
    _shown[id] = now;
    for (final placement in shown.difference(now)) {
      _own[id]?.remove(placement)?.stops();
      (_left[id] ??= {}).add(placement);
    }
    for (final placement in came) {
      _goes(id, placement);
    }
  }

  /// [image] came into the note [id] as its picture [placement], or back, as by
  /// an Undo in its box.
  void _comes(String id, String placement, YourImage image) {
    _left[id]?.remove(placement);
    if (_has(id, placement) && !_taking.containsKey((id, placement))) return;
    _ownOf(id)[placement] = _Own(image);
  }

  /// Whether the server has the picture [placement] in the note [id].
  bool _has(String id, String placement) =>
      state.told[id]?.images.any((image) => image.placement == placement) ??
      false;

  /// What you wrote in the note [id] goes now, its pauses cut short.
  void goesNow(String id) {
    _drafts
      ..writesNow(_titleOf(id))
      ..writesNow(_wordsOf(id));
    _goOn(id);
  }

  /// The note [id]'s words lose the blank lines and spaces at their start and
  /// end, as they're saved (L143).
  void trims(String id) {
    final box = _wordsOf(id);
    final words = ref.read(composerDraftsProvider)[box] ?? '';
    ref.read(composerDraftsProvider.notifier).take(box, words.trim());
  }

  /// The note [id] left its list while its toast shows: nothing you wrote in it
  /// goes meanwhile.
  void takesOut(String id) => _out.add(id);

  /// It's back: one you emptied as the server has it, and any other as it
  /// stood, with what it still has to send.
  void comesBack(String id) {
    if (!_out.remove(id)) return;
    if (state.told[id] case final note? when isEmptied(id)) {
      _left.remove(id);
      for (final box in [_titleOf(id), _wordsOf(id)]) {
        _drafts.restores(box, _draftOf(box, note));
      }
    }
    goesNow(id);
  }

  /// Nothing of the note [id] is kept or goes any more, as it was deleted or
  /// posted. Once what's on its way ended: whether the server has it.
  Future<bool> letsGo(String id) async {
    final known = state.told.containsKey(id);
    _over[id] = false;
    _own.remove(id)?.values.forEach((own) => own.stops());
    state = state.copyWith(
      told: _without(state.told, id),
      begun: _without(state.begun, id),
    );
    _forgetBoxes(id);
    await Future.wait([...?_calls[id]]);
    return known || (_over[id] ?? false);
  }

  /// The server says that the note [id] is [gone], deleted on another device or
  /// on GitHub as an issue, as it refuses a change of it, yours if you [wrote]
  /// it. With any of yours that the server never had, the note comes back as a
  /// new one of its project's, as it reads here, with each picture this device
  /// has, and a toast says so (A635); with none, or out of its list here, it
  /// goes ([letsGo]).
  void _isGone(String id, NoteGone gone, {required bool wrote}) {
    if (_over.containsKey(id)) return;
    final project = _projectOf(id);
    final yours =
        !_out.contains(id) &&
        (wrote || unwritten(id) || (_own[id]?.isNotEmpty ?? false));
    final (:title, :text, :images) = _whole(id);
    unawaited(letsGo(id));
    if (!yours || title.trim().isEmpty && text.isEmpty && images.isEmpty) {
      return;
    }
    final next = writes(project, title: title, text: text, images: images);
    state = state.copyWith(goesOn: {...state.goesOn, id: next});
    ref
        .read(menuToastProvider.notifier)
        .show(gone.issue ? isIssueNow : wasDeleted);
  }

  /// What the toast says of a note that went elsewhere, what this device wrote
  /// in it now in a new one ([_isGone]).
  static const wasDeleted =
      'The note was deleted. What you wrote is in a new one.';
  static const isIssueNow =
      'The note is an issue now. What you wrote is in a new note.';

  /// The note [id] as it reads here, for another to hold: its title, its words
  /// with their pictures' tokens, and those pictures, but for each this device
  /// has no bytes of, and with each on its way that its words don't place, as
  /// after a restart, after them.
  ({String title, String text, List<YourImage> images}) _whole(String id) {
    final box = _wordsOf(id);
    final drafts = ref.read(composerDraftsProvider);
    final own = {
      for (final MapEntry(key: placement, value: mine)
          in (_own[id] ?? const <String, _Own>{}).entries)
        if (mine.image.read) placement: mine.image,
    };
    final (:text, images: placed) = keptForm(drafts[box] ?? '', [
      for (final MarkedImage(:mark, :image)
          in ref.read(composerImagesProvider)[box] ?? const <MarkedImage>[])
        if ((own[image.placement] ?? image) case final here when here.read)
          MarkedImage(mark, here),
    ]);
    final standing = [for (final each in placed) each.image];
    for (final image in standing) {
      own.remove(image.placement);
    }
    return (
      title: drafts[_titleOf(id)] ?? '',
      text: text,
      images: [
        for (final image in standing.followedBy(own.values))
          (image.refused == null ? image.withId(null) : image).placedAs(null),
      ],
    );
  }

  /// The server didn't delete the note [id] let go of: it's told of again as
  /// any other.
  void stays(String id) => _over.remove(id);

  void _forgetBoxes(String id) {
    _shown.remove(id);
    _left.remove(id);
    _drawn.remove(id);
    _out.remove(id);
    _drafts
      ..forgets(_titleOf(id))
      ..forgets(_wordsOf(id));
  }

  /// Moves the note [id] to project [to], once what's on its way of it that the
  /// move follows has got there: its title and its words (S501), what goes with
  /// the whole note, and, of a note the server doesn't have, the first thing of
  /// it that lands. A picture that goes by itself goes with its note wherever
  /// that is, so it holds no move. A note the server
  /// still doesn't have then starts in [to] instead. Whether it went: a note
  /// whose words the server didn't take stays where it is.
  Future<bool> moves(String id, ProjectId to) async {
    final (title, words) = (_titleOf(id), _wordsOf(id));
    Future<void>? going() =>
        switch ((_drafts.going(title), _drafts.going(words), _wholeSaves[id])) {
          (null, null, null) => null,
          (final one, final other, final whole) => Future.wait([
            ?one,
            ?other,
            ?whole,
          ]),
        };
    while (!state.told.containsKey(id)) {
      final ways = [...?_calls[id], ?going()];
      if (ways.isEmpty) {
        _starts(id, to);
        return true;
      }
      await Future.any(ways);
      if (!ref.mounted) return true;
    }
    for (var now = going(); now != null; now = going()) {
      await now;
      if (!ref.mounted) return true;
    }
    if (unwritten(id)) return false;
    final moved = Completer<void>();
    _moves[id] = moved.future;
    try {
      final note = await _backend.moveNote(id, to);
      if (ref.mounted) tell(note);
    } finally {
      unawaited(_moves.remove(id));
      moved.complete();
    }
    return true;
  }

  /// The note [id], which the server doesn't have, starts in project [to], what
  /// this device keeps of it too.
  void _starts(String id, ProjectId to) {
    _projects[id] = to;
    if (state.begun[id] case final note?) {
      state = state.copyWith(
        begun: {
          ...state.begun,
          id: note.copyWith(project: to),
        },
      );
    }
    _drafts
      ..stands(_titleOf(id))
      ..stands(_wordsOf(id));
    for (final own in [...?_own[id]?.values]) {
      own.stops();
    }
    goesNow(id);
  }

  // What goes to the server.

  KeepsDraft? _keeperOf(NoteBox box) {
    final id = box.id;
    if (_out.contains(id) || _over.containsKey(id) || isEmptied(id)) {
      return null;
    }
    _projects.putIfAbsent(id, () => box.project);
    return switch (box) {
      NoteTitleBox() => (draft, typed) async => _draftOf(
        box,
        await _changes(
          id,
          but: box,
          (from) => _backend.setNoteTitle(
            id,
            _projectOf(id),
            draft.text,
            box: from,
            typed: typed,
          ),
          whole: (note) => note.copyWith(title: draft.text),
        ),
      ),
      NoteWordsBox() => (draft, typed) => _writes(box, draft, typed),
    };
  }

  /// Writes [draft] as the note's words, and takes out of it what you did; a
  /// picture that didn't get there goes again with them. What the server has
  /// already isn't written again, as where a picture alone changed, unless an
  /// earlier write can still land over it ([DraftSync.mayLand]).
  Future<ChatDraft> _writes(
    NoteWordsBox box,
    BoxDraft draft,
    DraftTyped? typed,
  ) async {
    final id = box.id;
    for (final placement in {...?_left[id]}) {
      if (_has(id, placement)) _takes(id, placement);
    }
    _goOn(id);
    final sent = _asSaved(id, draft);
    final told = state.told[id];
    if (told != null && _reads(sent, told) && !_drafts.mayLand(box)) {
      return _draftOf(box, told);
    }
    if (told == null && sent.text.isEmpty) {
      // A picture starts it.
      return ChatDraft.of(draft, version: 0, at: ref.read(clockProvider).now());
    }
    final note = await _changes(
      id,
      but: box,
      (from) => _backend.setNoteWords(
        id,
        _projectOf(id),
        sent,
        box: from,
        typed: typed,
      ),
      whole: (note) => note.withWords(sent),
    );
    return _draftOf(box, note);
  }

  /// [draft], the note [id]'s words, as it's saved: without the blank lines and
  /// spaces at its start and end, up to a picture there, but for one that the
  /// server never takes, its lines between as you wrote them (the owner,
  /// 2026-11-15, L143).
  BoxDraft _asSaved(String id, BoxDraft draft) {
    final text = draft.text;
    final ats = [
      for (final image in draft.images)
        if (_own[id]?[image.id]?.image.refused == null) image.at ?? text.length,
    ];
    final start = ats.fold(
      text.length - text.trimLeft().length,
      (first, at) => math.min(first, at),
    );
    final end = ats.fold(text.trimRight().length, math.max);
    if (end <= start) return BoxDraft(images: _movedTo(draft.images, 0, 0));
    return BoxDraft(
      text: text.substring(start, end),
      images: _movedTo(draft.images, start, end),
      chips: _picked([for (final chip in draft.chips) chip.movedBy(-start)]),
    );
  }

  static List<DraftImage> _movedTo(
    List<DraftImage> images,
    int start,
    int end,
  ) => [
    for (final DraftImage(:id, :name, :at) in images)
      DraftImage(id: id, name: name, at: (at ?? end).clamp(start, end) - start),
  ];

  /// Whether [sent] says of [note]'s words, chips and pictures what the server
  /// has.
  bool _reads(BoxDraft sent, Note note) {
    final NoteParts(:words, :chips, :pictures) = NoteParts.of(note);
    final left = _left[note.id] ?? const <String>{};
    final there = {for (final picture in pictures) picture.placement};
    return words == sent.text &&
        listEquals(chips, sent.chips) &&
        listEquals(
          [
            for (final (:placement, id: _, :at) in pictures)
              if (!left.contains(placement)) (placement, at),
          ],
          [
            for (final DraftImage(id: placement, name: _, :at) in sent.images)
              if (there.contains(placement)) (placement, at),
          ],
        );
  }

  /// Gives [call], a change of the note [id], to the server, once a move of it
  /// under way has ended, and tells its answer, or lets [lands] do so; to one
  /// that lacks it, the note goes [whole] ([_savesWhole]). The first
  /// that gets there empties the box the note was kept [from], if one. A note
  /// that went elsewhere since is let go of, or comes back as a new one with
  /// what you [wrote] in it ([_isGone]).
  Future<Note> _changes(
    String id,
    Future<Note> Function(DraftPlace? from) call, {
    required Note Function(Note note) whole,
    NoteBox? but,
    void Function(Note note)? lands,
    bool wrote = true,
  }) async {
    final done = Completer<void>();
    final calls = _calls[id] ??= {};
    if (_moves[id] case final moving?) await moving;
    calls.add(done.future);
    Future<Note> goes(DraftPlace? from) async {
      try {
        return await call(from);
      } on ServerLacks {
        return _savesWhole(id, whole, from, told: done.future);
      }
    }

    try {
      final from = _fromOf(id);
      final answer = from == null
          ? await goes(null)
          : await _drafts.sending(PlaceBox(from))(goes);
      if (!ref.mounted) return answer;
      final note = _placed(answer);
      if (from != null) isFrom(id, null);
      lands == null ? tell(note, but: but) : lands(note);
      return note;
    } on NoteGone catch (gone) {
      if (ref.mounted) _isGone(id, gone, wrote: wrote);
      rethrow;
    } finally {
      if (identical(_wholeSaves[id], done.future)) {
        unawaited(_wholeSaves.remove(id));
      }
      calls.remove(done.future);
      done.complete();
    }
  }

  /// Saves the note [id] whole with [change], as a server from before A608
  /// takes one alone: made on the note as the server last told it, once those
  /// before it have been told, or one would write over another, and once a move
  /// of it under way has ended, as it names the note's project. A note this
  /// device was told nothing of, and didn't begin, as after a restart with its
  /// project's Notes closed, is read first ([_asksFor]), and only one the server
  /// doesn't have starts empty. It has been itself with [told].
  Future<Note> _savesWhole(
    String id,
    Note Function(Note note) change,
    DraftPlace? from, {
    required Future<void> told,
  }) async {
    final before = _wholeSaves[id];
    _wholeSaves[id] = told;
    await before;
    if (_moves[id] case final moving?) await moving;
    if (!state.told.containsKey(id) &&
        !state.begun.containsKey(id) &&
        !_over.containsKey(id)) {
      await _asksFor(id);
    }
    // Let go of meanwhile, there's no note here to make it on.
    if (_over.containsKey(id)) throw const NoteGone('That note was deleted.');
    final note = state.told[id] ?? Note(id: id, project: _projectOf(id));
    return _backend.saveNote(change(note), box: from);
  }

  /// Reads the note [id] from its project's, for its boxes to take what the
  /// server has of it ([tell]), where it has it.
  Future<void> _asksFor(String id) async {
    for (final note in await _backend.notes(_projectOf(id))) {
      if (note.id == id) tell(note);
    }
  }

  /// The box the note [id] was kept from, which the server still keeps.
  DraftPlace? _fromOf(String id) {
    final beside = ref.read(boxBesideProvider.notifier);
    return placeFromJson(
      beside.of(_wordsOf(id), _from) ?? beside.of(_titleOf(id), _from),
    );
  }

  /// Each picture of the note [id] that this device alone has, and that isn't on
  /// its way, goes, but for one the server never takes.
  void _goOn(String id) {
    for (final placement in [...?_own[id]?.keys]) {
      _goes(id, placement);
    }
  }

  /// Puts the picture [placement] in the note [id], [waited] where the last
  /// start left it.
  void _goes(String id, String placement, {KeptSend? waited}) {
    final own = _own[id]?[placement];
    if (own == null || own.goes || own.image.refused != null) return;
    final keeps = ref.read(keptSendsProvider);
    final send =
        waited ??
        keeps.made(
          ToNotePicture(
            id,
            placement,
            project: _projectOf(id),
            from: _fromOf(id),
          ),
          words: own.before = _before(id, placement) ?? own.before,
          images: [own.image],
        );
    final ended = own.starts();
    final taken = _taking[(id, placement)];
    unawaited(
      keeps
          .until<Note>(
            send,
            (_) async {
              if (taken != null) await taken;
              return _changes(
                id,
                (from) => _backend.addNotePicture(
                  id,
                  _projectOf(id),
                  placement,
                  own.image,
                  after: _before(id, placement) ?? own.before,
                  box: from,
                ),
                whole: (note) => note.withPicture(
                  placement,
                  NoteImage.added(own.image.placedAs(placement)),
                  after: _before(id, placement) ?? own.before,
                ),
                lands: (note) => _landed(id, placement, note),
              );
            },
            ended: ended,
            waited: waited != null,
            goesUp: true,
          )
          .then<void>(
            (_) {},
            onError: (Object error, StackTrace stack) {
              if (!ref.mounted || !own.isGoing(ended)) return;
              own.stops();
              switch (error) {
                case NoteGone():
                  break;
                case Refused(:final reason, passes: false):
                  // It stands in its note, with why (A585).
                  own.image = own.image.refusedFor(reason);
                  final box = _wordsOf(id);
                  _images.becomes(box, placement, (_) => own.image);
                  _drafts.goesSoon(box);
                default:
                  _failed(error, stack, 'while putting a picture in a note');
              }
            },
          ),
    );
  }

  /// The words that stand before the picture [placement] in the note [id]'s box,
  /// as they're saved; null where the box doesn't hold it.
  String? _before(String id, String placement) {
    final BoxDraft(:text, :images) = _asSaved(id, _drafts.holds(_wordsOf(id)));
    for (final image in images) {
      if (image.id == placement) return text.substring(0, image.at);
    }
    return null;
  }

  /// The picture [placement] is in the note [id], which the server has as
  /// [note]. It stands in its box where you put it, and where the server took
  /// it elsewhere, among others in one place, the words say where.
  void _landed(String id, String placement, Note note) {
    final own = _own[id]?[placement];
    final box = _wordsOf(id);
    for (final image in note.images) {
      if (image case NoteImage(
        id: final kept?,
        placement: final each,
      ) when each == placement) {
        _images.becomes(
          box,
          placement,
          (image) => image.read
              ? image.withId(kept)
              : _there(id, kept, placement, image.name),
        );
      }
    }
    tell(note);
    if (_over.containsKey(id)) return;
    if (own == null) {
      // You took it out while it was on its way.
      if (_left[id]?.contains(placement) ?? false) _takes(id, placement);
      return;
    }
    own.stops();
    _own[id]?.remove(placement);
    if (!_drafts.unwritten(box) &&
        !_reads(_asSaved(id, _drafts.holds(box)), note)) {
      _drafts.goesSoon(box);
    }
  }

  /// Takes the picture [placement] out of the note [id], [waited] where the last
  /// start left that.
  void _takes(String id, String placement, {KeptSend? waited}) {
    final key = (id, placement);
    if (_taking.containsKey(key)) return;
    final keeps = ref.read(keptSendsProvider);
    _taking[key] = keeps
        .until<Note>(
          waited ?? keeps.made(ToNoteTake(id, placement)),
          (_) => _changes(
            id,
            (_) => _backend.takeNotePicture(id, placement),
            whole: (note) => note.withoutPicture(placement),
            wrote: false,
          ),
          waited: waited != null,
        )
        .then<void>(
          (_) => _left[id]?.remove(placement),
          onError: (Object error, StackTrace stack) {
            if (error is NoteGone) return;
            _failed(error, stack, 'while taking a picture out of a note');
          },
        )
        .whenComplete(() => unawaited(_taking.remove(key)));
  }

  /// What [kept] put in its note or took out, as the last start left it, goes
  /// on ([to]).
  void goOn(KeptSend kept, ToNote to) {
    final ToNote(note: id, :placement) = to;
    switch (to) {
      case ToNotePicture(:final project, :final from):
        final image = kept.images.firstOrNull;
        if (image == null) return;
        _projects.putIfAbsent(id, () => project);
        if (from != null) isFrom(id, from);
        _ownOf(id)[placement] = _Own(image)..before = kept.words;
        _images.becomes(_wordsOf(id), placement, (_) => image);
        _goes(id, placement, waited: kept);
      case ToNoteTake():
        (_left[id] ??= {}).add(placement);
        _takes(id, placement, waited: kept);
    }
  }

  /// Reports [error], but with no connection: it goes again once the server is
  /// back.
  void _failed(Object error, StackTrace stack, String doing) {
    if (!ref.mounted || _backend.reach.value.lost) return;
    reportError(error, stack, doing);
  }
}

/// What a note's words' box keeps the box it was kept from by, beside them
/// ([BoxBeside]).
const _from = 'from';

/// A picture of a note that this device alone has.
class _Own {
  _Own(this.image);

  YourImage image;

  /// The words that stood before it as it last set out.
  var before = '';

  Completer<void>? _going;

  /// Whether it's on its way, or waits for the server.
  bool get goes => _going != null;

  /// It sets out; what ends it.
  Future<void> starts() => (_going = Completer<void>()).future;

  bool isGoing(Future<void> ended) => identical(_going?.future, ended);

  void stops() {
    _going?.complete();
    _going = null;
  }
}

/// A note as [NoteSync.drawn] last drew it, and of what.
typedef _Drawn = ({
  Note base,
  String title,
  String words,
  List<MarkedImage> images,
  Note note,
});
