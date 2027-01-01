/// Whose move a pull request is (S556; github.md, *Whose move*): the
/// last-word rule, read from the PR's issue timeline, oldest first, for
/// someone else's PR and for your own.
///
/// GitHub records when a force push reached it, the timeline's
/// `head_ref_force_pushed`, and nothing of when an ordinary push did: its
/// `committed` events carry each commit's own date, and no API gives the
/// push's time. So a force push stands against a review by its recorded
/// time, and an ordinary push by its two traces alone, a commit dated
/// after the review or a head past the review's commit with no force push
/// recording it before the review; a review submitted on an older head
/// just after an ordinary push reads as answered, until the next push or
/// verdict (S556, round 3).
library;

/// What of a PR's timeline its tag reads, and what brings back one you
/// ignored ([eventsOf], [bringsBackIn]).
enum PullEventKind {
  /// A review submitted, with its state and the commit it was on.
  reviewed,

  /// A comment on its Conversation.
  commented,

  /// A commit pushed, by its git author's name and email.
  committed,

  /// A force push of its branch, by its actor.
  forcePushed,

  /// A review asked of a login or a team.
  requested,

  /// It opened again, after it was closed.
  reopened,
}

/// One event of a PR's timeline as its tag reads it: [who] the login that
/// acted, none for a commit, which [name] and [email] name as git does;
/// [at] when; a review's [state], in lower case, and the [commit] it was
/// on, or the commit a force push or a commit put at the head; and the
/// login a request asked, or the [team], by its slug.
final class PullEvent {
  const PullEvent({
    required this.kind,
    required this.at,
    this.who,
    this.state,
    this.commit,
    this.name,
    this.email,
    this.team,
  });

  final PullEventKind kind;
  final DateTime at;
  final String? who;
  final String? state;
  final String? commit;
  final String? name;
  final String? email;
  final String? team;
}

/// You, as a PR's tag reads you: your login on GitHub, and the names and
/// emails your commits carry, as git's `user.name` and `user.email` give
/// them, compared without case. With no [login], as GitHub hasn't told it,
/// nothing is yours, and no PR your move ([moveOf]).
final class PullYou {
  PullYou({
    required this.login,
    Iterable<String> names = const [],
    Iterable<String> emails = const [],
  }) : _names = {for (final name in names) name.toLowerCase()},
       _emails = {for (final email in emails) email.toLowerCase()};

  final String? login;
  final Set<String> _names;
  final Set<String> _emails;

  /// Whether a commit by [name] and [email] is yours: your name or email,
  /// or the address GitHub commits as you with, `<login>@` or
  /// `<id>+<login>@users.noreply.github.com`.
  bool wrote(String? name, String? email) {
    final mail = email?.toLowerCase();
    if (name != null && _names.contains(name.toLowerCase())) return true;
    if (mail == null) return false;
    if (_emails.contains(mail)) return true;
    final login = this.login;
    if (login == null) return false;
    final noreply = '${login.toLowerCase()}@users.noreply.github.com';
    return mail == noreply || mail.endsWith('+$noreply');
  }
}

/// A PR's tag: its [words], whether it's your move ([onYou]), and whether
/// it's Review requested again ([requestedAgain]), which leads your move.
typedef PullMove = ({String words, bool onYou, bool requestedAgain});

/// The words of a PR that's approved: someone else's, by you, alone; your own,
/// then ` · ` and who approved it.
const _approved = 'Approved';

/// Whether [words], a PR's tag's ([PullMove]), say that it's approved.
bool saysApproved(String words) =>
    words == _approved || words.startsWith('$_approved · ');

/// Whether [login] is a bot's, which never counts as a reviewer or a
/// commenter: a `[bot]` app's, Copilot's, or its reviewer's.
bool isPullBot(String login) =>
    login.endsWith('[bot]') ||
    login == 'Copilot' ||
    login == 'copilot-pull-request-reviewer';

