import 'package:flutter/foundation.dart';
import 'package:ruddr_client/waits_for_post.dart' show joinedWords;

import '../backend/backend.dart';
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/decision.dart';
import '../model/files.dart' show FilesNoted;
import '../model/goals.dart';
import '../model/page.dart';
import '../model/project.dart' show PostedIssue, ProjectId;
import '../model/pull_request.dart' show issueNotePath;
import '../model/quoted_words.dart';
import '../model/review_github.dart' show ReviewGitHubThread;
import '../model/shortcuts.dart';
import '../model/state.dart';
import '../model/thread.dart';
import 'draft_sync.dart' show BoxSends;
import 'image_marks.dart' show KeptPicture, keptOf;
import 'kept_box_draft.dart' show KeptWhy, placeFromJson, placeToJson;
import 'kept_words.dart';

// Every send of yours, as this device can keep it while it waits for the
// server ([KeptSend]; A515, A517): what it carries, and where it goes, which
// makes its call the same the first time and after a restart of the app.

/// Where a send of yours goes, and what draws it there on its way.
@immutable
sealed class SendTo {
  const SendTo();

  /// What it goes to, a chat, a decision or a page: those to one go in the
  /// order you sent them, one that waits holding those after it, and hold
  /// none to another (A517).
  Object get place;

  /// Whether it goes by itself where the server couldn't be reached as you
  /// pressed, or its answer was lost, a restart of the app later too (A517).
  /// What GitHub gets at once never does: it's public, and you pressed it for
  /// that moment, so it waits for your next press.
  bool get goesByItself => true;

  Map<String, Object?> _toJson();

  /// What [json] says; null for a kind this build doesn't know, from a
  /// later one.
  static SendTo? _of(Map<String, Object?> json) =>
      _message(json) ??
      ToDecision._of(json) ??
      ToPage._of(json) ??
      ToChatOnce._of(json) ??
      ToFileLines._of(json) ??
      ToIssue._of(json) ??
      ToIssueReply._of(json) ??
      ToNewIssue._of(json) ??
      ToPress._of(json) ??
      ToNote._of(json) ??
      ToNewChat._of(json) ??
      ToStartingChat._of(json);

  static SendTo? _message(Map<String, Object?> json) => switch (json) {
    {'kind': 'message', 'chat': final int chat, 'shown': final String shown} =>
      ToChat(
        ChatId(chat),
        thread: switch (json['thread']) {
          final int thread => ChatThreadId(thread),
          _ => null,
        },
        shown: shown,
        goal: switch (json['goal']) {
          {'loop': final bool loop} && final Map<String, Object?> goal =>
            GoalLine(
              step: GoalStep.started,
              loop: loop,
              everySeconds: goal['every'] as int?,
            ),
          _ => null,
        },
        keepsDraft: json['keepsDraft'] == true,
      ),
    _ => null,
  };
}

/// A message to [chat], or a reply in its [thread].
final class ToChat extends SendTo {
  const ToChat(
    this.chat, {
    this.thread,
    required this.shown,
    this.goal,
    this.keepsDraft = false,
  });

  final ChatId chat;
  final ChatThreadId? thread;

  /// Its words as its agent gets them, which its bubble shows.
  final String shown;

  /// The goal or the loop it sets, if one.
  final GoalLine? goal;

  /// Whether it goes leaving its chat's draft as it is ([Sending]).
  final bool keepsDraft;

  /// The place of the box it's written in.
  DraftPlace get _box => switch (thread) {
    final thread? => DraftPlace(DraftPlaceKind.thread, thread.value),
    null => DraftPlace.chat(chat, ''),
  };

  @override
  Object get place => ('chat', chat);

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'message',
    'chat': chat.value,
    'thread': ?thread?.value,
    'shown': shown,
    if (goal case final goal?)
      'goal': {'loop': goal.loop, 'every': ?goal.everySeconds},
    if (keepsDraft) 'keepsDraft': true,
  };
}

/// One the server takes by one call, which makes a [T]: the first time, and
/// again after an answer lost or a restart of the app (A517).
sealed class SendCall<T> extends SendTo {
  const SendCall();

  /// Gives [send], whose [KeptSend.to] it is, to the server, which empties
  /// [box], the one it was written in, as it takes it; none where that may
  /// hold later words of yours ([BoxSends]).
  Future<T> go(Backend backend, KeptSend send, DraftPlace? box);
}

/// A picture of the project's note [note], put in it or taken out, which is its
/// [placement] there (A608): each goes by itself, in the order you did them,
/// and touches no word.
sealed class ToNote extends SendTo {
  const ToNote(this.note, this.placement);

  final String note;
  final String placement;

