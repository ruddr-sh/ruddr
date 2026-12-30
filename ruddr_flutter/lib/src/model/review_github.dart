import 'package:flutter/foundation.dart';

import 'pull_request.dart' show sameLogin;
import 'review.dart' show CodeSide;

// A PR's own parts of its review (S258; review.md, *One review for every
// source*: "A PR only adds its own parts: Conversation, GitHub's threads
// and Post review"): what gh reads of it beside its code, and what Post
// review shows and sends.

/// What an item of a PR's Conversation is (S258).
enum ReviewTalkKind {
  /// The PR's description, first.
  description,

  /// A comment on its Conversation.
  comment,

  /// A review submitted, with its verdict.
  review,

  /// Commits pushed, one after another between two other items.
  push,

  /// A force push of its branch.
  forcePush,
}

/// A submitted review's verdict in a PR's Conversation, as GitHub names it.
enum ReviewTalkState {
  approved('Approved'),
  changesRequested('Changes requested'),
  commented('Commented'),
  dismissed('Dismissed');

  const ReviewTalkState(this.label);

  /// How its tag says it.
  final String label;
}

/// One item of a PR's Conversation (review.md, *The list*: "its
/// description, its people's comments and reviews, and its pushes"), as
/// GitHub keeps it.
@immutable
class ReviewTalk {
  const ReviewTalk({
    required this.kind,
    required this.at,
    this.who,
    this.avatarUrl,
    this.body,
    this.state,
    this.url,
    this.threads = const [],
    this.comments,
    this.commits = const [],
    this.replaced = const [],
  });

  final ReviewTalkKind kind;

  /// When, in UTC: a push's, its first commit's.
  final DateTime at;

  /// Who: the PR's author for its description, a comment's or a review's
  /// author, a force push's actor, by their GitHub login; a push's, its
  /// first commit's author as git names it.
  final String? who;

  /// Their face on GitHub; none for a push.
  final String? avatarUrl;

  /// Its Markdown; none for a push, and for a review with no words.
  final String? body;

  /// A review's verdict; none for anything else, or one GitHub names
  /// otherwise.
  final ReviewTalkState? state;

  /// Its page on GitHub; none for a push.
  final String? url;

  /// A review's threads on lines, by their first comment's id
  /// ([ReviewGitHubThread.id]), in GitHub's order.
  final List<int> threads;

  /// A review's own comments on lines (A749), by their ids
  /// ([ReviewGitHubComment.id]), in GitHub's order: what it says in each of
  /// [threads]. None for anything else, and from a server that doesn't say.
  final List<int>? comments;

  /// Whether it's answers on lines alone (A749), as GitHub keeps each one
  /// written by itself: a review with no words and no verdict, every comment
  /// of it in a thread that another review began.
  bool get answers => switch (comments) {
    final comments? =>
      kind == ReviewTalkKind.review &&
          state == ReviewTalkState.commented &&
          (body ?? '').trim().isEmpty &&
          comments.isNotEmpty &&
          !comments.any(threads.contains),
    null => false,
  };

  /// A push's commits, oldest first, by sha; a force push's, the head it
  /// pushed.
  final List<String> commits;

  /// A force push's commits it replaced (S374), oldest first, by sha:
  /// those its branch held before it that its new head doesn't; none for
  /// anything else, and for one whose old head GitHub no longer holds.
  final List<String> replaced;

  @override
  bool operator ==(Object other) =>
      other is ReviewTalk &&
      other.kind == kind &&
      other.at == at &&
      other.who == who &&
      other.avatarUrl == avatarUrl &&
      other.body == body &&
      other.state == state &&
      other.url == url &&
      listEquals(other.threads, threads) &&
      listEquals(other.comments, comments) &&
      listEquals(other.commits, commits) &&
      listEquals(other.replaced, replaced);

  @override
  int get hashCode => Object.hash(
    kind,
    at,
    who,
    avatarUrl,
    body,
    state,
    url,
    Object.hashAll(threads),
    Object.hashAll(comments ?? const []),
    Object.hashAll(commits),
    Object.hashAll(replaced),
  );
}

