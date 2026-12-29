import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;
import 'package:ruddr_client/message_words.dart' show titleWordsOf;
import 'package:ruddr_client/pictures.dart' show pictureKeyOf;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/phone_platform.dart';
import '../model/page.dart' show PageId;
import '../model/picture.dart' show InNote;
import '../model/project.dart';
import '../model/review.dart' show ReviewBox;
import '../model/shortcuts.dart' show ChipKind, MessageChip;
import '../model/thread.dart';
import '../model/unposted.dart';
import 'box_lists.dart' show givenPicksProvider;
import '../widgets/held_here.dart';
import 'composer.dart' show composerDraftsProvider;
import 'composer_images.dart';
import 'draft_sync.dart';
import 'image_marks.dart';
import 'issue_glance.dart' show issueBoxSideProvider;
import 'kept_boxes.dart';
import 'mentions.dart' show mentionMarksProvider;
import 'menu_toast.dart';
import 'sent_once.dart' show unansweredProvider;
import 'thread_state.dart';

// A project's notes as its Notes view shows and writes them (the shell page,
// notes; shell.md, *Notes stay plain* and *Notes show their last update*).

/// A project's notes, the last updated first, with what you wrote in them,
/// and the one open, which keeps its place while you write in it.
@immutable
class Notes {
  const Notes({
    this.notes = const [],
    this.words = const {},
    this.read = false,
    this.failure,
    this.open,
    this.added,
  });

  final List<Note> notes;

  /// Each note's text as its box holds it, by id: its images' tokens their
  /// marks there, each image waiting in the box as a chip does (L114).
  final Map<String, String> words;

  /// Whether the server's notes were read, or failed to be: until then the
  /// list shows none, so that they show at once as they come.
  final bool read;

  /// Why the server's notes failed to be read, until a read comes: the
  /// list says so, and reads them again on a click, rather than showing
  /// none (loading.md).
  final Object? failure;

  /// The note open, by its id, whose title and text you write in.
  final String? open;

  /// The note + Note added last, by its id, whose title takes the focus.
  final String? added;
}

/// Each project's notes, read from the server as its Notes view opens, their
/// images each as it's drawn (A585). While one of yours waits to be saved, or
/// is being saved, or a deleted one waits on its toast's Undo, they stay as you
/// left them, and Notes shows them so if it opens again meanwhile. None is
/// saved empty (L133). A note's images wait in its box as a message's do
/// before it goes ([noteDraftOf]), and each new one goes with every save of
/// it until one lands, which keeps it by its id (L114). One the server never
/// takes stands there with why, and the notes stay while it does (A585).
final notesProvider = NotifierProvider.autoDispose
    .family<NotesNotifier, Notes, ProjectId>(NotesNotifier.new);

/// Each note's writes, by its id, whichever project's Notes made them: its
/// saves, its move and its delete, each once the one before it answered,
/// so a note moved to another project is written there only after its
/// move here (S501), as the last of them to run.
final noteWritesProvider = Provider<Map<String, Future<void>>>((ref) => {});

class NotesNotifier extends Notifier<Notes> {
  NotesNotifier(this.project);

  final ProjectId project;

  /// How long after you stop writing in a note it is saved.
  static const saveAfter = Duration(seconds: 1);

  /// How long the app's exit waits for the deletes it sends at the most:
  /// with the server away or slow, the app closes anyway, and the note stays
  /// on the server (L133).
  static const exitWaits = Duration(seconds: 2);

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

  /// Each note as the server last kept it, by id: what Undo brings back of
  /// one you emptied.
  final _saved = <String, Note>{};

  /// The notes deleted whose toast still shows, or sent whose message isn't
  /// taken yet, by id: each as Undo brings it back, and whether it waited
  /// to be saved. The server forgets each once its toast goes, and its
  /// message, if it has one, is taken.
  final _deleted = <String, ({Note note, bool unsaved})>{};

  /// The send under way that took each note out, by the note's id: the
  /// server forgets none of them before its message is taken, and one whose
  /// message is refused comes back. A note Undo brought back has none, its
  /// send's answer no longer its own.
  final _sending = <String, Object>{};

  /// The notes whose toast went while their send was under way, by id: the
  /// server forgets each once its message is taken.
  final _goneWhileSending = <String>{};

  /// The sends that wait for their note's images to be read.
  final _reading = <Object>{};

  /// The save each note waits for, after you stop writing in it, by id.
  final _waits = <String, Timer>{};

  /// The writes these notes made that haven't answered, each note's last,
  /// by its id: the ones the notes keep for, and leave to the writes.
  /// They run in each note's order ([noteWritesProvider]).
  final _writes = <String, Future<void>>{};

  /// The notes whose writes were queued while the notes were being read,
  /// by id: that read's answer for them is the queue's to give.
  final _writtenWhileReading = <String>{};

  /// The notes a move took out whose move hasn't answered, by id, each as
  /// it comes back if the move doesn't run or is refused (S501).
  final _moving = <String, Note>{};

  /// Each note's text as its box holds it, with its images' marks, by id
  /// ([Notes.words]).
  final _words = <String, String>{};

  /// Each note's images by the marks that stand for them in its box, by
  /// the note's id.
  final _marks = <String, Map<String, NoteImage>>{};

  String? _open;
  String? _added;

  /// Whether the server's notes were read, or failed to be, and why they
  /// failed.
  var _wasRead = false;

  /// Whether they're being read now, and whether they're read again after,
  /// as their project's count changed meanwhile (S501).
  var _readingAll = false;
  var _readAgain = false;
  Object? _failure;