  @override
  Object get place => ('note', note);

  static ToNote? _of(Map<String, Object?> json) => switch (json) {
    {
      'kind': 'notePicture',
      'note': final String note,
      'placement': final String placement,
      'project': final int project,
    } =>
      ToNotePicture(
        note,
        placement,
        project: ProjectId(project),
        from: placeFromJson(json['from']),
      ),
    {
      'kind': 'noteTake',
      'note': final String note,
      'placement': final String placement,
    } =>
      ToNoteTake(note, placement),
    _ => null,
  };
}

/// The picture a send carries, put in [note] after the send's words, those that
/// stood before it.
final class ToNotePicture extends ToNote {
  const ToNotePicture(
    super.note,
    super.placement, {
    required this.project,
    this.from,
  });

  /// Where a note the server doesn't have yet starts.
  final ProjectId project;

  /// The box the note was written in, where the note dialog kept it, which
  /// empties as the server takes the note.
  final DraftPlace? from;

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'notePicture',
    'note': note,
    'placement': placement,
    'project': project.value,
    if (from case final from?) 'from': placeToJson(from),
  };
}

/// The picture taken out.
final class ToNoteTake extends ToNote {
  const ToNoteTake(super.note, super.placement);

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'noteTake',
    'note': note,
    'placement': placement,
  };
}

/// Your words, or your answer, to decision [id] at [version].
sealed class ToDecision extends SendCall<DecisionEntry> {
  const ToDecision(this.id);

  final DecisionId id;

  @override
  Object get place => ('decision', id);

  static ToDecision? _of(Map<String, Object?> json) => switch (json) {
    {
      'kind': 'answer',
      'decision': final int id,
      'chat': final int chat,
      'version': final int version,
      'options': final List<Object?> options,
    } =>
      ToAnswer(
        DecisionId(id),
        chat: ChatId(chat),
        version: version,
        options: [
          for (final option in options)
            if (option case {
              'id': final String id,
              'title': final String title,
            })
              TitledOption(id, title),
        ],
        withNotes: json['withNotes'] == true,
      ),
    {
      'kind': 'decisionNote',
      'decision': final int id,
      'chat': final int chat,
      'version': final int version,
      'pin': final String pin,
    } =>
      ToDecisionNote(
        DecisionId(id),
        chat: ChatId(chat),
        version: version,
        pin: pin,
      ),
    {
      'kind': 'decisionEdit',
      'decision': final int id,
      'note': final String note,
    } =>
      ToDecisionEdit(DecisionId(id), note),
    _ => null,
  };
}

/// Your answer to decision [id], its words your note with it: the [options]
/// you picked, or none for a check's Done or Approve; one [withNotes] waits
/// for its page's Send notes.
final class ToAnswer extends ToDecision {
  const ToAnswer(
    super.id, {
    required this.chat,
    required this.version,
    required this.options,
    required this.withNotes,
  });

  /// The decision's chat, whose agent takes what you picked in your words.
  final ChatId chat;
  final int version;
  final List<TitledOption> options;
  final bool withNotes;

  @override
  Future<DecisionEntry> go(Backend backend, KeptSend send, DraftPlace? box) =>
      backend.answerDecision(
        id,
        version: version,
        options: [for (final option in options) option.id],
        note: send.words.isEmpty ? null : send.words,
        images: send.images,
        chips: send.chips,
        withNotes: withNotes,
        sendId: send.sendId,
        box: box,
      );

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'answer',
    'decision': id.value,
    'chat': chat.value,
    'version': version,
    'options': [
      for (final option in options) {'id': option.id, 'title': option.title},
    ],
    if (withNotes) 'withNotes': true,
  };
}

/// Your note on decision [id], pinned to [pin] of its [version].
final class ToDecisionNote extends ToDecision {
  const ToDecisionNote(
    super.id, {
    required this.chat,
    required this.version,
    required this.pin,
  });

  /// The decision's chat, whose agent takes what you picked in your words.
  final ChatId chat;
  final int version;
  final String pin;

  @override
  Future<DecisionEntry> go(Backend backend, KeptSend send, DraftPlace? box) =>
      backend.noteDecision(
        id,
        version: version,
        pin: pin,
        text: send.words,
        images: send.images,
        chips: send.chips,
        sendId: send.sendId,
        box: box,
      );

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'decisionNote',
    'decision': id.value,
    'chat': chat.value,
    'version': version,
    'pin': pin,
  };
}

/// Your [note] on decision [id], edited as it waits.
final class ToDecisionEdit extends ToDecision {
  const ToDecisionEdit(super.id, this.note);

  final String note;