/// A comment of a GitHub thread on a PR's lines (S258).
@immutable
class ReviewGitHubComment {
  const ReviewGitHubComment({
    required this.id,
    required this.who,
    required this.at,
    required this.body,
    this.avatarUrl,
    this.url,
  });

  final int id;

  /// Who wrote it, by their GitHub login, and their face there.
  final String who;
  final String? avatarUrl;
  final DateTime at;

  /// Its Markdown.
  final String body;
  final String? url;

  @override
  bool operator ==(Object other) =>
      other is ReviewGitHubComment &&
      other.id == id &&
      other.who == who &&
      other.avatarUrl == avatarUrl &&
      other.at == at &&
      other.body == body &&
      other.url == url;

  @override
  int get hashCode => Object.hash(id, who, avatarUrl, at, body, url);
}

/// A thread of GitHub's on a PR's lines (S258): its first comment and its
/// replies, read beside the review's own threads.
@immutable
class ReviewGitHubThread {
  const ReviewGitHubThread({
    required this.id,
    required this.path,
    required this.side,
    required this.commit,
    this.line,
    this.startLine,
    this.originalLine,
    this.originalStartLine,
    this.text,
    this.outdated = false,
    this.resolved = false,
    this.resolvedBy,
    this.canMove = false,
    this.comments = const [],
  });

  /// Its first comment's id on GitHub, which its replies answer.
  final int id;

  /// Its file, from the repository's top.
  final String path;

  /// Its lines at the PR's head: its last, and its first when it spans
  /// several; none for one whose lines the head no longer has, or one on
  /// the whole file.
  final int? line;
  final int? startLine;

  /// Its lines where it was written, at [commit]: its last, and its first
  /// when it spans several; none for one on the whole file.
  final int? originalLine;
  final int? originalStartLine;
  final CodeSide side;

  /// The commit its first comment was written on.
  final String commit;

  /// The lines it is on, as a note of yours in it names them (S258): its
  /// file alone for one on the whole file, or outdated.
  String get notePath => switch ((line, startLine)) {
    (null, _) => path,
    (final line?, final start?) when start != line => '$path:$start-$line',
    (final line?, _) => '$path:$line',
  };

  /// Its lines' text where it was written, [originalStartLine] to
  /// [originalLine] at [commit], as the server read them (S323), one a
  /// line; none for one on the whole file, or from a server before S323.
  final String? text;

  /// Whether the head no longer has its lines.
  final bool outdated;

  /// Whether it's resolved on GitHub.
  final bool resolved;

  /// Who resolved it there, by their login (S1006); null while it isn't, and
  /// where GitHub or the server doesn't say.
  final String? resolvedBy;

  /// Whether GitHub lets you resolve it, or open it again once it's resolved
  /// (S1006): ✓ on one it doesn't resolves it here alone.
  final bool canMove;

  /// It as ✓ makes it on GitHub, or, with [resolved] false, its Undo, [by]
  /// you.
  ReviewGitHubThread standingResolved(bool resolved, {required String? by}) =>
      ReviewGitHubThread(
        id: id,
        path: path,
        side: side,
        commit: commit,
        line: line,
        startLine: startLine,
        originalLine: originalLine,
        originalStartLine: originalStartLine,
        text: text,
        outdated: outdated,
        resolved: resolved,
        resolvedBy: resolved ? by : null,
        canMove: canMove,
        comments: comments,
      );

  /// Its comments, oldest first.
  final List<ReviewGitHubComment> comments;

  @override
  bool operator ==(Object other) =>
      other is ReviewGitHubThread &&
      other.id == id &&
      other.path == path &&
      other.line == line &&
      other.startLine == startLine &&
      other.originalLine == originalLine &&
      other.originalStartLine == originalStartLine &&
      other.side == side &&
      other.commit == commit &&
      other.text == text &&
      other.outdated == outdated &&
      other.resolved == resolved &&
      other.resolvedBy == resolvedBy &&
      other.canMove == canMove &&
      listEquals(other.comments, comments);