  /// What keeps the notes while one of them waits to be saved, or is being
  /// saved, so that leaving Notes loses nothing.
  KeepAliveLink? _kept;

  @override
  Notes build() {
    _backend = ref.watch(backendProvider);
    // A delete that waits on its toast goes as the app does: before it
    // exits, or on a phone as it leaves the screen, where the system may
    // end it without asking.
    final closing = AppLifecycleListener(
      onExitRequested: _beforeExit,
      onHide: () {
        if (_onPhone) _forgetDeleted();
      },
    );
    ref
      ..onDispose(HeldHere.join(() => _kept != null))
      // After the life-cycle's call, in which the notes can neither be kept
      // nor shown.
      ..onCancel(() => scheduleMicrotask(_gone))
      // Kept while Notes was away, they may have changed elsewhere.
      ..onResume(
        () => scheduleMicrotask(() {
          if (ref.mounted && _wasRead) unawaited(_read());
        }),
      )
      ..onDispose(_stopWaiting)
      ..onDispose(closing.dispose);
    unawaited(_read());
    // A note moved on any device tells both projects when it moved, and
    // their counts (S501): as this one's moved time changes, or its count
    // comes to differ from the notes known here, they're read again, so a
    // note moved here shows, and one moved away goes, whatever else
    // changed its count meanwhile.
    ref.listen(
      projectsProvider.select(
        (all) => switch (all.value
            ?.where((each) => each.id == project)
            .firstOrNull) {
          final here? => (notes: here.notes, movedAt: here.notesMovedAt),
          null => null,
        },
      ),
      (before, now) {
        if (now == null) return;
        // One that changes while they're read, the first time too, reads
        // them again after: that read may have begun before it.
        if (_readingAll) {
          _readAgain = true;
        } else if (before?.movedAt != now.movedAt ||
            now.notes != _known.length) {
          unawaited(_read());
        }
      },
    );
    return const Notes();
  }

  /// Reads the project's notes again, after a read that failed.
  void reread() {
    _wasRead = false;
    _failure = null;
    _show(_notes);
    unawaited(_read());
  }

  /// Reads the project's notes, once the read under way, if any, ended.
  Future<void> _read() async {
    if (_readingAll) {
      _readAgain = true;
      return;
    }
    _readingAll = true;
    try {
      await _readOnce();
    } finally {
      _readingAll = false;
    }
    if (_readAgain && ref.mounted) {
      _readAgain = false;
      await _read();
    }
  }

  /// Reads the project's notes. The ones written here meanwhile stay as
  /// written, a new one too, and any other has the server's words, the newest
  /// ([_newest]); one the server held as this read began, and no longer holds,
  /// went, moved or deleted on another device (S501), and goes here too. One
  /// with a write queued or under way while it's read, a save, a move or a
  /// delete, takes nothing of it: its writes' answers set it, in their order,
  /// so a read begun before one of them never lands over it (S501).
  Future<void> _readOnce() async {
    final settled = {
      for (final note in _notes)
        if (_settled(note.id)) note.id,
    };
    final queued = {..._writes.keys};
    _writtenWhileReading.clear();
    final List<Note> read;
    try {
      read = [for (final note in await _backend.notes(project)) _asDrawn(note)];
    } catch (error, stack) {
      _report(error, stack, 'while reading notes');
      if (!ref.mounted) return;
      _wasRead = true;
      _failure = error;
      _show(_notes);
      return;
    }
    if (!ref.mounted) return;
    _wasRead = true;
    _failure = null;
    for (final id in settled) {
      if (_settled(id) && !read.any((note) => note.id == id)) _went(id);
    }
    queued
      ..addAll(_writtenWhileReading)
      ..addAll(_writes.keys);
    final taken = [
      for (final note in read)
        if (!queued.contains(note.id)) note,
    ];
    final here = {for (final note in _notes) note.id: note};
    final newest = [for (final note in taken) _newest(note, here[note.id])];
    _known.addAll(taken.map((note) => note.id));
    for (final note in taken) {
      _saved[note.id] = note;
    }
    _notes = [
      for (final note in _notes)
        if (!taken.any((each) => each.id == note.id)) note,
      for (final note in newest)
        if (!_deleted.containsKey(note.id)) note,
    ];
    for (final note in taken) {
      if (!_unsaved.contains(note.id)) _bind(note.id);
    }
    _show(_notes);
  }

  /// [read], a note as the server has it now, as it stands in these, where it
  /// was as [here]: yours while what you wrote in it is still to save, and the
  /// server's otherwise, with those of yours it never takes held beside its
  /// words (A585): where you put them, or after the words once they changed on
  /// another device.
  Note _newest(Note read, Note? here) {
    if (here == null) return read;
    if (_unsaved.contains(read.id)) return here;
    final held = [...here.images.where(_isRefused)];
    if (held.isEmpty) return read;
    return switch (_saved[read.id]) {
      final before? when _sameText(before, read) => here.copyWith(
        title: read.title,
        updatedAt: read.updatedAt,
      ),
      _ => noteHolding(read, held),
    };
  }

  /// Whether [a] and [b], a note as the server had it and has it, hold the same
  /// words, images and picks.
  static bool _sameText(Note a, Note b) =>
      a.text == b.text &&
      listEquals(a.chips, b.chips) &&
      listEquals(
        [for (final image in a.images) image.id],
        [for (final image in b.images) image.id],
      );

