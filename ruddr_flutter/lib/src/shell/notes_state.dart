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
import '../model/shortcuts.dart' show MessageChip;
import '../model/thread.dart';
import 'box_lists.dart' show givenPicksProvider;
import '../widgets/held_here.dart';
import '../widgets/reported.dart';
import 'composer.dart' show composerDraftsProvider;
import 'composer_images.dart';
import 'draft_sync.dart';
import 'image_marks.dart';
import 'issue_glance.dart' show issueBoxSideProvider;
import 'kept_boxes.dart';
import 'kept_sends.dart' show KeepsSends, keptSendsProvider;
import 'menu_toast.dart';
import 'note_boxes.dart';
import 'send_to.dart' show KeptSend, ToNewIssue;
import 'sent_once.dart' show sendOnce;
import 'thread_state.dart';
import 'time.dart' show clockProvider;

// A project's notes as its Notes view shows and writes them (the shell page,
// notes; shell.md, *Notes stay plain* and *Notes show their last update*).

/// A project's notes, the last updated first, as your boxes hold them, and the
/// one open, which keeps its place while you write in it.
@immutable
class Notes {
  const Notes({
    this.notes = const [],
    this.read = false,
    this.failure,
    this.open,
    this.added,
  });

  final List<Note> notes;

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
/// images each as it's drawn (A585). What you write in them is their boxes'
/// ([NoteTitleBox], [NoteWordsBox]), which save it and keep it wherever you go
/// (A608). While a deleted one waits on its toast's Undo, or a move or a delete
/// is on its way, they stay as you left them, and Notes shows them so if it
/// opens again meanwhile. None is saved empty (L133).
final notesProvider = NotifierProvider.autoDispose
    .family<NotesNotifier, Notes, ProjectId>(NotesNotifier.new);

/// Each note's moves and deletes, by its id, whichever project's Notes made
/// them, each once the one before it answered (S501).
final noteWritesProvider = Provider<Map<String, Future<void>>>((ref) => {});

class NotesNotifier extends Notifier<Notes> {
  NotesNotifier(this.project);

  final ProjectId project;

  /// How long after you stop writing in a note it is saved, as what you write
  /// in any box is.
  static const saveAfter = draftPause;

  /// How long the app's exit waits for the deletes it sends at the most:
  /// with the server away or slow, the app closes anyway, and the note stays
  /// on the server (L133).
  static const exitWaits = Duration(seconds: 2);

  /// The backend the notes are read from.
  late Backend _backend;

  /// The notes as they are now, which [state] shows.
  var _notes = const <Note>[];

  /// The notes the server has in this project, by id, as its read or the answer
  /// to a change of them told.
  final _here = <String>{};

  /// The notes deleted whose toast still shows, or sent whose message isn't
  /// taken yet, by id. The server forgets each once its toast goes, and its
  /// message, if it has one, is taken.
  final _deleted = <String>{};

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

  /// The moves and deletes these notes made that haven't answered, each note's
  /// last, by its id: the ones the notes keep for, and leave to them. They run
  /// in each note's order ([noteWritesProvider]).
  final _writes = <String, Future<void>>{};

  /// The notes moved or deleted while the notes were being read, by id: that
  /// read's answer for them is their own to give.
  final _writtenWhileReading = <String>{};

  /// The notes a move took out whose move hasn't answered, by id (S501).
  final _moving = <String>{};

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

  /// Whether a read's notes are being told, one after another.
  var _telling = false;

  /// What keeps the notes while one of them waits on its toast, or is on its
  /// way out, so that leaving Notes loses nothing.
  KeepAliveLink? _kept;

  /// What keeps the notes, once nobody watches them, until they've left the one
  /// open ([_gone]).
  KeepAliveLink? _leaves;

  NoteSync get _sync => ref.read(noteSyncProvider.notifier);

