import 'package:flutter/foundation.dart';
import 'package:ruddr_client/message_words.dart' show titleTextsOf;

import 'chat.dart' show ChatId;
import 'count_label.dart';
import 'page.dart' show PageId;
import 'time_order.dart';

// What you wrote for GitHub and haven't posted (A398; S709; github.md,
// *Drafts has a list*; design page 122): one row for each pull request and
// each issue of a project that holds something waiting for Post, which its
// PRs and Issues views list under Unposted.

/// What a row's writes are: your review of a pull request, with your comment in
/// its Conversation (A784), in its project's PRs, or your reply to an issue, in
/// its Issues.
enum UnpostedKind {
  review('Post review…', 'Review deleted'),
  reply('Post reply…', 'Reply deleted');

  const UnpostedKind(this.postLabel, this.deletedLabel);

  /// What opens Post's sheet for it.
  final String postLabel;

  /// What the toast says once it's deleted.
  final String deletedLabel;
}

/// How a pull request or an issue stands on GitHub.
enum UnpostedState { open, merged, closed }

/// What waits for Post on one pull request, or one issue, all of it: your
/// comments on its lines, your replies in its threads and your summary, kept
/// here, and whether you began a review on GitHub too, and your comment in its
/// Conversation (A784); or your reply to the issue. With its number, title and
/// author, as its lane's row has them.
@immutable
class Unposted {
  const Unposted({
    required this.key,
    required this.kind,
    required this.repository,
    required this.number,
    this.title = '',
    this.author = '',
    this.avatarUrl = '',
    this.byYou = false,
    this.state = UnpostedState.open,
    this.posts = true,
    this.page,
    this.comments = 0,
    this.replies = 0,
    this.summary = false,
    this.begun = false,
    this.begunComments,
    this.words = '',
    this.writtenAt,
    this.byChat,
    this.by,
    this.inBox = false,
    this.comment = false,
  });

  /// The row's own on the server, the same while something waits there.
  final String key;

  final UnpostedKind kind;

  /// The repository it was written for, as `owner/name`, whichever its
  /// project reads now.
  final String repository;
  final int number;

  /// GitHub's title, its code spans kept; blank where the server holds no
  /// copy of it.
  final String title;

  /// Its author's login, and the address of their avatar; blank as [title].
  final String author;
  final String avatarUrl;
  final bool byYou;

  final UnpostedState state;

  /// Whether Post would take it now: not for a review whose pull request
  /// merged or closed, but for a [comment] there, which GitHub takes still.
  final bool posts;

  /// Its review's page, which holds what's kept here; null for a review
  /// begun on GitHub alone, and for a reply.
  final PageId? page;

  /// How many comments on lines and replies its review holds here, and
  /// whether it holds a summary.
  final int comments;
  final int replies;
  final bool summary;

  /// Whether you began a review on GitHub, and how many comments it holds
  /// there, where a read already told it.
  final bool begun;
  final int? begunComments;

  /// The newest words kept here, their first part, as Markdown; blank for
  /// a review begun on GitHub alone.
  final String words;

  /// When [words] were written; null for a review begun on GitHub alone.
  final DateTime? writtenAt;

  /// The chat whose agent drafted all that waits there, and its name as it
  /// stood then; null once any of it is yours.
  final ChatId? byChat;
  final String? by;

  /// Whether a reply, or a [comment], is still in its box, not kept on its
  /// card.
  final bool inBox;

  /// Whether your comment in the pull request's Conversation waits, with your
  /// review or alone (A784); false from a server before it.
  final bool comment;

  /// Whether anything of your review waits, here or begun on GitHub.
  bool get _reviews => comments > 0 || replies > 0 || summary || begun;

  /// Whether its Post is Post review's: while anything of your review waits and
  /// its pull request is open. Post reply's otherwise, for your reply or your
  /// [comment].
  bool get postsReview =>
      kind == UnpostedKind.review &&
      (!comment || _reviews && state == UnpostedState.open);

  /// What opens Post's sheet for it.
  String get postLabel => (postsReview ? kind : UnpostedKind.reply).postLabel;

  /// What the toast says once it's deleted, all that's kept here at once.
  String get deletedLabel =>
      (comment && kept == 1 ? UnpostedKind.reply : kind).deletedLabel;