/// The events of [timeline], a PR's issue timeline as GitHub gives it
/// (`issues/{n}/timeline`), that its tag reads, oldest first: reviews
/// submitted (a pending one has no `submitted_at`, and is passed by),
/// comments, commits timed by their committer's date, force pushes, requests
/// and its openings again. Bots' reviews and comments are passed by too.
List<PullEvent> eventsOf(List<Object?> timeline) {
  final events = <PullEvent>[];
  for (final item in timeline) {
    if (item is! Map<String, Object?>) continue;
    final event = switch (item) {
      {
        'event': 'reviewed',
        'user': {'login': final String who},
        'submitted_at': final String at,
      } =>
        PullEvent(
          kind: PullEventKind.reviewed,
          who: who,
          at: DateTime.parse(at),
          state: (item['state'] as String?)?.toLowerCase(),
          commit: item['commit_id'] as String?,
        ),
      {
        'event': 'commented',
        'user': {'login': final String who},
        'created_at': final String at,
      } =>
        PullEvent(
          kind: PullEventKind.commented,
          who: who,
          at: DateTime.parse(at),
        ),
      {
        'event': 'committed',
        'committer': {'date': final String at},
      } =>
        PullEvent(
          kind: PullEventKind.committed,
          at: DateTime.parse(at),
          commit: item['sha'] as String?,
          name: switch (item['author']) {
            {'name': final String name} => name,
            _ => null,
          },
          email: switch (item['author']) {
            {'email': final String email} => email,
            _ => null,
          },
        ),
      {
        'event': 'head_ref_force_pushed',
        'actor': {'login': final String who},
        'created_at': final String at,
      } =>
        PullEvent(
          kind: PullEventKind.forcePushed,
          who: who,
          at: DateTime.parse(at),
          commit: item['commit_id'] as String?,
        ),
      {'event': 'review_requested', 'created_at': final String at} => PullEvent(
        kind: PullEventKind.requested,
        at: DateTime.parse(at),
        who: switch (item['requested_reviewer']) {
          {'login': final String login} => login,
          _ => null,
        },
        team: switch (item['requested_team']) {
          {'slug': final String slug} => slug,
          _ => null,
        },
      ),
      {'event': 'reopened', 'created_at': final String at} => PullEvent(
        kind: PullEventKind.reopened,
        at: DateTime.parse(at),
      ),
      _ => null,
    };
    if (event == null) continue;
    final spoke =
        event.kind == PullEventKind.reviewed ||
        event.kind == PullEventKind.commented;
    if (spoke && isPullBot(event.who!)) continue;
    events.add(event);
  }
  return events;
}

/// What of [events] ([eventsOf]), oldest first, brings back a PR you ignored
/// (S876), by GitHub's own time of each: [at], when the review of [login],
/// yours, was last asked for, or the PR last opened again, whichever came
/// last, null for neither; and [teams], when each team's review was last
/// asked for, by its slug, which counts for those you're in. With no [login],
/// as GitHub hasn't told it, no request is yours.
({DateTime? at, Map<String, DateTime> teams}) bringsBackIn(
  List<PullEvent> events, {
  required String? login,
}) => (
  at: [
    for (final event in events)
      if (event.kind == PullEventKind.reopened ||
          (event.kind == PullEventKind.requested &&
              login != null &&
              event.who == login))
        event.at,
  ].lastOrNull,
  teams: {
    for (final event in events)
      if (event case PullEvent(
        kind: PullEventKind.requested,
        :final team?,
        :final at,
      ))
        team: at,
  },
);

