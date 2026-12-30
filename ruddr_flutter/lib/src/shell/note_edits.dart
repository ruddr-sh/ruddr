import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../backend/acts.dart' show Touch;
import '../backend/backend.dart' show Refused;
import '../model/chat.dart' show ChatId;
import '../model/decision.dart';
import '../model/page.dart';
import '../model/thread.dart' show YourImage;
import '../model/shortcuts.dart' show MessageChip, trimmedWithChips;
import 'box_lists.dart' show givenPicksProvider;
import 'composer.dart' show composerDraftsProvider, whyNotSent;
import 'composer_images.dart' show composerImagesProvider;
import 'decisions_state.dart'
    show decisionEditDraft, decisionEntrySent, editingOnDecision;
import 'draft_in_place.dart' show draftEditsProvider, editLeftIn;
import 'draft_sync.dart' show draftSyncProvider;
import 'kept_boxes.dart' show KeptBox;
import 'kept_sends.dart' show keptSendsProvider;
import 'mentions.dart' show mentionMarksProvider;
import 'image_marks.dart' show sentForm;
import 'pages_state.dart'
    show
        NoteToSend,
        QuestionToSend,
        ToSend,
        editingOnPage,
        pageEditDraft,
        pageEntrySent;
import 'send_to.dart';
import 'sent_once.dart'
    show Goings, goingProvider, sendsAgainProvider, unshownGoing;

// Your edits of what waits for Send notes (S136; decisions.md, *A note that
// waits can be edited*), a page's and its questions' alike.

/// A note of yours that waits for Send notes, or a write in one, as an edit
/// of it goes.
@immutable
sealed class WaitingNote {
  const WaitingNote({
    required this.chat,
    required this.words,
    required this.hasImages,
  });

  /// The chat whose agent it goes to; null for a review's that no chat holds.
  final ChatId? chat;

  /// Its words, and whether it carries images, as it waits.
  final String words;
  final bool hasImages;

  /// The box it's edited in.
  KeptBox get box;

  SendTo get _to;

  /// Its thread as [kept], an edit of it, makes it.
  Touch<Object> _editedBy(KeptSend kept);

  /// [kept], an edit of it, on its way in [goings] until its thread holds what
  /// it made, an answer lost on the way sent again under its id (A347).
  Future<void> _goes(
    Goings goings,
    KeptSend kept,
    FutureOr<List<MessageChip>>? picks,
  );
}

/// [entry], a note or a write of yours on [page].
final class WaitingOnPage extends WaitingNote {
  WaitingOnPage(this.page, PageEntry entry, {required super.chat})
    : note = entry.id!,
      super(words: entry.words ?? '', hasImages: entry.images.isNotEmpty);

  final PageId page;
  final String note;

  @override
  KeptBox get box => pageEditDraft(page, note);

  @override
  ToPageNote get _to => ToPageNote(page, note, PageWords.edit);

  @override
  Touch<Object> _editedBy(KeptSend kept) => editingOnPage(page, note, kept);

  @override
  Future<void> _goes(
    Goings goings,
    KeptSend kept,
    FutureOr<List<MessageChip>>? picks,
  ) => goings.goOn<PageEntry>(
    unshownGoing(box),
    kept,
    _to,
    from: box,
    picks: picks,
    landed: (sendId, {made}) => pageEntrySent(page, sendId, made: made),
  );
}

/// [entry], a note of yours on [decision].
final class WaitingOnDecision extends WaitingNote {
  WaitingOnDecision(this.decision, DecisionEntry entry, {required super.chat})
    : note = entry.id!,
      super(words: entry.text ?? '', hasImages: entry.images.isNotEmpty);

  final DecisionId decision;
  final String note;

  @override
  KeptBox get box => decisionEditDraft(decision, note);

  @override
  ToDecisionEdit get _to => ToDecisionEdit(decision, note);

  @override
  Touch<Object> _editedBy(KeptSend kept) =>
      editingOnDecision(decision, note, kept);

  @override
  Future<void> _goes(
    Goings goings,
    KeptSend kept,
    FutureOr<List<MessageChip>>? picks,
  ) => goings.goOn<DecisionEntry>(
    unshownGoing(box),
    kept,
    _to,
    from: box,
    picks: picks,
    landed: (sendId, {made}) => decisionEntrySent(decision, sendId, made: made),
  );
}

/// [each], which waits to be sent on [page], as an edit of it goes; null for
/// one that can't be edited: an answer, or a note that went to an agent which
/// was never given it.
WaitingNote? waitingNoteOf(AgentPage page, ToSend each) => switch (each) {
  NoteToSend(:final entry)
      when entry.id != null && page.takesEdits(entryNumberOf(entry.id)) =>
    WaitingOnPage(page.id, entry, chat: page.chat),
  QuestionToSend(:final question, :final entry)
      when entry.id != null && entry.kind == DecisionEntryKind.note =>
    WaitingOnDecision(question.id, entry, chat: question.chat),
  _ => null,
};

/// What a note that waits is being edited to: its words as they'd go, with
/// their pictures' tokens, those pictures, and its picks.
typedef OpenEdit = ({
  String text,
  List<YourImage> images,
  List<MessageChip> chips,
});