  @override
  Future<DecisionEntry> go(Backend backend, KeptSend send, DraftPlace? box) =>
      backend.editDecisionNote(
        id,
        note,
        send.words,
        images: send.images,
        chips: send.chips,
        sendId: send.sendId,
        box: box,
      );

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'decisionEdit',
    'decision': id.value,
    'note': note,
  };
}

/// What words of yours on a page do there.
enum PageWords {
  /// Reply in your note.
  reply,

  /// Edit your note, or your reply, as it waits.
  edit,

  /// Ask for a draft of a reply on GitHub in your note.
  askDraft,

  /// Edit that draft.
  editDraft,

  /// Your comment on GitHub on your note's lines, which waits for Post review,
  /// under a draft that stands there.
  comment,

  /// Resolve your note, with no words (S714).
  resolve,
}

/// Your words on [page]'s threads.
sealed class ToPage extends SendCall<PageEntry> {
  const ToPage(this.page);

  final PageId page;

  @override
  Object get place => ('page', page);

  static ToPage? _of(Map<String, Object?> json) => switch (json) {
    {
      'kind': 'pageNote',
      'page': final int page,
      'version': final int version,
      'path': final String path,
      'text': final String text,
      'address': final String address,
    } =>
      ToNewNote(
        PageId(page),
        version: version,
        path: path,
        text: text,
        address: address,
        quoted: QuotedWords.fromJson(json['quoted']),
        via: NewNoteVia.values.asNameMap()[json['via']] ?? NewNoteVia.note,
      ),
    {
      'kind': 'pageWords',
      'page': final int page,
      'note': final String note,
      'does': final String does,
    } =>
      switch (PageWords.values.asNameMap()[does]) {
        final does? => ToPageNote(
          PageId(page),
          note,
          does,
          gitHub: json['gitHub'] as int?,
          under: json['under'] as String?,
        ),
        null => null,
      },
    {
      'kind': 'onGitHub',
      'page': final int page,
      'thread': final int thread,
      'path': final String path,
      'does': final String does,
    } =>
      switch (OnGitHub.values.asNameMap()[does]) {
        final does? => ToGitHubThread(PageId(page), thread, does, path: path),
        null => null,
      },
    {'kind': 'askSummary', 'page': final int page} => ToReviewSummary(
      PageId(page),
    ),
    _ => null,
  };
}

/// Draft comment on your review of [page] (S258; A509): its agent drafts its
/// summary, asked with no words.
final class ToReviewSummary extends ToPage {
  const ToReviewSummary(super.page);

  @override
  Future<PageEntry> go(Backend backend, KeptSend send, DraftPlace? box) =>
      backend.askReviewSummary(page, '', sendId: send.sendId);

  @override
  Map<String, Object?> _toJson() => {'kind': 'askSummary', 'page': page.value};
}

/// Where a new note's card's words go, as its buttons say (review.md,
/// *Round 6*'s *A note's card*; S516).
enum NewNoteVia {
  /// Add note: a note for its agent, as each on a page is.
  note,

  /// Draft comment, asking it for your comment on GitHub.
  draft,

  /// Start a review or Add review comment, into your review.
  comment,

  /// Add single comment, on GitHub now, which never goes by itself.
  single,
}

/// A new note of yours on [page], on what [path] and [address] name of its
/// [version], reading [text], on the words [quoted] of it if you selected
/// some.
final class ToNewNote extends ToPage {
  const ToNewNote(
    super.page, {
    required this.version,
    required this.path,
    required this.text,
    required this.address,
    this.quoted,
    this.via = NewNoteVia.note,
  });

  final int version;
  final String path;
  final String text;
  final String address;
  final QuotedWords? quoted;
  final NewNoteVia via;

  @override
  bool get goesByItself => via != NewNoteVia.single;

  @override
  Future<PageEntry> go(Backend backend, KeptSend send, DraftPlace? box) =>
      switch (via) {
        NewNoteVia.note => backend.noteOnPage(
          page,
          version: version,
          path: path,
          text: text,
          address: address,
          words: send.words,
          images: send.images,
          chips: send.chips,
          quoted: quoted,
          sendId: send.sendId,
          box: box,
        ),
        NewNoteVia.draft => backend.draftOnLines(
          page,
          path,
          address,
          send.words,
          images: send.images,
          chips: send.chips,
          sendId: send.sendId,
          box: box,
        ),
        NewNoteVia.comment => backend.commentOnLines(
          page,
          path,
          address,
          send.words,
          sendId: send.sendId,
          box: box,
        ),
        NewNoteVia.single => backend.commentOnLinesNow(
          page,
          path,
          address,
          send.words,
          sendId: send.sendId,
          box: box,
        ),
      };

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'pageNote',
    'page': page.value,
    'version': version,
    'path': path,
    'text': text,
    'address': address,
    'quoted': ?quoted?.toJson(),
    if (via != NewNoteVia.note) 'via': via.name,
  };
}