  @override
  Notes build() {
    _backend = ref.watch(backendProvider);
    _leaves = ref.keepAlive();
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
          if (!ref.mounted) return;
          _leaves ??= ref.keepAlive();
          if (_wasRead) unawaited(_read());
        }),
      )
      ..onDispose(closing.dispose)
      ..listen(noteSyncProvider, _told)
      ..listen(composerDraftsProvider, (_, _) => _show())
      ..listen(composerImagesProvider, (_, _) => _show());
    unawaited(_read());
    // A read the connection took with it goes again once the server is back,
    // as what it was told of may have changed a note shown here.
    final gaps = _backend.reach.gaps;
    void isBack() {
      if (_failure != null) unawaited(_read());
    }

    gaps.addListener(isBack);
    ref.onDispose(() => gaps.removeListener(isBack));
    // A note changed or moved on any device tells its projects when that was,
    // and their counts (S501, A608): as this one's time changes, or its count
    // comes to differ from the notes known here, they're read again. So what
    // another device writes in a note shows here before you write after it, a
    // note moved here shows, and one moved away goes, whatever else changed its
    // count meanwhile. A change made here is read again too: another device's,
    // told with it, would be missed else.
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
            now.notes != _here.length) {
          unawaited(_read());
        }
      },
    );
    return const Notes();
  }

  /// The server told of a note, its own read's or the answer to a change: one
  /// it has here now is this project's, and one it has elsewhere no more. The
  /// one open that went goes on as the new one that what you wrote in it is in
  /// (A635).
  void _told(NotesHere? before, NotesHere now) {
    if (now.goesOn[_open] case final next?) {
      if (_added == _open) _added = null;
      _open = next;
    }
    bool has(NotesHere? notes, String id) =>
        notes?.told[id]?.project == project;
    _here.removeWhere((id) => !has(now, id));
    for (final id in now.told.keys) {
      if (has(now, id) && !has(before, id)) _here.add(id);
    }
    _show();
  }

  /// Reads the project's notes again, after a read that failed.
  void reread() {
    _wasRead = false;
    _failure = null;
    _show();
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

  /// Reads the project's notes, each of which its boxes take as they do any
  /// draft ([NoteSync.tell]). One the server held as this read began, and no
  /// longer holds, went, moved or deleted on another device (S501), and goes
  /// here too. One moved or deleted here while it's read takes nothing of it:
  /// that call's answer sets it, so a read begun before it never lands over it
  /// (S501).
  Future<void> _readOnce() async {
    bool settled(String id) => _sync.settled(id) && !_writes.containsKey(id);
    final before = {..._here.where(settled)};
    final queued = {..._writes.keys};
    _writtenWhileReading.clear();
    final List<Note> read;
    try {
      read = await _backend.notes(project);
    } catch (error, stack) {
      // With no connection, they're read again once it's back.
      if (!_backend.reach.value.lost) {
        reportError(error, stack, 'while reading notes');
      }
      if (!ref.mounted) return;
      _wasRead = true;
      _failure = error;
      _show();
      return;
    }
    if (!ref.mounted) return;
    _failure = null;
    for (final id in before) {
      if (settled(id) &&
          _here.contains(id) &&
          !read.any((note) => note.id == id)) {
        if (_open == id) _open = null;
        _sync.went(id);
      }
    }
    queued
      ..addAll(_writtenWhileReading)
      ..addAll(_writes.keys);
    // They show at once, as one read.
    _telling = true;
    try {
      for (final note in read) {
        if (queued.contains(note.id)) continue;
        _sync.tell(note);
        final told = ref.read(noteSyncProvider).told[note.id];
        if (told?.project == project) _here.add(note.id);
      }
    } finally {
      _telling = false;
    }
    _wasRead = true;
    ref
        .read(keptSendsProvider)
        .issuesIn(project, (id) => read.any((note) => note.id == id))
        .forEach(ref.read(issueEditsProvider).went);
    _show();
  }

  /// Adds a new note at the top, open, its title taking the focus, and
  /// returns its id. It is saved once you write in it; left empty, it goes
  /// away.
  String add() {
    _leave();
    final note = Note.newOn(project);
    _open = note.id;
    _added = note.id;
    _sync.begins(note);
    return note.id;
  }

  /// Keeps a note of [title] and [text], written elsewhere, with the
  /// [images] its tokens name and what you picked in it, as the note dialog
  /// keeps one (design page 20, v2): its own boxes hold it from then on, and
  /// save it at once, which empties the [box] it was written in (A533). It's at
  /// the top until the server dates it, and opened nothing. Returns its id.
  String keep({
    required String title,
    required String text,
    List<YourImage> images = const [],
    KeptBox? box,
  }) => _sync.writes(
    project,
    title: title,
    text: text,
    images: images,
    from: box?.place,
  );

  /// Opens the note [id], leaving the one open.
  void open(String id) {
    if (_open == id) return;
    _leave();
    _open = id;
    _show();
  }

  /// Leaves the note [id], if it is the one open: it is saved now if you
  /// wrote in it, or goes away if it's empty, and it takes its place by its
  /// last update. Its text loses the blank lines and spaces at its start
  /// and end, as it is saved ([NoteSync.trims]). One the server keeps that you
  /// emptied goes as a delete does, its toast's Undo bringing it back as the
  /// server last kept it.
  void leave(String id) {
    if (_open != id) return;
    _leave();
    _show();
  }

  void _leave() {
    final id = _open;
    if (id == null) return;
    _open = null;
    if (_added == id) _added = null;
    final note = _noteOf(id);
    if (note == null) return;
    if (note.isEmpty) {
      _takeOut(id, back: ref.read(noteSyncProvider).told[id]);
      return;
    }
    _sync
      ..trims(id)
      ..goesNow(id);
  }

  /// Writes [title] as the note [id]'s, saved a moment after you stop, as its
  /// text's own box does what you write there ([NoteWordsBox]).
  void writeTitle(String id, String title) => ref
      .read(composerDraftsProvider.notifier)
      .write(NoteTitleBox(project, id), title);

  /// Deletes the note [id] at once, and shows the toast whose Undo brings
  /// it back whole, as it stood (L133). The server forgets it once the toast
  /// goes, after any change of it under way has landed. An empty one the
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
    if (!note.images.any(_isToRead)) {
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
          reportError(error, stack, 'while reading a note\'s image');
          _keep();
        },
      ),
    );
  }

  /// Whether [image] goes to an agent only with its bytes: one the server
  /// keeps by an id that doesn't say what it holds, as each from before A585.
  static bool _goesWhole(NoteImage image) => switch (image.id) {
    final id? => pictureKeyOf(id) == null,
    null => false,
  };

  /// The note [note]'s [image] as an agent gets it, read whole from the
  /// server where it [_goesWhole] and this device hasn't its bytes.
  Future<NoteImage> _asSent(String note, NoteImage image) async =>
      switch (image.id) {
        final id? when _isToRead(image) => NoteImage.kept(
          id,
          image: YourImage(
            name: imageNameOf(id),
            bytes: (await _backend.readPicture(id, InNote(note))).bytes,
          ),
          placement: image.placement,
        ),
        _ => image,
      };

  static bool _isToRead(NoteImage image) =>
      _goesWhole(image) && !(image.image?.read ?? false);

  /// Sends [note], its images' bytes read, as [sendTo] says.
  void _send(Note note, {required ChatId chat, required String name}) {
    final id = note.id;
    final images = [
      for (final image in note.images)
        if (image.image case final own?)
          (_goesWhole(image) ? own.withId(null) : own).placedAs(null),
    ];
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
          reportError(error, stack, 'while sending a note');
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
  /// issue, with Open; there's no Undo. One with a picture stays, as the
  /// server tells it, with the issue's page after its words (A618). One
  /// refused is [Refused], the note
  /// as it was. One whose answer is lost throws too, since what posts on
  /// GitHub never goes again by itself (A509): this device keeps it from your
  /// Post until it's answered ([KeepsSends.issuesOf]), so that your next one of
  /// the same words goes under the same id, over a restart too, by which the
  /// server makes one issue (A640). Other words are another issue.
  Future<void> post(
    String id, {
    required String title,
    required String body,
  }) async {
    final note = _noteOf(id);
    if (note == null) return;
    final keeps = ref.read(keptSendsProvider);
    final to = ToNewIssue(
      project,
      id,
      title: title,
      noted: ToNewIssue.notedOf(title: note.title, text: note.text),
      holdsPictures: note.images.isNotEmpty,
    );
    // Under the id it went under, while the server holds that one.
    final now = ref.read(clockProvider).now();
    bool same(KeptSend send) => switch (send.to) {
      ToNewIssue(project: final its, title: final called) =>
        its == project &&
            called == title &&
            send.words == body &&
            now.difference(send.at) < KeptSend.lasts,
      _ => false,
    };
    final before = keeps.issuesOf(id).where(same).lastOrNull;
    final send =
        before?.standingNotSent(notSent: false) ?? keeps.made(to, words: body);
    keeps.keep(send);
    // Kept through these notes, should they be put away meanwhile.
    final edits = ref.read(issueEditsProvider);
    final edited = ref.read(issueEditProvider(id));
    final issue = (await keeps.until(
      send,
      (_) => to.go(_backend, send, null),
      stays: true,
    ))!.made;
    for (final KeptSend(:sendId) in keeps.issuesOf(id)) {
      keeps.letGo(sendId);
    }
    edits.went(id, as: issue.noteStays ? edited : null);
    if (!ref.mounted) return;
    if (!issue.noteStays) {
      _close(id);
      unawaited(_sync.letsGo(id));
    }
    ref.read(noteToastProvider.notifier).posted(project, id, issue, title);
  }

  /// Moves the note [id] to project [to] (S501), in its writes' queue: what
  /// you wrote in it not yet saved is saved first, after the saves under
  /// way, and it moves once they all landed ([NoteSync.moves]). It leaves these
  /// notes at once, as you pick it, so nothing more is written in it here, and
  /// shows in [to]'s, which are read again as the server tells it moved. When a
  /// save before it fails, which is reported, it doesn't move, and neither does
  /// it when the server refuses the move, which is reported: it comes back
  /// where it was, with what you wrote. One the server doesn't have yet starts
  /// in [to]. A picture on its way goes with its note, wherever that is.
  void moveTo(String id, ProjectId to) {
    final note = _noteOf(id);
    if (note == null || to == project) return;
    // One never saved, left empty, is nowhere to move from.
    if (note.isEmpty && !ref.read(noteSyncProvider).told.containsKey(id)) {
      return;
    }
    _close(id);
    _sync
      ..trims(id)
      ..goesNow(id);
    _moving.add(id);
    _show();
    _write(id, () async {
      try {
        await _sync.moves(id, to);
      } finally {
        _moving.remove(id);
        if (ref.mounted) _show();
      }
    }, 'while moving a note');
  }

  /// The note [id] is no more the one open.
  void _close(String id) {
    if (_open == id) _open = null;
    if (_added == id) _added = null;
  }

  /// Takes the note [id] out of the notes, and, when there is something to
  /// bring [back], keeps it until its toast goes, the toast showing, which
  /// names the chat it was [sentTo], if it was; the server forgets one it
  /// kept then.
  void _takeOut(String id, {required Note? back, String? sentTo}) {
    _close(id);
    if (back == null || back.isEmpty) {
      _forget(id);
    } else {
      _deleted.add(id);
      _sync.takesOut(id);
      _show();
      ref
          .read(noteToastProvider.notifier)
          .show(project, id, lineOf: back, sentTo: sentTo);
    }
    _keep();
  }

  /// Brings back the note [id] deleted, whole, while its toast shows: at
  /// its place by its last update, what it had still to save going a moment
  /// after.
  void undoDelete(String id) {
    if (!_deleted.remove(id)) return;
    _sending.remove(id);
    _goneWhileSending.remove(id);
    ref.read(noteToastProvider.notifier).hide(id);
    _sync.comesBack(id);
    _show();
    _keep();
  }

  /// The toast of the note [id] deleted went: the server forgets it, once
  /// its message is taken if it is on its way to an agent.
  void forgetDeleted(String id) {
    if (_sending.containsKey(id)) {
      if (_deleted.contains(id)) _goneWhileSending.add(id);
      return;
    }
    if (!_deleted.remove(id)) return;
    _forget(id);
    _keep();
  }

  /// The server forgets the note [id], if it has it, once any change of it
  /// under way has landed. One it doesn't forget, as with no connection, is
  /// here again as it has it, once the project's notes are read.
  void _forget(String id) {
    final known = ref.read(noteSyncProvider).told.containsKey(id);
    final going = _sync.isGoing(id);
    final ends = _sync.letsGo(id);
    if (!known && !going) return;
    var stays = false;
    _write(id, () async {
      if (!await ends) return;
      try {
        await _backend.deleteNote(id);
        if (ref.mounted) ref.read(issueEditsProvider).went(id);
      } catch (_) {
        stays = true;
        if (ref.mounted) _sync.stays(id);
        rethrow;
      }
    }, 'while deleting a note');
    // Once its delete ended, as a read takes nothing of a note with a write
    // on its way.
    unawaited(
      _writes[id]!.whenComplete(() {
        if (stays && ref.mounted) unawaited(_read());
      }),
    );
  }

  /// Sends the deletes that wait on their toast, the toast going with them,
  /// and returns once they land.
  Future<void> _forgetDeleted() {
    final ids = [..._deleted];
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
      reportError(error, stack, doing);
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

  /// As Notes goes, leaves the note open, and what you wrote in each goes now.
  void _gone() {
    if (!ref.mounted) return;
    _leave();
    for (final note in _notes) {
      _sync.goesNow(note.id);
    }
    _show();
    _leaves?.close();
    _leaves = null;
  }

  /// Keeps the notes while one of them is on its way out, or a deleted one
  /// waits on its toast, or a sent one on its images or its message's answer,
  /// and lets them go with Notes once none is.
  void _keep() {
    if (!ref.mounted) return;
    if (_writes.isNotEmpty ||
        _deleted.isNotEmpty ||
        _sending.isNotEmpty ||
        _reading.isNotEmpty) {
      _kept ??= ref.keepAlive();
    } else {
      _kept?.close();
      _kept = null;
    }
  }

  Note? _noteOf(String id) => _notes.where((note) => note.id == id).firstOrNull;

  /// Shows the notes as they are now, the last updated first, a new one before
  /// them, and the open one where it was.
  void _show() {
    if (_telling) return;
    final sync = _sync;
    final notes = [
      // The newest first.
      for (final MapEntry(key: id, value: note) in [
        ...ref.read(noteSyncProvider).begun.entries,
      ].reversed)
        if (note.project == project && !_isOut(id)) ?sync.drawn(id),
      for (final id in _here)
        if (!_isOut(id)) ?sync.drawn(id),
    ];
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
    if (_isShown(sorted)) return;
    _notes = List.unmodifiable(sorted);
    state = Notes(
      notes: _notes,
      read: _wasRead,
      failure: _failure,
      open: open,
      added: _added,
    );
  }

  /// Whether the note [id] is out of the list, its toast showing or its move
  /// under way.
  bool _isOut(String id) => _deleted.contains(id) || _moving.contains(id);

  /// Whether [state] shows [notes], and all else, as they are: any box of yours
  /// may have changed, not only a note's.
  bool _isShown(List<Note> notes) =>
      state.read == _wasRead &&
      identical(state.failure, _failure) &&
      state.open == _open &&
      state.added == _added &&
      state.notes.length == notes.length &&
      notes.indexed.every((each) => identical(each.$2, state.notes[each.$1]));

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
/// ([first]; A429); and so does what you deleted unposted (A398; A670), with
/// what it says and what brings it back, and no project, as its Undo names it
/// all, and what you deleted it [within], as an issue's Glance, which a click
/// on the toast leaves open. It has Undo while it [undoes], and a posted one's
/// Open in its place.
typedef NoteToastShown = ({
  ProjectId? project,
  String note,
  String line,
  String? sentTo,
  PostedIssue? posted,
  PageId? review,
  int? issue,
  bool undoes,
  FirstNoteSent? first,
  ({String dropped, String said, List<Object> within})? unposted,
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
                reportError(error, stack, 'while giving a review back'),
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

  /// Deletes what you haven't posted by [drop], wherever you delete it (A670):
  /// a PR's or an issue's row under Unposted (design page 122; A398), or your
  /// reply to an issue; one draft in a review goes by its page's act
  /// (`PageActions.discardDraft`). Once the server took it, its toast says so
  /// ([unpostedDeleted]). One the server refuses says why in the menu's toast.
  Future<void> deleteUnposted(
    Future<String?> Function(Backend backend) drop, {
    required String said,
    required String line,
    List<Object> within = const [],
  }) async {
    final String? dropped;
    try {
      dropped = await drop(ref.read(backendProvider));
    } on Object catch (error, stack) {
      return _refusedUnposted(error, stack, "while deleting what isn't posted");
    }
    unpostedDeleted(dropped, said: said, line: line, within: within);
  }

  /// The server took what you hadn't posted, as [dropped]: the toast says
  /// [said], as `Reply deleted`, over [line]'s first line, with Undo, which
  /// brings back all of it ([undoUnposted]). A server older than the app gives
  /// none to undo it by, and no toast says it can be. What you deleted it
  /// [within], as `PopoversWithin.of` has it, stays open as you click the toast.
  void unpostedDeleted(
    String? dropped, {
    required String said,
    required String line,
    List<Object> within = const [],
  }) {
    if (dropped == null) return;
    final before = state;
    state = (
      project: null,
      note: '',
      line: _firstLineOf(line),
      sentTo: null,
      posted: null,
      review: null,
      issue: null,
      undoes: true,
      first: null,
      unposted: (dropped: dropped, said: said, within: within),
      shown: ++_shown,
    );
    _went(before, '');
  }

  /// Undo of a Delete of what you hadn't posted, [dropped]: it's back where
  /// it stood (S709), once the server is in reach (A670), which brings it back
  /// once, however often it's asked. One the server refuses says why in the
  /// menu's toast.
  void undoUnposted(String dropped) {
    if (state?.unposted?.dropped != dropped) return;
    state = null;
    final backend = ref.read(backendProvider);
    unawaited(
      sendOnce(
        backend.reach,
        () => backend.restoreUnposted(dropped),
      ).catchError(
        (Object error, StackTrace stack) => _refusedUnposted(
          error,
          stack,
          "while bringing back what isn't posted",
        ),
      ),
    );
  }

  void _refusedUnposted(Object error, StackTrace stack, String doing) {
    if (error case Refused(:final reason)) {
      ref.read(menuToastProvider.notifier).show(reason);
    }
    reportError(error, stack, doing);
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
            reportError(error, stack, 'while taking an issue back'),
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
    if (before != null && before.note != note) _forget(before);
  }

  /// The toast of the note [note] went, its time up: the server forgets it.
  void gone(String note) {
    final shown = state;
    if (shown == null || shown.note != note) return;
    state = null;
    _forget(shown);
  }

  /// Has the server forget the note [shown] is of: a review's toast, an
  /// issue's and what you hadn't posted's have none.
  void _forget(NoteToastShown shown) {
    final project = shown.project;
    if (project == null || shown.review != null || shown.issue != null) return;
    ref.read(notesProvider(project).notifier).forgetDeleted(shown.note);
  }

  /// Undo brings the note [note] back.
  void undo(String note) {
    final shown = state;
    final project = shown?.project;
    if (shown == null || project == null || shown.note != note) return;
    ref.read(notesProvider(project).notifier).undoDelete(note);
  }

  /// Takes the toast of the note [note] down, if it shows.
  void hide(String note) {
    if (state?.note == note) state = null;
  }

  /// [note]'s title, or its words' first line when it has none.
  static String _lineOf(Note note) {
    final title = note.title.trim();
    return title.isNotEmpty ? title : _firstLineOf(note.lineText);
  }

  /// [words]' first line that says anything.
  static String _firstLineOf(String words) => words
      .split('\n')
      .map((line) => line.trim())
      .firstWhere((line) => line.isNotEmpty, orElse: () => '');
}

/// [note]'s words as Copy puts them, and as it goes to an agent (L153): its
/// title, then its text, a blank line between, each left out when empty.
String noteWordsOf(Note note) => [
  for (final part in [note.title, note.text])
    if (part.trim().isNotEmpty) part,
].join('\n\n');