  /// Whether the note [id] stands as the server last kept it, none of its
  /// writes waiting or under way.
  bool _settled(String id) =>
      _saved.containsKey(id) &&
      !_unsaved.contains(id) &&
      !_writes.containsKey(id);

  /// [note] with each image the server keeps as it's drawn: by its id, and
  /// read as large as its place takes once that shows (A585).
  static Note _asDrawn(Note note) => note.images.isEmpty
      ? note
      : note.copyWith(
          images: [
            for (final image in note.images)
              switch (image) {
                NoteImage(:final id?, image: null) => NoteImage.kept(
                  id,
                  image: YourImage.kept(
                    id: id,
                    name: imageNameOf(id),
                    at: InNote(note.id),
                  ),
                ),
                _ => image,
              },
          ],
        );

  /// Whether [image] goes to an agent only with its bytes: one the server
  /// keeps by an id that doesn't say what it holds, as each from before A585.
  static bool _goesWhole(NoteImage image) => switch (image) {
    NoteImage(:final id?, :final image) =>
      !(image?.read ?? false) && pictureKeyOf(id) == null,
    _ => false,
  };

  /// The note [note]'s [image] as an agent gets it, read whole from the
  /// server where it [_goesWhole].
  Future<NoteImage> _asSent(String note, NoteImage image) async =>
      switch (image.id) {
        final id? when _goesWhole(image) => NoteImage.kept(
          id,
          image: YourImage(
            name: imageNameOf(id),
            bytes: (await _backend.readPicture(id, InNote(note))).bytes,
          ),
        ),
        _ => image,
      };

  /// Whether the server never takes [image].
  static bool _isRefused(NoteImage image) => image.image?.refused != null;

  /// The note [id] has each of [now]'s images as another, wherever it stands,
  /// in the notes and in its box, or as a move took it out; and it was last
  /// saved [at], if it was.
  void _become(String id, Map<NoteImage, NoteImage> now, {DateTime? at}) {
    Note became(Note note) => note.copyWith(
      updatedAt: at,
      images: [for (final image in note.images) now[image] ?? image],
    );
    _notes = [for (final each in _notes) each.id == id ? became(each) : each];
    if (_moving[id] case final moving?) _moving[id] = became(moving);
    _marks[id]?.updateAll((_, image) => now[image] ?? image);
  }

  /// The mark that stands for [image] in the note [id]'s box, if any does.
  String? _markOf(String id, NoteImage image) => _marks[id]?.entries
      .where((each) => identical(each.value, image))
      .firstOrNull
      ?.key;

  /// Puts the note [id]'s images in its box, each marked once, and its text
  /// there as the box holds it, each token the mark of the image it names
  /// ([Notes.words]). The first time, the marks left in its box from before
  /// go. What you picked in it is a pick here too, for its box to draw (S757).
  void _bind(String id) {
    final note = _noteOf(id);
    if (note == null) return;
    ref.read(mentionMarksProvider).picked(note.chips);
    final draft = noteDraftOf(id);
    final images = ref.read(composerImagesProvider.notifier);
    if (!_marks.containsKey(id)) images.take(draft, '');
    final marks = _marks[id] ??= {};
    String? markOf(NoteImage image) {
      if (_markOf(id, image) case final mark?) return mark;
      final bytes = image.image;
      if (bytes == null) return null;
      final mark = images.mark(draft, [bytes]).single.mark;
      marks[mark] = image;
      return mark;
    }

    _words[id] = note.text.replaceAllMapped(imageTokens, (token) {
      final number = int.parse(token[1]!);
      if (number > note.images.length) return token[0]!;
      return markOf(note.images[number - 1]) ?? token[0]!;
    });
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

  /// Keeps a note of [title] and [text], written elsewhere, with the
  /// [images] its tokens name and what you picked in it, as the note dialog
  /// keeps one (design page 20, v2): saved at once, at the top until the server
  /// dates it, and opened nothing. Returns its id.
  String keep({
    required String title,
    required String text,
    List<YourImage> images = const [],
    KeptBox? box,
  }) {
    final note = _trimmed(
      Note.newOn(project).copyWith(
        title: title,
        text: text,
        images: [for (final image in images) NoteImage.added(image)],
        chips: _pickedIn(text),
      ),
    );
    _notes = [note, ..._notes];
    _bind(note.id);
    _unsaved.add(note.id);
    if (box != null) _writtenIn[note.id] = box;
    _save(note.id);
    _show(_notes);
    return note.id;
  }

  /// The box each note the dialog kept was written in, by the note's id,
  /// which its first save empties (A533).
  final _writtenIn = <String, KeptBox>{};

  /// Opens the note [id], leaving the one open.
  void open(String id) {
    if (_open == id) return;
    _leave();
    _open = id;
    _show(_notes);
  }

  /// Leaves the note [id], if it is the one open: it is saved now if you
  /// wrote in it, or goes away if it's empty, and it takes its place by its
  /// last update. Its text loses the blank lines and spaces at its start
  /// and end, as it is saved ([_trimmed]). One the server keeps that you
  /// emptied goes as a delete does, its toast's Undo bringing it back as the
  /// server last kept it.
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
    if (note.isEmpty) {
      _takeOut(id, back: _saved[id]);
      return;
    }
    final trimmed = _trimmed(note);
    if (trimmed.text != note.text) {
      _notes = [for (final each in _notes) each.id == id ? trimmed : each];
      if (_words[id] case final words?) _words[id] = words.trim();
    }
    if (_unsaved.contains(id)) _save(id);
  }