/// Whose move PR [author]'s is, by [events] ([eventsOf]), oldest first, as
/// [you] read it: from the reviewers' side on your own PR, and on someone
/// else's, the first case of github.md's that holds. [requested] and
/// [teams] are its requested reviewers' logins and teams' slugs, in
/// GitHub's order, and [head] its head's commit. A [draft] is never your
/// move, nor is any while your login isn't known ([PullYou.login]): read
/// from no one's side, as someone else's.
PullMove moveOf({
  required String author,
  required List<PullEvent> events,
  required PullYou you,
  required List<String> requested,
  required List<String> teams,
  required String head,
  required bool draft,
}) {
  final move = switch (you.login) {
    final me? when author == me => _yourOwn(
      events,
      you,
      me,
      requested,
      teams,
      head,
    ),
    _ => _anothers(author, events, you, requested, teams, head),
  };
  return draft || you.login == null ? onNobody(move) : move;
}

/// [move], of a PR that's nobody's turn, as a draft is, whatever its words.
PullMove onNobody(PullMove move) =>
    (words: move.words, onYou: false, requestedAgain: false);

PullMove _yours(String words, {bool again = false}) =>
    (words: words, onYou: true, requestedAgain: again);

PullMove _theirs(String words) =>
    (words: words, onYou: false, requestedAgain: false);

/// Who's waited on when nobody spoke: the first login requested, else the
/// first team; null for neither.
String? _firstRequested(List<String> requested, List<String> teams) =>
    requested.isNotEmpty
    ? requested.first
    : teams.isNotEmpty
    ? '@${teams.first}'
    : null;

/// Whether [who] pushed since [review], as GitHub tells it (the library's
/// doc): a force push recorded after it, a commit dated after it, or a
/// head that isn't its commit, which no force push put there before it,
/// as a commit made before the review and pushed after it, which carries
/// the earlier date, leaves. A review on an earlier commit than the head
/// a force push put there before it stands, as one begun before that push
/// and submitted after it does.
bool _pushedSince(
  List<PullEvent> events,
  PullEvent review,
  String head,
  String who,
  String author,
  PullYou you,
) =>
    events.any(
      (event) =>
          _pushedBy(event, who, author, you) && event.at.isAfter(review.at),
    ) ||
    (review.commit != null &&
        review.commit != head &&
        !_headBefore(events, head, review));

/// Whether a force push put [head] there before [review] was submitted,
/// by the time GitHub recorded it.
bool _headBefore(List<PullEvent> events, String head, PullEvent review) =>
    events.any(
      (event) =>
          event.kind == PullEventKind.forcePushed &&
          event.commit == head &&
          !event.at.isAfter(review.at),
    );

/// Whether [event] is a push by [who]: a commit, yours when [you] wrote
/// it and else [author]'s, or a force push by its actor.
bool _pushedBy(PullEvent event, String who, String author, PullYou you) =>
    switch (event.kind) {
      PullEventKind.committed =>
        (you.wrote(event.name, event.email) ? you.login : author) == who,
      PullEventKind.forcePushed => event.who == who,
      _ => false,
    };

/// Whether [event] is a word of [who]'s: a review or a comment.
bool _spokeBy(PullEvent event, String who) =>
    (event.kind == PullEventKind.reviewed ||
        event.kind == PullEventKind.commented) &&
    event.who == who;