  @override
  int get hashCode => Object.hash(
    id,
    path,
    line,
    startLine,
    originalLine,
    originalStartLine,
    side,
    commit,
    text,
    outdated,
    resolved,
    resolvedBy,
    canMove,
    Object.hashAll(comments),
  );
}

/// A comment on lines that a Post review sends (S258; github.md, *Post
/// shows what leaves*): one of your review begun on GitHub, or your draft
/// here.
@immutable
class ReviewPostComment {
  const ReviewPostComment({
    required this.path,
    required this.side,
    required this.body,
    this.id,
    this.note,
    this.draft,
    this.line,
    this.startLine,
    this.touched = false,
    this.moved = false,
    this.outside = false,
    this.shown,
  });

  /// One of your review begun on GitHub: its id there; none for a draft
  /// here.
  final int? id;

  /// A draft here: its thread on the review's page, as `n3`, and its own
  /// entry there, as `n5`, whose words [body] are.
  final String? note;
  final String? draft;

  /// Its file, and its lines there: its last, and its first when it spans
  /// several; none for one on the whole file.
  final String path;
  final int? line;
  final int? startLine;
  final CodeSide side;

  /// Its Markdown.
  final String body;

  /// On Post's sheet: whether a commit past the one its review lands on
  /// changes its file.
  final bool touched;

  /// On Post's sheet, a draft's: whether its lines changed since it was
  /// written, which stops Post until it's written again.
  final bool moved;

  /// On Post's sheet, a draft's: whether GitHub's diff shows none of its
  /// lines, or only those [shown] of a suggestion's, so that it stays a draft
  /// as the rest goes (A723).
  final bool outside;
  final ({int first, int last})? shown;

  @override
  bool operator ==(Object other) =>
      other is ReviewPostComment &&
      other.id == id &&
      other.note == note &&
      other.draft == draft &&
      other.path == path &&
      other.line == line &&
      other.startLine == startLine &&
      other.side == side &&
      other.body == body &&
      other.touched == touched &&
      other.moved == moved &&
      other.outside == outside &&
      other.shown == shown;

  @override
  int get hashCode => Object.hash(
    id,
    note,
    draft,
    path,
    line,
    startLine,
    side,
    body,
    touched,
    moved,
    outside,
    shown,
  );
}

/// Your review of a PR begun on GitHub and not submitted (S258), which
/// GitHub shows only to you: Post review submits it.
@immutable
class ReviewPending {
  const ReviewPending({
    required this.id,
    required this.commit,
    this.body,
    this.comments = const [],
  });

  final int id;

  /// The commit it was begun on, where it lands.
  final String commit;

  /// Its words so far on GitHub; none for none.
  final String? body;

  /// Its comments, by file and line.
  final List<ReviewPostComment> comments;

  @override
  bool operator ==(Object other) =>
      other is ReviewPending &&
      other.id == id &&
      other.commit == commit &&
      other.body == body &&
      listEquals(other.comments, comments);

  @override
  int get hashCode => Object.hash(id, commit, body, Object.hashAll(comments));
}

/// One of GitHub's threads on lines as a review in Conversation stands it
/// (A749; design page 148, B).
@immutable
class ThreadStanding {
  const ThreadStanding(
    this.thread, {
    this.said = const [],
    this.answers = const [],
  });

  final ReviewGitHubThread thread;

  /// What its review says in it that stands whole there: another's words;
  /// none for yours, which its row says cut short.
  final List<ReviewGitHubComment> said;

  /// Its comments after the one that began it, whoever's, oldest first,
  /// where its review is the one that did: another's stands whole, and yours
  /// is one line.
  final List<ReviewGitHubComment> answers;
}

/// One item of a PR's Conversation as it stands there (A749; design page
/// 148, B): one of its [ReviewGitHub.talk], or one person's reviews of
/// answers alone, one after another, as one line.
@immutable
class TalkStanding {
  TalkStanding(
    this.talk, {
    this.threads = const [],
    this.answered = const {},
    this.first,
    DateTime? at,
  }) : at = at ?? talk.at;

  /// What it is, the first of several.
  final ReviewTalk talk;