  /// [note] as it is saved: its text without the blank lines and spaces at
  /// its start and end, its lines between as you wrote them (the owner,
  /// 2026-11-15, L143), and what you picked where it stands in it then.
  static Note _trimmed(Note note) {
    final before = note.text.length - note.text.trimLeft().length;
    return note.copyWith(
      text: note.text.trim(),
      chips: [for (final chip in note.chips) chip.movedBy(-before)],
    );
  }

  /// What you picked in [text], a note's as it's kept: whatever the agent
  /// you send it to takes of it ([_send]), but for a command, which runs
  /// nothing in a note.
  List<MessageChip> _pickedIn(String text) => [
    for (final chip in ref.read(mentionMarksProvider).chipsIn(text))
      if (chip.kind != ChipKind.command) chip,
  ];

  /// Writes [words] in the note [id]'s box, its text as its box holds it,
  /// with the marks of the images waiting there ([Notes.words]): the note
  /// keeps each mark's image as its token, and a new one as one to save;
  /// one whose mark left the words leaves the note with it (L114).
  void writeWords(String id, String words) {
    if (_noteOf(id) == null) return;
    final marks = _marks[id] ??= {};
    final (:text, images: placed) = keptForm(
      words,
      ref.read(composerImagesProvider)[noteDraftOf(id)] ?? const [],
    );
    _words[id] = words;
    write(
      id,
      text: text,
      images: [
        for (final image in placed)
          marks[image.mark] ??= NoteImage.added(image.image),
      ],
    );
  }

  /// Writes [title], and [text] with its [images] and what you picked in it,
  /// in the note [id], which is saved a moment after you stop.
  void write(
    String id, {
    String? title,
    String? text,
    List<NoteImage>? images,
  }) {
    final note = _noteOf(id);
    if (note == null) return;
    _notes = [
      for (final each in _notes)
        each.id == id
            ? each.copyWith(
                title: title,
                text: text,
                images: images,
                chips: text == null ? null : _pickedIn(text),
              )
            : each,
    ];
    _unsaved.add(id);
    _keep();
    _waits.remove(id)?.cancel();
    _waits[id] = Timer(saveAfter, () => _save(id));
    _show(_notes);
  }

  /// Deletes the note [id] at once, and shows the toast whose Undo brings
  /// it back whole, as it stood (L133). The server forgets it once the toast
  /// goes, after any save of it under way has landed. An empty one the
  /// server never kept goes with no toast.
  void delete(String id) {
    final note = _noteOf(id);
    if (note == null) return;
    _takeOut(id, back: note);
  }

  /// Sends the note [id] to [chat], [name] in the list, as your message
  /// (shell.md, *A note goes to an agent*; L153): its title and text as Copy
  /// puts them ([noteWordsOf]), with its images and what you picked in it
  /// that its agent takes (S757), the way any message of yours goes
  /// ([DraftSync.send]), leaving the words you write in that chat as they are.
  /// The note goes at once, as a delete takes it, its toast naming where it
  /// went, and Undo brings it back, the message staying sent. An image that
  /// goes with its bytes ([_goesWhole]) is read first: the message goes with
  /// every image, or, one that can't be read, the note stays as it is and that
  /// is reported. It goes as the chat's message, in its thread's own send
  /// ([ThreadNotifier.send]): a note is a message, so it is on its way in that
  /// chat as any of yours, under its send's id, until the server confirms it,
  /// going again by itself where its answer is lost (A515). Only a refusal
  /// brings the note back, its toast gone or not, unless Undo did, and is
  /// reported.
  void sendTo(String id, {required ChatId chat, required String name}) {
    final note = _noteOf(id);
    if (note == null || note.isEmpty) return;
    if (!note.images.any(_goesWhole)) {
      return _send(note, chat: chat, name: name);
    }
    // Notes stay while the images are read, so a send you chose goes even
    // once you've left them.
    final reading = Object();
    _reading.add(reading);
    _keep();
    unawaited(
      Future.wait([for (final image in note.images) _asSent(id, image)]).then(
        (read) {
          _reading.remove(reading);
          if (!ref.mounted) return;
          final now = _noteOf(id);
          if (now == null || now.isEmpty) return _keep();
          final byId = {for (final image in read) ?image.id: image};
          _send(
            now.copyWith(
              images: [for (final image in now.images) byId[image.id] ?? image],
            ),
            chat: chat,
            name: name,
          );
        },
        onError: (Object error, StackTrace stack) {
          _reading.remove(reading);
          _report(error, stack, 'while reading a note\'s image');
          _keep();
        },
      ),
    );
  }

  /// Sends [note], its images' bytes read, as [sendTo] says.
  void _send(Note note, {required ChatId chat, required String name}) {
    final id = note.id;
    final images = [for (final image in note.images) ?image.image];
    final words = noteWordsOf(note);
    // Its title stands ahead of its text there.
    final ahead = words.length - note.text.length;
    final picks = ref.read(givenPicksProvider).takenIn(chat, [
      for (final chip in note.chips) chip.movedBy(ahead),
    ]);
    Future<void> goes(List<MessageChip> chips) => ref
        .read(threadProvider(chat).notifier)
        .send(words, images: images, chips: chips, keepsDraft: true);
    final send = Object();
    _sending[id] = send;
    _goneWhileSending.remove(id);
    _takeOut(id, back: note, sentTo: name);
    unawaited(
      switch (picks) {
        final List<MessageChip> known => goes(known),
        final Future<List<MessageChip>> coming => coming.then(goes),
      }.then(
        (_) {
          if (!ref.mounted || _sending[id] != send) return;
          _sending.remove(id);
          if (_goneWhileSending.remove(id)) forgetDeleted(id);
          _keep();
        },
        onError: (Object error, StackTrace stack) {
          _report(error, stack, 'while sending a note');
          if (!ref.mounted || _sending[id] != send) return;
          _sending.remove(id);
          _goneWhileSending.remove(id);
          undoDelete(id);
        },
      ),
    );
  }