  /// What stays of a review begun on GitHub once nothing of it is kept
  /// here.
  Unposted get begunAlone => Unposted(
    key: key,
    kind: kind,
    repository: repository,
    number: number,
    title: title,
    author: author,
    avatarUrl: avatarUrl,
    byYou: byYou,
    state: state,
    posts: posts,
    page: page,
    begun: begun,
    begunComments: begunComments,
  );

  /// How many things of yours are kept here.
  int get kept => switch (kind) {
    UnpostedKind.reply => 1,
    UnpostedKind.review =>
      comments + replies + (summary ? 1 : 0) + (comment ? 1 : 0),
  };

  /// How its author is named, you for yours; null where it isn't known.
  String? get authorLabel => byYou
      ? 'you'
      : author.isEmpty
      ? null
      : author;

  /// Its title, or what it is where the title isn't known.
  String get titleLabel => title.isNotEmpty
      ? title
      : switch (kind) {
          UnpostedKind.review => 'Pull request #$number',
          UnpostedKind.reply => 'Issue #$number',
        };

  @override
  bool operator ==(Object other) =>
      other is Unposted &&
      other.key == key &&
      other.kind == kind &&
      other.repository == repository &&
      other.number == number &&
      other.title == title &&
      other.author == author &&
      other.avatarUrl == avatarUrl &&
      other.byYou == byYou &&
      other.state == state &&
      other.posts == posts &&
      other.page == page &&
      other.comments == comments &&
      other.replies == replies &&
      other.summary == summary &&
      other.begun == begun &&
      other.begunComments == begunComments &&
      other.words == words &&
      other.writtenAt == writtenAt &&
      other.byChat == byChat &&
      other.by == by &&
      other.inBox == inBox &&
      other.comment == comment;

  @override
  int get hashCode => Object.hashAll([
    key,
    kind,
    repository,
    number,
    title,
    author,
    avatarUrl,
    byYou,
    state,
    posts,
    page,
    comments,
    replies,
    summary,
    begun,
    begunComments,
    words,
    writtenAt,
    byChat,
    by,
    inBox,
    comment,
  ]);
}

/// [rows] as their view lists them: first those Post would take, the last
/// written on top, a review begun on GitHub alone, which has no time, after
/// them; then those whose pull request merged or closed, in the same order.
List<Unposted> inWrittenOrder(Iterable<Unposted> rows) =>
    [...rows]..sort((a, b) {
      if (a.posts != b.posts) return a.posts ? -1 : 1;
      final written = laterFirst(a.writtenAt, b.writtenAt);
      return written != 0 ? written : b.number.compareTo(a.number);
    });

/// What waits on [row] (page 122's What waits): "6 comments, 2 replies, a
/// summary", your comment in its Conversation as "a comment" after them
/// (A784), or "Your reply"; of a review begun on GitHub alone, its
/// comments where they're known, else "Your review".
String unpostedLabel(Unposted row) {
  if (row.kind == UnpostedKind.reply) return 'Your reply';
  if (row.kept == 0) {
    return switch (row.begunComments) {
      final count? when count > 0 => countLabel(count, 'comment'),
      _ => 'Your review',
    };
  }
  final label = [
    if (row.comments > 0) countLabel(row.comments, 'comment'),
    if (row.replies > 0) countLabel(row.replies, 'reply', 'replies'),
    if (row.summary) 'a summary',
    if (row.comment) 'a comment',
  ].join(', ');
  return label[0].toUpperCase() + label.substring(1);
}

/// What [row] says under what waits, in place of its newest words: that its
/// pull request merged, or it closed, before you posted it, or that it was
/// begun on GitHub; null where its words stand.
String? unpostedStandsLabel(Unposted row) {
  final it = row.kept > 1 ? 'them' : 'it';
  return switch (row.state) {
    UnpostedState.merged => 'Merged before you posted $it',
    UnpostedState.closed => 'Closed before you posted $it',
    UnpostedState.open when row.kept == 0 => 'Begun on GitHub',
    UnpostedState.open => null,
  };
}

/// Whether [row] holds [asked] in its number, its title, as it's drawn or as
/// it was typed ([titleTextsOf]), its author's name or its words, whatever
/// their case, as the Issues view's Find narrows it.
bool unpostedHolds(Unposted row, String asked) {
  final find = asked.trim().toLowerCase();
  return find.isEmpty ||
      [
        '#${row.number}',
        ...titleTextsOf(row.titleLabel),
        ?row.authorLabel,
        row.words,
      ].any((words) => words.toLowerCase().contains(find));
}