  /// A review's threads on lines, in GitHub's order.
  final List<ThreadStanding> threads;

  /// The threads whose first comments it answers, each begun by another of
  /// its reviews, which holds the answer; none for none.
  final Set<int> answered;

  /// The first of those answers, by its comment's id on GitHub; null for none.
  final int? first;

  /// When, in UTC: the last of several.
  final DateTime at;

  /// Whether it's answers alone, each standing under the comment it answers:
  /// one line that says they came.
  bool get line => talk.answers && answered.isNotEmpty && threads.isEmpty;

  /// It with [next], the same person's answers right after it.
  TalkStanding _then(TalkStanding next) => TalkStanding(
    talk,
    answered: {...answered, ...next.answered},
    first: first ?? next.first,
    at: next.at,
  );
}

/// A PR's own parts of its review, as gh last read them (S258): its
/// Conversation, GitHub's threads on its lines, and your review begun on
/// GitHub.
@immutable
class ReviewGitHub {
  const ReviewGitHub({
    this.talk = const [],
    this.threads = const [],
    this.pending,
    this.login,
  });

  /// Conversation, oldest first, its description first.
  final List<ReviewTalk> talk;

  /// [talk] as Conversation stands it (A749; design page 148, B): each review
  /// with the threads it began on lines, whoever's answers under them, and the
  /// answers it holds in others' said by a line in it; and a review of answers
  /// alone ([ReviewTalk.answers]) as that line itself, one person's one after
  /// another as one, whatever comes between them parting them. An answer to a
  /// comment whose own review isn't in [talk] keeps its place in the review
  /// it's of. From a server that doesn't say a review's comments, each of its
  /// threads alone, as the review has them.
  List<TalkStanding> get conversation {
    final byId = {for (final thread in threads) thread.id: thread};
    // The threads whose first comment a review of [talk] holds.
    final begun = {
      for (final item in talk)
        for (final id in item.comments ?? const <int>[])
          if (byId.containsKey(id)) id,
    };
    final stands = <TalkStanding>[];
    for (final item in talk) {
      final comments = item.comments?.toSet();
      final answered = {
        for (final id in item.threads)
          if (comments != null && !comments.contains(id) && begun.contains(id))
            id,
      };
      final first = item.comments
          ?.where(
            (id) => answered.any(
              (thread) =>
                  byId[thread]!.comments.any((comment) => comment.id == id),
            ),
          )
          .firstOrNull;
      if (item.answers && item.threads.every(answered.contains)) {
        final stand = TalkStanding(item, answered: answered, first: first);
        final last = stands.lastOrNull;
        final again =
            last != null &&
            last.line &&
            last.talk.who != null &&
            last.talk.who == item.who;
        if (again) {
          stands.last = last._then(stand);
        } else {
          stands.add(stand);
        }
        continue;
      }
      final yours = isYou(item.who ?? '');
      stands.add(
        TalkStanding(
          item,
          answered: answered,
          first: first,
          threads: [
            for (final id in item.threads)
              if (byId[id] case final thread?)
                if (comments == null)
                  ThreadStanding(thread)
                else if (comments.contains(id))
                  ThreadStanding(
                    thread,
                    said: [
                      if (!yours)
                        for (final comment in thread.comments)
                          if (comment.id == id) comment,
                    ],
                    answers: [
                      for (final comment in thread.comments)
                        if (comment.id != id) comment,
                    ],
                  )
                else if (!begun.contains(id))
                  ThreadStanding(
                    thread,
                    said: [
                      if (!yours)
                        for (final comment in thread.comments)
                          if (comments.contains(comment.id)) comment,
                    ],
                  ),
          ],
        ),
      );
    }
    return stands;
  }

  /// GitHub's threads on its lines, in GitHub's order.
  final List<ReviewGitHubThread> threads;

  /// Your review begun on GitHub and not submitted; none for none.
  final ReviewPending? pending;

  /// Your login on GitHub (S304), which tells your comments from others':
  /// none while the server hasn't said it.
  final String? login;