/// Your words in [note] of [page], for what they [does]: one in [gitHub],
/// GitHub's thread on a review, if it is; and the draft you saw them go [under],
/// for a [PageWords.comment], null for none.
final class ToPageNote extends ToPage {
  const ToPageNote(super.page, this.note, this.does, {this.gitHub, this.under});

  final String note;
  final PageWords does;
  final int? gitHub;
  final String? under;

  @override
  Future<PageEntry> go(Backend backend, KeptSend send, DraftPlace? box) =>
      switch (does) {
        PageWords.reply => backend.writeInPageNote(
          page,
          note,
          send.words,
          images: send.images,
          chips: send.chips,
          sendId: send.sendId,
          box: box,
        ),
        PageWords.edit => backend.editPageNote(
          page,
          note,
          send.words,
          images: send.images,
          chips: send.chips,
          sendId: send.sendId,
          box: box,
        ),
        PageWords.askDraft => backend.askDraft(
          page,
          note,
          send.words,
          chips: send.chips,
          sendId: send.sendId,
          box: box,
        ),
        PageWords.editDraft => backend.editDraft(
          page,
          note,
          send.words,
          sendId: send.sendId,
          box: box,
        ),
        PageWords.comment => backend.editDraft(
          page,
          note,
          switch (under) {
            final under? => joinedWords(under, send.words),
            null => send.words,
          },
          adds: send.words,
          sendId: send.sendId,
          box: box,
        ),
        PageWords.resolve => backend.resolvePageNote(
          page,
          note,
          sendId: send.sendId,
        ),
      };

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'pageWords',
    'page': page.value,
    'note': note,
    'does': does.name,
    'gitHub': ?gitHub,
    'under': ?under,
  };
}

/// What words of yours in a thread of GitHub's do, where a review holds
/// none of yours in it yet.
enum OnGitHub {
  /// A note for the review's agent, which begins yours there.
  note,

  /// A draft of a reply asked of the agent.
  askDraft,

  /// Your comment, which waits for Post review.
  comment,

  /// Resolve it here, with no words, GitHub's as it is (S304, S714).
  resolve,
}

/// Your reply to [project]'s issue [number], or your comment in that pull
/// request's Conversation (A784), which waits for Post there. The
/// server may join it to that reply twice, so it goes once, and this device
/// keeps it for its words to be back in their box, should the app close on it
/// (A635).
final class ToIssueReply extends SendTo {
  const ToIssueReply(this.project, this.number, {this.onPull = false});

  final ProjectId project;
  final int number;

  /// Whether [number] is a pull request's.
  final bool onPull;

  @override
  Object get place => ('issue', project, number);

  @override
  bool get goesByItself => false;

  static ToIssueReply? _of(Map<String, Object?> json) => switch (json) {
    {
      'kind': 'issueReply',
      'project': final int project,
      'number': final int number,
    } =>
      ToIssueReply(ProjectId(project), number, onPull: json['onPull'] == true),
    _ => null,
  };

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'issueReply',
    'project': project.value,
    'number': number,
    if (onPull) 'onPull': true,
  };
}

/// What you press in a sheet with a box of its own, as an ask you give an
/// agent or an agent's answer you report (A646): [what] it does with your
/// words, and to whom, by which the same press again is known. It waits for
/// your next press rather than go by itself: until it's answered, what you
/// change there is another.
final class ToPress extends SendTo {
  const ToPress(this.what);

  final String what;

  @override
  Object get place => ('press', what);

  @override
  bool get goesByItself => false;

  static ToPress? _of(Map<String, Object?> json) => switch (json) {
    {'kind': 'press', 'what': final String what} => ToPress(what),
    _ => null,
  };

  @override
  Map<String, Object?> _toJson() => {'kind': 'press', 'what': what};
}

/// The note [note] of [project] as a new issue in its repository on GitHub,
/// called [title], what goes being its Text (A640). Its note read [noted] as
/// you posted it ([notedOf]), so that one you changed since is known.
final class ToNewIssue extends SendCall<PostedIssue> {
  const ToNewIssue(
    this.project,
    this.note, {
    required this.title,
    required this.noted,
    this.holdsPictures = false,
  });

  final ProjectId project;
  final String note;
  final String title;
  final String noted;
  final bool holdsPictures;

  /// What a note called [title] and saying [text] reads, by its digest.
  static String notedOf({required String title, required String text}) =>
      KeptWhy.digestOf('$title\n$text');