/// What [note]'s box holds of it, on any of your devices, which goes in its
/// place when it does ([NoteEdits.keepOpen]), as [read] finds it; null for the
/// words it has already, or none, which leave it as it was, and for an edit
/// you left, which waits for its next Edit (A702).
OpenEdit? openEditOf(
  T Function<T>(ProviderListenable<T> provider) read,
  WaitingNote note,
) {
  final box = note.box;
  if (read(editLeftIn(box))) return null;
  final sent = sentForm(
    read(composerDraftsProvider.select((words) => words[box])) ?? '',
    read(composerImagesProvider.select((images) => images[box])) ?? const [],
  );
  final (:text, :chips) = trimmedWithChips(
    sent.text,
    read(mentionMarksProvider).chipsIn(sent.text),
  );
  return sent.images.isEmpty &&
          (text.isEmpty || text == note.words && !note.hasImages)
      ? null
      : (text: text, images: sent.images, chips: chips);
}

/// What was open of your edits as their notes go ([NoteEdits.keepOpen]): the
/// threads as they make them, and once the server has them all, null for none.
typedef OpenEdits = ({List<Touch<Object>> touches, Future<void>? kept});

/// The one way an edit of a note that waits is kept: by its box's Enter, and
/// by what sends the note while the box is open on it.
final noteEditsProvider = Provider<NoteEdits>(NoteEdits.new);

class NoteEdits {
  NoteEdits(this._ref);

  final Ref _ref;

  /// The last edit on its way from each box.
  final _going = <KeptBox, Future<void>>{};

  /// Keeps [words], with [images] and [chips], as [note]'s, from its box,
  /// which emptied as they went.
  Future<void> keep(
    WaitingNote note,
    String words,
    List<YourImage> images,
    List<MessageChip> chips,
  ) => _goes(
    note,
    _ref
        .read(keptSendsProvider)
        .made(
          note._to,
          from: note.box,
          words: words,
          images: images,
          chips: chips,
        ),
  );

  Future<void> _goes(
    WaitingNote note,
    KeptSend kept, {
    FutureOr<List<MessageChip>>? picks,
  }) {
    final sent = note._goes(_ref.read(goingProvider.notifier), kept, picks);
    late final Future<void> going;
    going = sent.whenComplete(() {
      if (identical(_going[note.box], going)) _going.remove(note.box);
    });
    return _going[note.box] = going;
  }

  /// Keeps what each of [notes] is being edited to, as they're about to go, so
  /// that their agent gets your words as you've just edited them: what its box
  /// holds, on any of your devices, but for an edit you left (A702), and an
  /// edit still on its way. One the server doesn't keep is back in its box,
  /// with why, and `kept` fails with it, as [Refused], once each has its
  /// answer.
  OpenEdits keepOpen(Iterable<WaitingNote> notes) {
    final touches = <Touch<Object>>[];
    final going = <Future<void>>[];
    for (final note in notes) {
      if (_going[note.box] case final before?) going.add(_answered(before));
      if (!_ref.read(draftSyncProvider).holds(note.box).holds ||
          _ref.read(draftEditsProvider.notifier).left(note.box)) {
        continue;
      }
      if (_take(note) case (:final touch, :final kept)) {
        // A server that may take one twice tells none by its id.
        if (_ref.read(sendsAgainProvider)) touches.add(touch);
        going.add(kept);
      }
    }
    if (going.isEmpty) return (touches: touches, kept: null);
    final kept = Future.wait(going);
    // What sends the notes hears it, once its turn comes.
    kept.ignore();
    return (touches: touches, kept: kept);
  }

  /// Takes what [note]'s box holds, on its way as its edit ([openEditOf]), null
  /// for none.
  ({Touch<Object> touch, Future<void> kept})? _take(WaitingNote note) {
    final box = note.box;
    final drafts = _ref.read(composerDraftsProvider.notifier);
    final edits = _ref.read(draftEditsProvider.notifier);
    final open = openEditOf(_ref.read, note);
    _ref.read(composerImagesProvider.notifier).take(box, drafts.wordsIn(box));
    if (open == null) {
      drafts.sent(box);
      edits.saved(box);
      return null;
    }
    final (:text, :images, :chips) = open;
    final picks = switch (note.chat) {
      final chat? => _ref.read(givenPicksProvider).takenIn(chat, chips),
      null => chips,
    };
    final edit = _ref
        .read(keptSendsProvider)
        .made(
          note._to,
          from: box,
          words: text,
          images: images,
          chips: picks is List<MessageChip> ? picks : chips,
        );
    drafts.sent(box);
    final begun = edits.saved(box);
    Future<void> goes() async {
      try {
        await _goes(note, edit, picks: picks);
      } catch (error) {
        if (_ref.mounted) {
          drafts.restore(box, text, images: images, why: whyNotSent(error));
          edits.again(box, begun);
        }
        rethrow;
      }
    }

    return (touch: note._editedBy(edit), kept: _answered(goes()));
  }

  /// [edit]'s answer, any failure of it as the reason it wasn't kept.
  static Future<void> _answered(Future<void> edit) async {
    try {
      await edit;
    } catch (error) {
      throw error is Refused ? error : Refused(whyNotSent(error));
    }
  }
}