  /// Whether [who], a login on GitHub, is you ([login]), as GitHub matches
  /// logins, whatever their case.
  bool isYou(String who) => sameLogin(login, who);

  /// Your face on GitHub, as the first of your comments and reviews there it
  /// holds has it; none while it holds none.
  String? get yourFace {
    for (final item in talk) {
      if (item.avatarUrl case final face? when isYou(item.who ?? '')) {
        return face;
      }
    }
    for (final thread in threads) {
      for (final comment in thread.comments) {
        if (comment.avatarUrl case final face? when isYou(comment.who)) {
          return face;
        }
      }
    }
    return null;
  }

  /// When each comment in its [threads] came, by its id: as it was written,
  /// or, for one written into a review that was submitted later, as that was,
  /// before which GitHub showed it to nobody else (A763).
  Map<int, DateTime> get cameAt => _cameAt[this] ??= () {
    final submitted = {
      for (final item in talk)
        for (final id in item.comments ?? const <int>[]) id: item.at,
    };
    return {
      for (final thread in threads)
        for (final ReviewGitHubComment(:id, :at) in thread.comments)
          id: switch (submitted[id]) {
            final submitted? when submitted.isAfter(at) => submitted,
            _ => at,
          },
    };
  }();
  static final _cameAt = Expando<Map<int, DateTime>>('cameAt');

  /// When the newest of the comments in its [threads] came; null for none.
  DateTime? get newestAt => cameAt.values.fold(
    null,
    (newest, at) => newest == null || at.isAfter(newest) ? at : newest,
  );

  /// The comments in its [threads] that are new to you, by their ids, where
  /// the newest you've seen came at [seen] (A763): in each thread, those that
  /// came since and after your own last comment there, as what's new to you in
  /// any thread is (threads.md, *What's new to you in a thread*); none with no
  /// [seen] told.
  Set<int> newSince(DateTime? seen) => {
    if (seen != null)
      for (final ReviewGitHubThread(:comments) in threads)
        for (final comment in comments.skip(
          comments.lastIndexWhere((each) => isYou(each.who)) + 1,
        ))
          if (cameAt[comment.id]!.isAfter(seen)) comment.id,
  };

  /// Its thread whose first comment is [id]; none for one it hasn't.
  ReviewGitHubThread? threadOf(int id) =>
      threads.where((thread) => thread.id == id).firstOrNull;

  /// It with [thread] in the place of the one it's read again from.
  ReviewGitHub withThread(ReviewGitHubThread thread) => ReviewGitHub(
    talk: talk,
    threads: List.unmodifiable([
      for (final each in threads) each.id == thread.id ? thread : each,
    ]),
    pending: pending,
    login: login,
  );

  /// How many of its people's comments and reviews Conversation holds, as
  /// the list's row counts them.
  int get said => talk
      .where(
        (item) =>
            item.kind == ReviewTalkKind.comment ||
            item.kind == ReviewTalkKind.review,
      )
      .length;

  @override
  bool operator ==(Object other) =>
      other is ReviewGitHub &&
      listEquals(other.talk, talk) &&
      listEquals(other.threads, threads) &&
      other.pending == pending &&
      other.login == login;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(talk),
    Object.hashAll(threads),
    pending,
    login,
  );
}

/// Your verdict on a PR, as Post review sends it (github.md, *What Post
/// sends*).
enum ReviewVerdict {
  comment('Comment'),
  approve('Approve'),
  requestChanges('Request changes');

  const ReviewVerdict(this.label);

  /// How its choice on the sheet says it.
  final String label;
}

/// The review a Post review sends (S258): your review begun on GitHub, or
/// the one drafted here, on its commit.
@immutable
class ReviewPostReview {
  const ReviewPostReview({
    required this.commit,
    this.pendingId,
    this.past = 0,
    this.summary,
    this.comments = const [],
  });

  /// Your review begun on GitHub, by its id; none for the one drafted here.
  final int? pendingId;

  /// The commit it lands on.
  final String commit;

  /// How many commits the PR's head is past it.
  final int past;

  /// Your summary as drafted here, else a review begun on GitHub's words;
  /// none for none yet.
  final String? summary;