  @override
  Object get place => ('note', note);

  @override
  bool get goesByItself => false;

  @override
  Future<PostedIssue> go(Backend backend, KeptSend send, DraftPlace? box) =>
      backend.postIssue(
        note,
        title: title,
        body: send.words,
        sendId: send.sendId,
        holdsPictures: holdsPictures,
      );

  static ToNewIssue? _of(Map<String, Object?> json) => switch (json) {
    {
      'kind': 'newIssue',
      'project': final int project,
      'note': final String note,
      'title': final String title,
      'noted': final String noted,
    } =>
      ToNewIssue(
        ProjectId(project),
        note,
        title: title,
        noted: noted,
        holdsPictures: json['pictures'] == true,
      ),
    _ => null,
  };

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'newIssue',
    'project': project.value,
    'note': note,
    'title': title,
    'noted': noted,
    if (holdsPictures) 'pictures': true,
  };
}

/// Your note on the whole of [project]'s issue [number], or, where it
/// [asksDraft], what you ask its agent to draft your reply from. Its page
/// is [on], or opens as the note goes from a glance.
final class ToIssue extends SendCall<PageEntry> {
  const ToIssue(
    this.project,
    this.number, {
    this.on,
    this.version = 0,
    this.asksDraft = false,
  });

  final ProjectId project;
  final int number;
  final PageId? on;

  /// The version of its page, while [on] says which.
  final int version;
  final bool asksDraft;

  @override
  Object get place => switch (on) {
    final on? => ('page', on),
    null => ('issue', project, number),
  };

  @override
  Future<PageEntry> go(Backend backend, KeptSend send, DraftPlace? box) async {
    if (asksDraft) {
      return backend.askIssueDraft(
        project,
        number,
        null,
        send.words,
        chips: send.chips,
        sendId: send.sendId,
        box: box,
      );
    }
    final (page, version) = switch (on) {
      final on? => (on, this.version),
      null =>
        await backend
            .openIssue(project, number)
            .then((opened) => (opened.id, opened.latestVersion)),
    };
    return backend.noteOnPage(
      page,
      version: version,
      path: issueNotePath,
      text: issueNotePath,
      address: '',
      words: send.words,
      images: send.images,
      chips: send.chips,
      sendId: send.sendId,
      box: box,
    );
  }

  static ToIssue? _of(Map<String, Object?> json) => switch (json) {
    {
      'kind': 'issue',
      'project': final int project,
      'number': final int number,
    } =>
      ToIssue(
        ProjectId(project),
        number,
        on: switch (json['page']) {
          final int page => PageId(page),
          _ => null,
        },
        version: json['version'] as int? ?? 0,
        asksDraft: json['asksDraft'] == true,
      ),
    _ => null,
  };

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'issue',
    'project': project.value,
    'number': number,
    'page': ?on?.value,
    if (on != null) 'version': version,
    if (asksDraft) 'asksDraft': true,
  };
}

/// Your note on lines [first] to [last] of the file at [path] in
/// [project]'s [worktree], in a thread of [chat], or of a new one.
final class ToFileLines extends SendCall<ChatThread> {
  const ToFileLines(
    this.project,
    this.worktree, {
    required this.path,
    required this.first,
    required this.last,
    this.noted,
    this.topic,
    this.chat,
    this.named,
  });

  final ProjectId project;
  final String worktree;
  final String path;
  final int first;
  final int last;

  /// Those lines as you read them, for the server to find them by; none for
  /// one that an app before it kept (A617).
  final FilesNoted? noted;
  final String? topic;

  /// The chat you picked to answer it; with none, the server names it (S792).
  final ChatId? chat;

  /// The one its card named as you sent it, which the server isn't told.
  final ChatId? named;

  /// Whose thread it's drawn as while it waits over a restart.
  ChatId? get drawnIn => chat ?? named;

  @override
  Object get place => ('files', project, worktree);

  @override
  Future<ChatThread> go(Backend backend, KeptSend send, DraftPlace? box) =>
      backend.filesNote(
        project,
        worktree,
        path,
        first,
        last,
        send.words,
        topic: topic,
        chat: chat,
        images: send.images,
        chips: send.chips,
        sendId: send.sendId,
        box: box,
        noted: noted,
      );