/// Someone else's PR, by github.md's ten cases, in order.
PullMove _anothers(
  String author,
  List<PullEvent> events,
  PullYou you,
  List<String> requested,
  List<String> teams,
  String head,
) {
  // With no login, no event is yours.
  final me = you.login;
  final reviews = [
    for (final event in events)
      if (me != null && event.kind == PullEventKind.reviewed && event.who == me)
        event,
  ];
  final commented = events.any(
    (event) =>
        me != null && event.kind == PullEventKind.commented && event.who == me,
  );
  final words = [
    for (final event in events)
      if (me != null &&
          (_spokeBy(event, me) || _pushedBy(event, me, author, you)))
        event,
  ];
  final last = words.isEmpty ? null : words.last;
  bool after(PullEvent event) => last == null || event.at.isAfter(last.at);
  final authorPushed = events.any(
    (event) => _pushedBy(event, author, author, you) && after(event),
  );
  final authorAnswered = events.any(
    (event) => _spokeBy(event, author) && after(event),
  );
  final askedOfYou = requested.contains(me);
  if (reviews.isNotEmpty) {
    final latest = reviews.last;
    // 1. A request for you came after your latest review.
    if (askedOfYou &&
        events.any(
          (event) =>
              event.kind == PullEventKind.requested &&
              event.who == me &&
              event.at.isAfter(latest.at),
        )) {
      return _yours('Review requested again', again: true);
    }
    // 4. The author pushed after your last word; or your latest review is
    // your last word and the head isn't its commit, nor yours, as a commit
    // made before your review and pushed after it, which carries the
    // earlier date, leaves it.
    final headYours = events.any(
      (event) =>
          event.commit == head &&
          ((event.kind == PullEventKind.committed &&
                  you.wrote(event.name, event.email)) ||
              (event.kind == PullEventKind.forcePushed && event.who == me)),
    );
    if (authorPushed ||
        (identical(last, latest) &&
            latest.commit != null &&
            latest.commit != head &&
            !headYours &&
            !_headBefore(events, head, latest))) {
      return _yours('Updated since your review');
    }
    // 5. The author commented or reviewed after your last word.
    if (authorAnswered) return _yours('Answered since your review');
    // 6. Your latest verdict approves, and nothing came since.
    final verdict = reviews.lastWhere(
      (review) =>
          review.state == 'approved' || review.state == 'changes_requested',
      orElse: () => latest,
    );
    if (verdict.state == 'approved') return _theirs(_approved);
    // 7. You reviewed, and nothing came since.
    return _theirs('Waiting on $author');
  }
  // 2. You're requested and haven't reviewed.
  if (askedOfYou) return _yours('Review requested');
  // 3. Only a team is requested, and you haven't reviewed.
  if (requested.isEmpty && teams.isNotEmpty) {
    return _yours('Review requested · @${teams.first}');
  }
  if (commented) {
    // 8. You only commented, and the author pushed or answered since.
    if (authorPushed || authorAnswered) {
      return _yours('Answered since your comment');
    }
    // 9. You only commented, and nothing came since.
    return _theirs('Waiting on $author');
  }
  // 10. You never spoke: the last human reviewer or commenter but the
  // author, waited on once the author answered them.
  final others = [
    for (final event in events)
      if ((event.kind == PullEventKind.reviewed ||
              event.kind == PullEventKind.commented) &&
          event.who != author)
        event,
  ];
  if (others.isNotEmpty) {
    final reviewer = others.last;
    final answered = events.any(
      (event) => _spokeBy(event, author) && event.at.isAfter(reviewer.at),
    );
    return _theirs('Waiting on ${answered ? reviewer.who : author}');
  }
  return switch (_firstRequested(requested, teams)) {
    final waited? => _theirs('Waiting on $waited'),
    null => _theirs('No reviewer'),
  };
}

/// Your own PR, from the reviewers' side, [me] your login: Changes
/// requested is your move, until you push after it ([_pushedSince]).
PullMove _yourOwn(
  List<PullEvent> events,
  PullYou you,
  String me,
  List<String> requested,
  List<String> teams,
  String head,
) {
  final verdicts = [
    for (final event in events)
      if (event.kind == PullEventKind.reviewed &&
          event.who != me &&
          (event.state == 'approved' || event.state == 'changes_requested'))
        event,
  ];
  if (verdicts.isNotEmpty) {
    final latest = verdicts.last;
    if (latest.state == 'changes_requested') {
      // Every commit on your own PR is yours: yours by name or email, and
      // else its author's, you.
      if (!_pushedSince(events, latest, head, me, me, you)) {
        return _yours('Changes requested');
      }
    } else {
      return _theirs('$_approved · ${latest.who}');
    }
  }
  return switch (_firstRequested(requested, teams)) {
    final waited? => _theirs('Waiting on $waited'),
    null => _theirs('No reviewer'),
  };
}