  /// Its comments on lines, by file and line.
  final List<ReviewPostComment> comments;

  @override
  bool operator ==(Object other) =>
      other is ReviewPostReview &&
      other.pendingId == pendingId &&
      other.commit == commit &&
      other.past == past &&
      other.summary == summary &&
      listEquals(other.comments, comments);

  @override
  int get hashCode =>
      Object.hash(pendingId, commit, past, summary, Object.hashAll(comments));
}

/// A reply on a GitHub thread that a Post review sends after its review
/// (S258): your draft in that thread.
@immutable
class ReviewPostReply {
  const ReviewPostReply({
    required this.note,
    this.draft,
    required this.to,
    required this.path,
    required this.body,
    this.line,
  });

  /// Its thread on the review's page, as `n3`, and its draft's own entry
  /// there, as `n5`, whose words [body] are.
  final String note;
  final String? draft;

  /// The GitHub thread it answers, by its first comment's id.
  final int to;

  /// The thread's file and its last line at the PR's head; none for one
  /// outdated or on the whole file.
  final String path;
  final int? line;

  /// Its Markdown.
  final String body;

  @override
  bool operator ==(Object other) =>
      other is ReviewPostReply &&
      other.note == note &&
      other.draft == draft &&
      other.to == to &&
      other.path == path &&
      other.line == line &&
      other.body == body;

  @override
  int get hashCode => Object.hash(note, draft, to, path, line, body);
}

/// Post's sheet for a PR's review (S258; github.md, *Post shows what
/// leaves*), read again from GitHub as it opens: what it sends, in order,
/// as whom, and who GitHub notifies.
@immutable
class ReviewPostSheet {
  const ReviewPostSheet({
    required this.login,
    required this.repository,
    required this.number,
    required this.review,
    required this.stamp,
    this.notifies = const [],
    this.replies = const [],
    this.waiting = 0,
  });

  /// Who it's sent as: your gh login.
  final String login;

  /// The PR's repository, as `acme/rocket-sled`, and its number.
  final String repository;
  final int number;

  /// Who GitHub notifies, by login, you aside.
  final List<String> notifies;

  /// The review it sends first.
  final ReviewPostReview review;

  /// The replies it sends after it, by file and line.
  final List<ReviewPostReply> replies;

  /// Your drafts on lines here that wait for your next Post review, as your
  /// review begun on GitHub goes first.
  final int waiting;

  /// What it was read at, which Post sends back: Post stops, sending
  /// nothing, once what it reads differs.
  final String stamp;

  /// Whether a draft of it moved, which stops Post until it's written
  /// again.
  bool get moved => review.comments.any((comment) => comment.moved);

  /// The comments on lines it sends: all but those GitHub shows no line of
  /// ([ReviewPostComment.outside]).
  Iterable<ReviewPostComment> get going =>
      review.comments.where((comment) => !comment.outside);

  /// How many comments on lines and replies it sends.
  int get count => going.length + replies.length;

  @override
  bool operator ==(Object other) =>
      other is ReviewPostSheet &&
      other.login == login &&
      other.repository == repository &&
      other.number == number &&
      listEquals(other.notifies, notifies) &&
      other.review == review &&
      listEquals(other.replies, replies) &&
      other.waiting == waiting &&
      other.stamp == stamp;

  @override
  int get hashCode => Object.hash(
    login,
    repository,
    number,
    Object.hashAll(notifies),
    review,
    Object.hashAll(replies),
    waiting,
    stamp,
  );
}

/// What a Post review sent (S258).
@immutable
class ReviewPosted {
  const ReviewPosted({this.url, this.comments = 0, this.replies = 0});

  /// The review's page on GitHub; none when only replies went.
  final String? url;

  /// How many comments on lines its review carried, and how many replies
  /// went after it.
  final int comments;
  final int replies;

  @override
  bool operator ==(Object other) =>
      other is ReviewPosted &&
      other.url == url &&
      other.comments == comments &&
      other.replies == replies;

  @override
  int get hashCode => Object.hash(url, comments, replies);
}