  static ToFileLines? _of(Map<String, Object?> json) => switch (json) {
    {
      'kind': 'fileNote',
      'project': final int project,
      'worktree': final String worktree,
      'path': final String path,
      'first': final int first,
      'last': final int last,
    } =>
      ToFileLines(
        ProjectId(project),
        worktree,
        path: path,
        first: first,
        last: last,
        noted: FilesNoted.ofJson(json['noted']),
        topic: json['topic'] as String?,
        chat: switch (json['chat']) {
          final int chat => ChatId(chat),
          _ => null,
        },
        named: switch (json['named']) {
          final int chat => ChatId(chat),
          _ => null,
        },
      ),
    _ => null,
  };

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'fileNote',
    'project': project.value,
    'worktree': worktree,
    'path': path,
    'first': first,
    'last': last,
    'noted': ?noted?.toJson(),
    'topic': ?topic,
    'chat': ?chat?.value,
    'named': ?named?.value,
  };
}

/// Your words in GitHub's [thread] on review [page], on its lines [path], as
/// a note there says them ([ReviewGitHubThread.notePath]), for what they
/// [does].
final class ToGitHubThread extends ToPage {
  const ToGitHubThread(
    super.page,
    this.thread,
    this.does, {
    required this.path,
  });

  final int thread;
  final String path;
  final OnGitHub does;

  @override
  Future<PageEntry> go(Backend backend, KeptSend send, DraftPlace? box) =>
      switch (does) {
        OnGitHub.note || OnGitHub.askDraft => backend.noteOnGitHub(
          page,
          thread,
          send.words,
          draft: does == OnGitHub.askDraft,
          images: send.images,
          chips: send.chips,
          sendId: send.sendId,
          box: box,
        ),
        OnGitHub.comment => backend.commentOnGitHub(
          page,
          thread,
          send.words,
          sendId: send.sendId,
          box: box,
        ),
        OnGitHub.resolve => backend.resolveHere(
          page,
          thread,
          sendId: send.sendId,
        ),
      };

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'onGitHub',
    'page': page.value,
    'thread': thread,
    'path': path,
    'does': does.name,
  };
}

/// What goes to [chat] beside its messages.
sealed class ToChatOnce<T> extends SendCall<T> {
  const ToChatOnce(this.chat);

  final ChatId chat;

  @override
  Object get place => ('chat', chat);

  static ToChatOnce<Object>? _of(Map<String, Object?> json) => switch (json) {
    {
      'kind': 'newThread',
      'chat': final int chat,
      'title': final String title,
    } =>
      ToNewThread(
        ChatId(chat),
        title: title,
        from: json['from'] as String?,
        fromAt: switch (json['fromAt']) {
          final String at => DateTime.tryParse(at)?.toLocal(),
          _ => null,
        },
        quoted: QuotedWords.fromJson(json['quoted']),
      ),
    {
      'kind': 'resolveThread',
      'chat': final int chat,
      'thread': final int thread,
    } =>
      ToThreadResolve(ChatId(chat), ChatThreadId(thread)),
    {'kind': 'askState', 'chat': final int chat, 'block': final String block} =>
      ToStateBlock(ChatId(chat), block),
    {'kind': 'stage', 'chat': final int chat, 'at': final List<Object?> at} =>
      ToStage(ChatId(chat), at: [for (final place in at) place as int?]),
    _ => null,
  };
}

/// A new thread in [chat], titled [title], from its message [from], sent
/// [fromAt], or on the [quoted] words of it, or from none.
final class ToNewThread extends ToChatOnce<ChatThread> {
  const ToNewThread(
    super.chat, {
    this.title = '',
    this.from,
    this.fromAt,
    this.quoted,
  });

  final String title;
  final String? from;
  final DateTime? fromAt;
  final QuotedWords? quoted;

  @override
  Future<ChatThread> go(Backend backend, KeptSend send, DraftPlace? box) =>
      backend.startThread(
        chat,
        send.words,
        topic: title.trim().isEmpty ? null : title.trim(),
        fromItem: from,
        images: send.images,
        chips: send.chips,
        quoted: quoted,
        sendId: send.sendId,
        box: box,
      );

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'newThread',
    'chat': chat.value,
    'title': title,
    'from': ?from,
    'fromAt': ?fromAt?.toUtc().toIso8601String(),
    'quoted': ?quoted?.toJson(),
  };
}

/// Your Resolve of [thread] in [chat].
final class ToThreadResolve extends ToChatOnce<ChatThread> {
  const ToThreadResolve(super.chat, this.thread);

  final ChatThreadId thread;

  @override
  Future<ChatThread> go(Backend backend, KeptSend send, DraftPlace? box) =>
      backend.resolveThread(thread, sendId: send.sendId);

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'resolveThread',
    'chat': chat.value,
    'thread': thread.value,
  };
}

/// Your question on [block] of [chat]'s state.
final class ToStateBlock extends ToChatOnce<StateEntry> {
  const ToStateBlock(super.chat, this.block);

  final String block;