  /// Post as an issue (flags.md): the note [id] as a new issue of [title]
  /// and [body] in its project's repository on GitHub, as you. Once GitHub
  /// has it, the note goes, as the server let it go, and a toast names the
  /// issue, with Open; there's no Undo. One refused is [Refused], the note
  /// as it was. One whose answer is lost throws too, since what posts on
  /// GitHub never goes again by itself (A509): your next Post of the note
  /// goes under the same id, by which the server makes one issue.
  Future<void> post(
    String id, {
    required String title,
    required String body,
  }) async {
    final note = _noteOf(id);
    if (note == null) return;
    final issue = await ref.read(unansweredProvider).send(
      (#postedIssue, id),
      (sendId) =>
          _backend.postIssue(id, title: title, body: body, sendId: sendId),
    );
    if (!ref.mounted) return;
    _known.remove(id);
    _saved.remove(id);
    _takeOut(id, back: null);
    ref.read(noteToastProvider.notifier).posted(project, id, issue, title);
  }

  /// Moves the note [id] to project [to] (S501), in its writes' queue: what
  /// you wrote in it not yet saved is saved first, after the saves under
  /// way, and it moves once they all landed. It leaves these notes at once,
  /// as you pick it, so nothing more is written in it here, and shows in
  /// [to]'s, which are read again as the server tells it moved. When a save
  /// before it fails, which is reported, it doesn't move; when the server
  /// refuses the move, which is reported, or never takes one of its images,
  /// which then says why (A585), it stays. Either way it comes back where it
  /// was, as Undo brings back a deleted note ([_putBack]), with what you
  /// wrote, still to save if it wasn't.
  void moveTo(String id, ProjectId to) {
    final note = _noteOf(id);
    if (note == null || to == project) return;
    // One never saved, left empty, is nowhere to move from.
    if (note.isEmpty && !_known.contains(id)) return;
    if (_unsaved.contains(id)) _save(id);
    _takeOutHere(id);
    _moving[id] = note;
    _show(_notes);
    final refused = note.images.where(_isRefused).length;
    _write(id, () async {
      // A save before it failed: its words are still to save, here; or it
      // went without an image, refused only now, which stands here with why.
      final unsaved = _unsaved.contains(id);
      final now = _moving[id]?.images.where(_isRefused).length ?? 0;
      if (unsaved || now > refused) {
        if (_moving.remove(id) case final back? when ref.mounted) {
          _putBack(back, unsaved: unsaved);
        }
        return;
      }
      try {
        await _backend.moveNote(id, to);
      } catch (_) {
        if (_moving.remove(id) case final back? when ref.mounted) {
          _putBack(back, unsaved: false);
        }
        rethrow;
      }
      _moving.remove(id);
      _known.remove(id);
      _saved.remove(id);
    }, 'while moving a note');
  }

  /// Puts [note] back in the notes, one a delete or a move took out, whole,
  /// at its place by its last update, saved again a moment after if it
  /// waited to be: Undo of a delete, and a move that didn't run or was
  /// refused, alike (S501).
  void _putBack(Note note, {required bool unsaved}) {
    final id = note.id;
    _notes = [note, ..._notes];
    _bind(id);
    if (unsaved) {
      _unsaved.add(id);
      _waits[id] = Timer(saveAfter, () => _save(id));
    }
    _show(_notes);
    _keep();
  }

  /// The note [id] went from this project, moved or deleted, here or on
  /// another device: it leaves the notes, its box's words and images with
  /// it, and the server holds it here no more.
  void _went(String id) {
    _takeOutHere(id);
    _known.remove(id);
    _saved.remove(id);
  }

  /// Takes the note [id] out of the notes, its box's words and images with
  /// it, and returns whether it waited to be saved.
  bool _takeOutHere(String id) {
    _waits.remove(id)?.cancel();
    final unsaved = _unsaved.remove(id);
    _words.remove(id);
    if (_marks.remove(id) != null) {
      ref.read(composerImagesProvider.notifier).take(noteDraftOf(id), '');
    }
    if (_open == id) _open = null;
    if (_added == id) _added = null;
    _notes = [
      for (final each in _notes)
        if (each.id != id) each,
    ];
    return unsaved;
  }

  /// Takes the note [id] out of the notes, and, when there is something to
  /// bring [back], keeps it until its toast goes, the toast showing, which
  /// names the chat it was [sentTo], if it was; the server forgets one it
  /// kept then.
  void _takeOut(String id, {required Note? back, String? sentTo}) {
    final unsaved = _takeOutHere(id);
    _show(_notes);
    if (back == null || back.isEmpty) {
      _forget(id);
    } else {
      _deleted[id] = (
        note: back,
        unsaved: unsaved && !identical(back, _saved[id]),
      );
      ref
          .read(noteToastProvider.notifier)
          .show(project, id, lineOf: back, sentTo: sentTo);
    }
    _keep();
  }

  /// Brings back the note [id] deleted, whole, while its toast shows: at
  /// its place by its last update, saved again a moment after if it waited
  /// to be.
  void undoDelete(String id) {
    final deleted = _deleted.remove(id);
    if (deleted == null) return;
    _sending.remove(id);
    _goneWhileSending.remove(id);
    ref.read(noteToastProvider.notifier).hide(id);
    _putBack(deleted.note, unsaved: deleted.unsaved);
  }

  /// The toast of the note [id] deleted went: the server forgets it, once
  /// its message is taken if it is on its way to an agent.
  void forgetDeleted(String id) {
    if (_sending.containsKey(id)) {
      if (_deleted.containsKey(id)) _goneWhileSending.add(id);
      return;
    }
    if (_deleted.remove(id) == null) return;
    _forget(id);
    _keep();
  }

  /// The server forgets the note [id], if it keeps it, once any save of it
  /// under way has landed.
  void _forget(String id) {
    _saved.remove(id);
    if (_known.remove(id)) {
      _write(id, () => _backend.deleteNote(id), 'while deleting a note');
    }
  }

  /// Sends the deletes that wait on their toast, the toast going with them,
  /// and returns once they land.
  Future<void> _forgetDeleted() {
    final ids = [..._deleted.keys];
    for (final id in ids) {
      ref.read(noteToastProvider.notifier).hide(id);
      forgetDeleted(id);
    }
    return Future.wait([for (final id in ids) ?_writes[id]]);
  }

  /// Before the app exits, the deletes that wait on their toast go, and it
  /// exits once they land, or after [exitWaits] at the most.
  Future<AppExitResponse> _beforeExit() async {
    if (_deleted.isEmpty) return AppExitResponse.exit;
    await _forgetDeleted().timeout(exitWaits, onTimeout: () => const []);
    return AppExitResponse.exit;
  }

  /// Whether the app runs on a phone, which the system may end once it
  /// leaves the screen.
  static bool get _onPhone => isPhone(defaultTargetPlatform);

  /// Saves the note [id] as it is once the saves before it have landed, so
  /// that it names each image they kept by its id, the new ones with their
  /// bytes; the server's time dates it once the save lands, and each new
  /// image it carried is kept by its id from then on, its text trimmed
  /// ([_trimmed]). One that fails is still yours to save, kept as you wrote
  /// it, and saved again as you write in it or leave it, or as Notes goes,
  /// its new images with it; one a move took out meanwhile keeps its words
  /// to save, so the move doesn't run (S501). It goes without an image that
  /// the server never takes ([_saveTaken]).
  void _save(String id) {
    _waits.remove(id)?.cancel();
    final asked = _noteOf(id);
    if (asked == null || !_unsaved.remove(id)) return;
    // None is saved empty: one you emptied goes as you leave it (L133).
    if (asked.isEmpty) return _keep();
    _known.add(id);
    _write(id, () async {
      final ({Note sent, Note saved})? save;
      try {
        save = await _saveTaken(id, _noteOf(id) ?? asked);
      } catch (_) {
        if (ref.mounted && (_noteOf(id) != null || _moving.containsKey(id))) {
          _unsaved.add(id);
        }
        rethrow;
      }
      if (!ref.mounted) return;
      if (save case (:final sent, :final saved)) {
        _landed(id, sent, saved);
      } else if (!_saved.containsKey(id)) {
        _known.remove(id);
      }
    }, 'while saving a note');
  }

  /// Saves [note], the note [id], with its new images, which go up first; and
  /// what went, and the server's answer. One the server never takes stands in
  /// the note with why from then on, and the note goes without it, so that no
  /// word is lost (A585): nothing of it where that image was all it held.
  Future<({Note sent, Note saved})?> _saveTaken(String id, Note note) async {
    final sent = _trimmed(noteWithOnly(note, (image) => !_isRefused(image)));
    if (sent.isEmpty) return null;
    try {
      final saved = switch (_writtenIn[id]) {
        final box? => await ref.read(draftSyncProvider).sending(box)(
          (box) => _backend.saveNote(sent, box: box),
        ),
        null => await _backend.saveNote(sent),
      };
      _writtenIn.remove(id);
      return (sent: sent, saved: saved);
    } on Refused catch (refused) {
      final never = refused.passes
          ? const <NoteImage, NoteImage>{}
          : await _neverTaken(sent, refused.reason);
      if (never.isEmpty || !ref.mounted) rethrow;
      final box = ref.read(composerImagesProvider.notifier);
      for (final MapEntry(key: image, value: now) in never.entries) {
        if (_markOf(id, image) case final mark?) {
          box.refusedFor(noteDraftOf(id), mark, now.image!.refused!);
        }
      }
      _become(id, never);
      return _saveTaken(
        id,
        note.copyWith(
          images: [for (final image in note.images) never[image] ?? image],
        ),
      );
    }
  }

  /// Those of [note]'s new images that the server never takes, each with why:
  /// as it says of each by itself, or, a server that takes one only within its
  /// note (S748), as it said of the save, [why].
  Future<Map<NoteImage, NoteImage>> _neverTaken(Note note, String why) async {
    final never = <NoteImage, NoteImage>{};
    for (final image in note.images) {
      final own = image.id == null ? image.image : null;
      if (own == null) continue;
      try {
        if (await _backend.putUpImage(own) != null) continue;
        never[image] = NoteImage.added(own.refusedFor(why));
      } on Refused catch (refused) {
        if (refused.passes) rethrow;
        never[image] = NoteImage.added(own.refusedFor(refused.reason));
      }
    }
    return never;
  }

  /// The save of [sent], the note [id], landed as [saved]: it takes the
  /// server's time, and each new image it carried the id the server keeps
  /// it by ([_become]).
  void _landed(String id, Note sent, Note saved) {
    final kept = <NoteImage, NoteImage>{};
    for (final (index, image) in sent.images.indexed) {
      if (image.id == null && index < saved.images.length) {
        kept[image] = saved.images[index];
      }
    }
    _saved[id] = sent.copyWith(
      updatedAt: saved.updatedAt,
      images: [for (final image in sent.images) kept[image] ?? image],
    );
    _become(id, kept, at: saved.updatedAt);
    _show(_notes);
  }

  /// Runs [write] after the note [id]'s writes before it, any project's
  /// ([noteWritesProvider]). One that fails is reported.
  void _write(String id, Future<void> Function() write, String doing) {
    if (_readingAll) _writtenWhileReading.add(id);
    final writes = ref.read(noteWritesProvider);
    final after = writes[id] ?? Future<void>.value();
    final done = after.then((_) => write()).catchError((
      Object error,
      StackTrace stack,
    ) {
      _report(error, stack, doing);
    });
    writes[id] = done;
    _writes[id] = done;
    _keep();
    unawaited(
      done.whenComplete(() {
        if (identical(writes[id], done)) writes.remove(id);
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
  /// saved, or holds an image the server never takes, or a deleted one waits
  /// on its toast, or a sent one on its images or its message's answer, and
  /// lets them go with Notes once none is.
  void _keep() {
    if (!ref.mounted) return;
    if (_unsaved.isNotEmpty ||
        _notes.any((note) => note.images.any(_isRefused)) ||
        _writes.isNotEmpty ||
        _deleted.isNotEmpty ||
        _sending.isNotEmpty ||
        _reading.isNotEmpty) {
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
      words: Map.unmodifiable(_words),
      read: _wasRead,
      failure: _failure,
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

/// The note deleted whose toast shows, while it does (L133): its project,
/// its id, the line the toast reads, the chat's name it was sent to, if it
/// was (L153), or the issue it was posted as (flags.md), and how many times
/// one has shown, so that another delete shows its own. A review Ask an
/// agent gave (A392), or an issue Start gave (A400), shows its own, with
/// the review or the issue's number in place of a note; an issue's also
/// with your first note on it that went with the Start, if one did
/// ([first]; A429); and so does what you deleted unposted (A398), with what
/// brings it back. It has Undo while it [undoes], and a posted one's Open in
/// its place.
typedef NoteToastShown = ({
  ProjectId project,
  String note,
  String line,
  String? sentTo,
  PostedIssue? posted,
  PageId? review,
  int? issue,
  bool undoes,
  FirstNoteSent? first,
  ({String dropped, UnpostedKind kind})? unposted,
  int shown,
});

/// Your first note on an issue as it went from its box, [box], by the key
/// its words are kept by: its [words] and the [images] they carried.
typedef FirstNoteSent = ({KeptBox box, String words, List<YourImage> images});

final noteToastProvider = NotifierProvider<NoteToast, NoteToastShown?>(
  NoteToast.new,
);

class NoteToast extends Notifier<NoteToastShown?> {
  var _shown = 0;

  @override
  NoteToastShown? build() => null;

  /// Shows the toast of [project]'s note [note], deleted as [lineOf] was:
  /// its title, or its words' first line when it has none, and the chat's
  /// name it was [sentTo], if it was. One that showed goes, the server
  /// forgetting its note.
  void show(
    ProjectId project,
    String note, {
    required Note lineOf,
    String? sentTo,
  }) {
    final before = state;
    state = (
      project: project,
      note: note,
      line: _lineOf(lineOf),
      sentTo: sentTo,
      posted: null,
      review: null,
      issue: null,
      undoes: true,
      first: null,
      unposted: null,
      shown: ++_shown,
    );
    _went(before, note);
  }

  /// Shows the toast of review [review], of [project]'s, given by Ask an
  /// agent to the chat named [sentTo], new or one of the project's, with
  /// the ask it went with, [line], and Undo, which gives it back to you
  /// ([takeBack]; github.md, *Either way, you stay where you were*; A392).
  /// One that chat held before you asked [undoes] nothing: it was never
  /// yours to have back (A488).
  void reviewSent(
    ProjectId project,
    PageId review, {
    required String sentTo,
    required String line,
    bool undoes = true,
  }) {
    final before = state;
    state = (
      project: project,
      note: '',
      line: line.trim().split('\n').first,
      sentTo: sentTo,
      posted: null,
      review: review,
      issue: null,
      undoes: undoes,
      first: null,
      unposted: null,
      shown: ++_shown,
    );
    _went(before, '');
  }

  /// Undo of Ask an agent: review [review] is yours again, a reviewer it
  /// started stopped and gone (S567).
  void takeBack(PageId review) {
    if (state?.review != review) return;
    state = null;
    unawaited(
      ref
          .read(backendProvider)
          .takeReviewBack(review)
          .then<void>(
            (_) {},
            onError: (Object error, StackTrace stack) =>
                _report(error, stack, 'while giving a review back'),
          ),
    );
  }

  /// Shows the toast of [project]'s issue [issue], given by Start to the
  /// chat named [sentTo], new or one of the project's, with the ask it went
  /// with, [line], and Undo, which links it to no chat again
  /// ([takeIssueBack]; github.md: "The toast names where it went, with
  /// Undo, which stops and removes a chat it started"; A400), and gives the
  /// words of your [first] note back to its box, if one went with it.
  void issueSent(
    ProjectId project,
    int issue, {
    required String sentTo,
    required String line,
    FirstNoteSent? first,
  }) {
    final before = state;
    state = (
      project: project,
      note: '',
      line: line.trim().split('\n').first,
      sentTo: sentTo,
      posted: null,
      review: null,
      issue: issue,
      undoes: true,
      first: first,
      unposted: null,
      shown: ++_shown,
    );
    _went(before, '');
  }

  /// Shows the toast of what you hadn't posted on [row], of [project]'s,
  /// deleted as [dropped]: its title, and Undo, which brings all of it back
  /// ([undoUnposted]; design page 122; A398).
  void unpostedDeleted(ProjectId project, String dropped, Unposted row) {
    final before = state;
    state = (
      project: project,
      note: '',
      line: row.titleLabel,
      sentTo: null,
      posted: null,
      review: null,
      issue: null,
      undoes: true,
      first: null,
      unposted: (dropped: dropped, kind: row.kind),
      shown: ++_shown,
    );
    _went(before, '');
  }

  /// Undo of a Delete of what you hadn't posted, [dropped]: it's back where
  /// it stood (S709). One the server refuses says why in the menu's toast.
  void undoUnposted(String dropped) {
    if (state?.unposted?.dropped != dropped) return;
    state = null;
    unawaited(
      ref
          .read(backendProvider)
          .restoreUnposted(dropped)
          .then<void>(
            (_) {},
            onError: (Object error, StackTrace stack) {
              if (error case Refused(:final reason)) {
                ref.read(menuToastProvider.notifier).show(reason);
              }
              _report(error, stack, "while bringing back what isn't posted");
            },
          ),
    );
  }

  /// Undo of Start: [project]'s issue [issue] is linked to no chat, a
  /// coordinator it started stopped and gone (S579). The words of your first
  /// note on it come back to the box they went from, on its Note side,
  /// unless something else stands there by then, as a message taken back
  /// from a thread does (A282).
  void takeIssueBack(ProjectId project, int issue) {
    final shown = state;
    if (shown == null || shown.issue != issue || shown.project != project) {
      return;
    }
    state = null;
    unawaited(
      ref.read(backendProvider).takeIssueBack(project, issue).then<void>(
        (_) {
          if (shown.first case final first?) _giveBack(first);
        },
        onError: (Object error, StackTrace stack) =>
            _report(error, stack, 'while taking an issue back'),
      ),
    );
  }

  /// Puts [first], taken back with its Start, in its box again.
  void _giveBack(FirstNoteSent first) {
    final drafts = ref.read(composerDraftsProvider.notifier);
    final images = ref.read(composerImagesProvider.notifier);
    final held = ref.read(composerDraftsProvider)[first.box] ?? '';
    if (withoutImageMarks(held).trim().isNotEmpty ||
        images.waiting(first.box, held).isNotEmpty) {
      return;
    }
    ref.read(issueBoxSideProvider(first.box).notifier).choose(ReviewBox.note);
    drafts.restore(first.box, first.words, images: first.images);
  }

  /// Shows the toast of [project]'s note [note] posted as [issue], titled
  /// [title]: its number, and Open, which opens it on GitHub.
  void posted(ProjectId project, String note, PostedIssue issue, String title) {
    final before = state;
    state = (
      project: project,
      note: note,
      line: titleWordsOf(title.trim()),
      sentTo: null,
      posted: issue,
      review: null,
      issue: null,
      undoes: true,
      first: null,
      unposted: null,
      shown: ++_shown,
    );
    _went(before, note);
  }

  /// The toast [before] went for another's, that of note [note]: the server
  /// forgets its note.
  void _went(NoteToastShown? before, String note) {
    // A review's toast, or an issue's, has no note for the server to forget.
    if (before != null &&
        before.review == null &&
        before.issue == null &&
        before.unposted == null &&
        before.note != note) {
      ref
          .read(notesProvider(before.project).notifier)
          .forgetDeleted(before.note);
    }
  }

  /// The toast of the note [note] went, its time up: the server forgets it.
  void gone(String note) {
    final shown = state;
    if (shown == null || shown.note != note) return;
    state = null;
    if (shown.review != null || shown.issue != null || shown.unposted != null) {
      return;
    }
    ref.read(notesProvider(shown.project).notifier).forgetDeleted(note);
  }

  /// Undo brings the note [note] back.
  void undo(String note) {
    final shown = state;
    if (shown == null || shown.note != note) return;
    ref.read(notesProvider(shown.project).notifier).undoDelete(note);
  }

  /// Takes the toast of the note [note] down, if it shows.
  void hide(String note) {
    if (state?.note == note) state = null;
  }

  /// [note]'s title, or its words' first line when it has none.
  static String _lineOf(Note note) {
    final title = note.title.trim();
    if (title.isNotEmpty) return title;
    return note.lineText
        .split('\n')
        .map((line) => line.trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => '');
  }
}

/// [note]'s words as Copy puts them, and as it goes to an agent (L153): its
/// title, then its text, a blank line between, each left out when empty.
String noteWordsOf(Note note) => [
  for (final part in [note.title, note.text])
    if (part.trim().isNotEmpty) part,
].join('\n\n');

/// What the note [id]'s box is known by among the message boxes, which
/// keeps its images ([composerImagesProvider]).
(String, String) noteDraftOf(String id) => ('note', id);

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