  @override
  Future<StateEntry> go(Backend backend, KeptSend send, DraftPlace? box) =>
      backend.askState(
        chat,
        block,
        send.words,
        images: send.images,
        chips: send.chips,
        sendId: send.sendId,
        box: box,
      );

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'askState',
    'chat': chat.value,
    'block': block,
  };
}

/// A message you stage in [chat] (S118): its words, its chips and what its
/// box set go as the send's, and each of its images stands in the words where
/// [at] says, as its box's draft has it ([KeptPicture]).
final class ToStage extends ToChatOnce<ChatDraft> {
  const ToStage(super.chat, {this.at = const []});

  final List<int?> at;

  /// Those you stage in one chat go in their order, and nothing else you
  /// send there waits for them (A509).
  @override
  Object get place => ('staged', chat);

  /// The images of [send], each in its place.
  List<KeptPicture> pictures(KeptSend send) => [
    for (final (index, image) in send.images.indexed)
      (image: image, at: at.elementAtOrNull(index)),
  ];

  /// [send], each of its images the server doesn't keep yet put up first.
  Future<KeptSend> putUp(Backend backend, KeptSend send) async =>
      send.withImages([
        for (final image in send.images)
          image.id == null
              ? image.withId(await backend.putUpImage(image))
              : image,
      ]);

  /// What [send] stages, as its box held it: each of its images the server
  /// keeps, by its id.
  BoxDraft box(KeptSend send) => BoxDraft(
    text: send.words,
    images: keptOf(pictures(send)),
    chips: send.chips,
    extra: send.beside,
  );

  @override
  Future<ChatDraft> go(Backend backend, KeptSend send, DraftPlace? box) async =>
      backend.stage(
        chat,
        send.words,
        images: keptOf(pictures(await putUp(backend, send))),
        chips: send.chips,
        // Empty for none, which leaves nothing of what stood there.
        extra: send.beside ?? '',
        sendId: send.sendId,
      );

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'stage',
    'chat': chat.value,
    'at': at,
  };
}

/// A new chat, whose agent starts with your words: what its agent runs on,
/// where, and what you picked for it, its avatar drawn from [seed].
final class ToNewChat extends SendCall<ChatId> {
  const ToNewChat({
    required this.kind,
    required this.folder,
    required this.seed,
    this.role,
    this.model,
    this.effort,
    this.name,
  });

  final AgentKind kind;
  final String folder;
  final String seed;
  final String? role;
  final String? model;
  final String? effort;
  final String? name;

  @override
  Object get place => ('new chat', seed);

  @override
  Future<ChatId> go(Backend backend, KeptSend send, DraftPlace? box) =>
      backend.launch(
        kind: kind,
        folder: folder,
        task: send.words,
        seed: seed,
        role: role,
        model: model,
        effort: effort,
        images: send.images,
        name: name,
        chips: send.chips,
        sendId: send.sendId,
      );

  static ToNewChat? _of(Map<String, Object?> json) => switch (json) {
    {
      'kind': 'newChat',
      'agent': final String agent,
      'folder': final String folder,
      'seed': final String seed,
    } =>
      ToNewChat(
        kind: AgentKind(agent),
        folder: folder,
        seed: seed,
        role: json['role'] as String?,
        model: json['model'] as String?,
        effort: json['effort'] as String?,
        name: json['name'] as String?,
      ),
    _ => null,
  };

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'newChat',
    'agent': kind.name,
    'folder': folder,
    'seed': seed,
    'role': ?role,
    'model': ?model,
    'effort': ?effort,
    'name': ?name,
  };
}

/// A message after the first in the new chat that [start] starts, the id its
/// first message goes with: it goes once that chat is there, as one of its own
/// ([ToChat]; A635). It never went to the server before.
final class ToStartingChat extends SendTo {
  const ToStartingChat(this.start, {required this.shown});

  final String start;

  /// As [ToChat.shown].
  final String shown;

  @override
  Object get place => ('starting chat', start);

  static ToStartingChat? _of(Map<String, Object?> json) => switch (json) {
    {
      'kind': 'startingChat',
      'start': final String start,
      'shown': final String shown,
    } =>
      ToStartingChat(start, shown: shown),
    _ => null,
  };

  @override
  Map<String, Object?> _toJson() => {
    'kind': 'startingChat',
    'start': start,
    'shown': shown,
  };
}

/// A send of yours that waits for the server, as this device keeps it: the
/// id it goes with, when you sent it, your words as they go, the images
/// they carry, the chips you picked in them, and where it goes.
@immutable
final class KeptSend {
  const KeptSend({
    required this.sendId,
    required this.at,
    required this.to,
    required this.words,
    this.images = const [],
    this.chips = const [],
    this.box,
    this.draft,
    this.writing,
    this.beside,
    this.notSent = false,
  });

  final String sendId;
  final DateTime at;
  final SendTo to;
  final String words;
  final List<YourImage> images;
  final List<MessageChip> chips;

  /// Where the box you wrote it in stands, which takes it back if it doesn't
  /// go; null for one written in none, as a Resolve.
  final DraftPlace? box;

  /// That box's draft as it first went, by its number, which is its own
  /// words; null with none told.
  final int? draft;

  /// The last write of that box not answered as it went
  /// ([DraftAsSent.writing]); null with none.
  final BoxWrite? writing;

  /// What that box kept beside them, as its draft does ([BoxDraft.extra]):
  /// an answer's picks, or what a new note is on.
  final String? beside;

  /// Whether it stands Not sent, a message of yours the server never got, or
  /// an issue GitHub hadn't answered as the app closed (A640): it goes by your
  /// Send again alone (A592).
  final bool notSent;

  /// How long one goes by itself: the server lets go of a send's id after a
  /// day, so one it had taken would be typed twice.
  static const lasts = Duration(days: 1);

  /// Why one older than that comes back to its box.
  static const tooOld = 'It waited over a day.';

  /// It with [draft], its box's as it first went, and the [writing] of it
  /// not answered then.
  KeptSend wroteAs(int? draft, {BoxWrite? writing}) =>
      _as(images: images, draft: draft, writing: writing);

  /// It, standing Not sent, or, [notSent] no more, going again by your press.
  KeptSend standingNotSent({bool notSent = true}) =>
      _as(images: images, draft: draft, writing: writing, notSent: notSent);

  /// It, going to [to], as a new chat's second message once its chat is known.
  KeptSend goingTo(SendTo to) =>
      _as(images: images, draft: draft, writing: writing, to: to);

  /// It with [images], its own once the server keeps them.
  KeptSend withImages(List<YourImage> images) =>
      _as(images: images, draft: draft, writing: writing);

  /// It with [chips], those of its own that its agent takes.
  KeptSend withChips(List<MessageChip> chips) =>
      _as(images: images, chips: chips, draft: draft, writing: writing);

  KeptSend _as({
    required List<YourImage> images,
    required int? draft,
    required BoxWrite? writing,
    List<MessageChip>? chips,
    bool? notSent,
    SendTo? to,
  }) => KeptSend(
    sendId: sendId,
    at: at,
    to: to ?? this.to,
    words: words,
    images: images,
    chips: chips ?? this.chips,
    box: box,
    draft: draft,
    writing: writing,
    beside: beside,
    notSent: notSent ?? this.notSent,
  );

  Map<String, Object?> toJson() => {
    'id': sendId,
    'at': at.toUtc().toIso8601String(),
    'to': to._toJson(),
    'words': words,
    if (images.isNotEmpty)
      'images': [for (final image in images) imageToJson(image)],
    if (chips.isNotEmpty) 'chips': [for (final chip in chips) chipToJson(chip)],
    if (box case final box?) 'box': placeToJson(box),
    'draft': ?draft,
    if (writing case (:final count, :final reads))
      'writing': {'count': count, 'reads': reads},
    'beside': ?beside,
    if (notSent) 'notSent': true,
  };

  static KeptSend? fromJson(Object? json) {
    if (json case {
      'id': final String sendId,
      'at': final String at,
      'to': final Map<String, Object?> to,
      'words': final String words,
    }) {
      final (sent, where) = (DateTime.tryParse(at), SendTo._of(to));
      if (sent == null || where == null) return null;
      final box = placeFromJson(json['box']);
      return KeptSend(
        sendId: sendId,
        at: sent.toLocal(),
        to: where,
        words: words,
        images: [
          for (final image in json['images'] as List? ?? const [])
            ?imageFromJson(image),
        ],
        chips: [
          for (final chip in json['chips'] as List? ?? const [])
            ?chipFromJson(chip),
        ],
        // A message kept by a build before A517 names no box, and has a
        // chat's draft's number beside where it goes.
        box: box ?? (where is ToChat && !where.keepsDraft ? where._box : null),
        draft: switch ((json['draft'], where, to['draft'])) {
          (final int draft, _, _) => draft,
          (_, ToChat(thread: null), final int draft) when box == null => draft,
          _ => null,
        },
        // Its words' digest, from a build that didn't count its writes.
        writing: switch (json['writing']) {
          {'count': final int count, 'reads': final String reads} => (
            count: count,
            reads: reads,
          ),
          _ => null,
        },
        beside: json['beside'] as String?,
        notSent: json['notSent'] == true,
      );
    }
    return null;
  }
}
