part of 'decision_service.dart';

/// A PR's own parts of its review (S258; review.md, Round 4: "A PR only
/// adds its own parts: Conversation, GitHub's threads and Post review"):
/// what gh reads of it beside its code, your drafts for GitHub in its
/// page's thread, and Post review, which sends them.
///
/// **Reads.** While a device follows a PR's review, each read of its PR
/// ([ReviewService._pullHead]) reads its Conversation, GitHub's threads on
/// its lines and your review begun on GitHub again, through gh's
/// conditional reads (S60): the timeline (`issues/{n}/timeline`), the
/// review comments (`pulls/{n}/comments`) and the reviews
/// (`pulls/{n}/reviews`), with your pending review's comments. An
/// unchanged PR costs a 304 for each, and tells nothing. A thread's
/// resolved state isn't in REST: it's read through GraphQL
/// ([pullThreadsQuery]), with how the PR stands (S1006; [_PullActs]), only
/// after a read of the comments that changed, or as the PR itself moved, never
/// on a 304. A thread carries its lines' text where it was
/// written, read once, as it's first read, in the review's clone or its
/// first comment's hunk (S323; [_PullGitHub._withTexts]). A force push
/// carries the commits it replaced (S374; [_PullGitHub._replacedIn]):
/// GraphQL names its old head and its new one
/// (`HeadRefForcePushedEvent`), which REST's timeline doesn't, and a
/// compare of the two, read conditionally a page at a time, lists them;
/// once read, a force push's are kept, as they never change. What moved is
/// told to every device as a
/// [ReviewEventKind.github] event; a snapshot carries what was read last.
///
/// **Drafts.** GitHub's threads are read, never written into the page's
/// thread: your talk in one is a note of its own there, carrying the
/// thread's first comment's id, `github`. Draft comment is your note or
/// write marked `draft`, which goes to the agent as your notes go, and
/// names the call it answers with, `ruddr note draft`. Its draft, or your
/// edit of it, is an entry of the page's thread, `draft`, the latest of a
/// thread its draft until a `discard` or a `posted` takes it. A draft
/// stands in a GitHub thread, as a reply; in a note of yours on lines, as
/// a comment on them; or in your review's summary's thread
/// ([reviewSummaryPath]). A comment you write on lines (S516) begins a
/// note on them with no words of yours, your draft in its thread. Nothing
/// reaches GitHub until Post review (review.md, Page 4's rules), but Add
/// single comment, which is its comment's Post. Your comment in its
/// Conversation is no part of your review: it's kept and posted as an issue's
/// reply is (A784; [_IssueGlances]).
///
/// **Post review** (github.md, What Post sends; Post shows what leaves),
/// only on your click in the app: its sheet ([sheet]) reads your pending
/// review, its comments and the compare again as it opens, and [post]
/// reads them once more, sending nothing when they moved. It sends, in the
/// sheet's order, your review begun on GitHub, submitted with your summary
/// and verdict (`reviews/{id}/events`), or else the one drafted here, with
/// its comments on lines, on the newest commit one of them was written on
/// (`pulls/{n}/reviews`); then each reply, by file and line
/// (`comments/{id}/replies`). With a review begun on GitHub, your drafts
/// on lines here wait for your next Post review: GitHub takes one pending
/// review a person, and no REST call adds to it. Add single comment
/// ([commentOnLinesNow]) sends one comment on lines alone
/// (`pulls/{n}/comments`), one at a time with Post's writes.
final class _PullGitHub {
  _PullGitHub(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  PageService get _pages => _reviews._pages;

  /// Each PR's review's PR, as its last read took it, by its page's id.
  final _pulls = <int, _Pull>{};

  /// Each PR's review's own parts, as last read, by its page's id.
  final _read = <int, ReviewGitHub>{};

  /// How each GitHub thread of a PR stands, resolved or not, by its first
  /// comment's id, as GraphQL last read it, or answered your ✓ on it (S1006),
  /// and when that was ([_PullActs.asks]), by the PR's key
  /// ([_PullActs._keyOf]): each project's review of it shows the same.
  final _threads = <String, Map<int, ({int came, ThreadStands stands})>>{};

  /// When each review's PR had last moved, by its `updated_at`, as GraphQL last
  /// read its threads and how it stands, by the review's page's id.
  final _threadsAt = <int, String?>{};

  /// Your ✓s on each of a PR's threads, and its openings again, one after
  /// another, whichever review of the PR they come from.
  final _threadMoves = KeyedSerial<({String pull, int thread})>(
    'a thread\'s ✓ on GitHub',
  );

  /// The reviews whose comments a read found changed since GraphQL last
  /// read their threads' resolved state, by their pages' ids, each with
  /// how many such reads there were: a read that failed before GraphQL
  /// answered leaves its read owed (S258's review), as the next read of
  /// the comments is a 304.
  final _resolvedDue = <int, int>{};

  /// The commits each force push of a PR's review replaced, by its event's
  /// node id, by the review's page's id, as read once ([_replacedIn]):
  /// null for one whose old head GitHub no longer holds.
  final _replaced = <int, Map<String, List<ReviewBlameCommit>?>>{};

  /// The reviews whose last read came before their code did (S875), by their
  /// pages' ids: what it took from their threads' hunks alone is read again.
  final _beforeCode = <int>{};

  /// Each review's reads of GitHub, one after another, by its page's id.
  final _reads = <int, Future<void>>{};

  /// The reviews whose read waits to start, by their pages' ids.
  final _queued = <int>{};

  /// The Posts under way, by their reviews' pages' ids.
  final _posting = <int, Future<ReviewPosted>>{};

  /// Each review's writes to GitHub, its Posts and its single comments
  /// (S516), one after another, by its page's id: a draft one sends is
  /// never sent by the other too.
  final _writes = KeyedSerial<int>('posts to GitHub');

  /// The writes of Posts whose answer was lost, unconfirmed ([_send]), by
  /// their reviews' pages' ids, looked for by the review's next sheet
  /// before it offers their drafts again ([_settle]), as an issue's reply
  /// is (S569).
  final _unanswered = UnansweredWrites<int, _Sent, _Wrote>();

  /// The comments of yours that a read of a PR's comments hasn't shown yet,
  /// by their ids, once one lacked them ([_namedAmong]).
  final _missed = <int>{};

  /// What you posted in the Conversation of each review read now, by its page's
  /// id, since that read began, for it to take in, as GitHub may have answered
  /// it before ([commented]; S986's rule for an issue's).
  final _postedMeanwhile = <int, List<ReviewTalk>>{};

  /// Review [pageId]'s PR's own parts, as last read; null before a read.
  ReviewGitHub? readOf(int pageId) => _read[pageId];

  /// Keeps [pull], review [pageId]'s PR as its read took it.
  void took(int pageId, _Pull pull) => _pulls[pageId] = pull;

  /// Reads review [pageId]'s PR's own parts again, after the read under
  /// way, once for all asked meanwhile ([_readNow]).
  void read(int pageId) {
    if (_reviews._closed || !_queued.add(pageId)) return;
    final before = _reads[pageId] ?? Future<void>.value();
    _reads[pageId] = before.then((_) async {
      _queued.remove(pageId);
      if (_reviews._closed) return;
      try {
        await _readNow(pageId);
      } on Object catch (error) {
        _decisions._log('review $pageId: GitHub\'s parts not read: $error');
      }
    });
  }

  /// The reads under way, waited for as the reviews close.
  Future<void> close() => Future.wait(_reads.values);

  /// You posted [comment], as GitHub's API gives it, on PR [key] (A784): it's in
  /// the Conversation of each project's review of it at once, on every device,
  /// and stays until a read asked after it has come.
  void commented(_IssueKey key, Map<String, Object?> comment) {
    final said = _commentedIn(comment);
    if (said == null) return;
    for (final MapEntry(key: pageId, value: pull) in _pulls.entries) {
      final (:owner, :repository, :number, url: _) = pull.address;
      if (number != key.number ||
          '$owner/$repository'.toLowerCase() != key.repository) {
        continue;
      }
      _postedMeanwhile[pageId]?.add(said);
      final read = _read[pageId];
      if (read == null || _reviews._isClosed(pageId)) continue;
      final now = _read[pageId] = _withPosted(read, [said]);
      _reviews._tell(
        pageId,
        ReviewEvent(kind: ReviewEventKind.github, github: now),
      );
    }
  }

  /// [read] with each of [posted], yours, last in its Conversation, but one it
  /// holds already, by the comment its address names, a PR's and an issue's
  /// alike.
  static ReviewGitHub _withPosted(
    ReviewGitHub read,
    List<ReviewTalk> posted,
  ) {
    String? namedIn(ReviewTalk item) => item.url?.split('#').last;
    final held = {for (final item in read.talk) namedIn(item)};
    return read.copyWith(
      talk: [
        ...read.talk,
        for (final said in posted)
          if (!held.contains(namedIn(said))) said,
      ],
    );
  }

  /// Reads review [pageId]'s Conversation, GitHub's threads on its lines
  /// and your review begun on GitHub, each conditionally, with your login
  /// (S304), and tells every device once any moved. A thread's resolved
  /// state is read again only after a read of the comments that changed, or
  /// once the PR moved.
  /// None of a closed review's, its PR's a click away on GitHub (S291,
  /// review/p7 A): a read under way as it closes tells nothing.
  Future<void> _readNow(int pageId) async {
    final github = _decisions.github;
    final row = _reviews._rows[pageId];
    final pull = _pulls[pageId];
    if (github == null ||
        row == null ||
        row.source != ReviewSource.pr ||
        row.closed != null ||
        pull == null) {
      return;
    }
    final address = pull.address;
    final repository = '/repos/${address.owner}/${address.repository}';
    final number = address.number;
    final posted = _postedMeanwhile[pageId] = <ReviewTalk>[];
    final ReviewGitHub now;
    try {
      final asked = _reviews._acts.asks();
      final timeline = await github.readPages(
        '$repository/issues/$number/timeline?per_page=100',
      );
      final comments = await _commentsOf(github, pageId, address);
      await _nameComments(pageId, comments.items);
      final (:pending, yours: _) = await _pendingOf(github, address);
      final login = await github.login();
      // Whose move it is, on its card and its row in Work (S1022).
      await _reviews._known.timelineRead(
        pageId,
        pull,
        timeline,
        asked: asked,
        login: login,
      );
      final due = _resolvedDue[pageId];
      if (due != null || _threadsAt[pageId] != pull.updatedAt) {
        try {
          await _readThreads(
            pageId,
            github,
            address,
            timeline: timeline.items,
          );
          _threadsAt[pageId] = pull.updatedAt;
          // A read of the comments that changed meanwhile owes one more.
          if (_resolvedDue[pageId] == due) _resolvedDue.remove(pageId);
        } on GitHubException catch (error) {
          _decisions._log(
            'review $pageId: GitHub\'s resolved threads not read: '
            '${error.message}',
          );
        }
      }
      // Its code may come after it (S875): what its clone alone tells, a
      // force push's units and its threads' lines, is read once it's there.
      final codeIn = !ReviewService._awaitsCode(row);
      final readBefore = codeIn && _beforeCode.remove(pageId)
          ? null
          : _read[pageId];
      if (!codeIn) _beforeCode.add(pageId);
      final replaced = codeIn
          ? await _replacedIn(
              github,
              pageId,
              row.folder,
              address,
              timeline.items,
            )
          : const <String, List<ReviewBlameCommit>?>{};
      final threads = await _namedNow(
        pageId,
        await _withTexts(
          codeIn ? row.folder : null,
          _threadsOf(
            comments.items,
            pendingId: pending?.id,
          ),
          comments: comments.items,
          before: readBefore,
        ),
        codeIn: codeIn,
      );
      now = _withPosted(
        ReviewGitHub(
          talk: _talkOf(
            pull.description,
            timeline.items,
            comments.items,
            replaced: replaced,
          ),
          threads: threads,
          pending: pending,
          login: login,
        ),
        posted,
      );
    } on GitHubException catch (error) {
      _decisions._log(
        'review $pageId: GitHub\'s parts not read: ${error.message}',
      );
      return;
    }
    _keep(pageId, now);
  }

  /// Keeps [read], what was read of review [pageId]'s PR, each thread as it
  /// stands now, your ✓ on one since that read began among them, and tells
  /// every device once any of it moved.
  void _keep(int pageId, ReviewGitHub read) {
    final threads = switch (_pulls[pageId]) {
      final pull? => _threads[_PullActs._keyOf(pull.address)],
      null => null,
    };
    final now = read.copyWith(
      threads: [
        for (final thread in read.threads)
          switch (threads?[thread.id]?.stands) {
            final stands? => thread.copyWith(
              resolved: stands.resolved,
              resolvedBy: stands.by,
              canMove: stands.canMove,
            ),
            null => thread,
          },
      ],
    );
    final before = _read[pageId];
    if (before != null &&
        jsonEncode(before.toJson()) == jsonEncode(now.toJson())) {
      return;
    }
    _read[pageId] = now;
    if (_reviews._closed || _reviews._isClosed(pageId)) return;
    _reviews._tell(
      pageId,
      ReviewEvent(kind: ReviewEventKind.github, github: now),
    );
  }

  /// The review comments of review [pageId]'s PR at [address], read
  /// conditionally; one that changed owes a read of their threads'
  /// resolved state ([_resolvedDue]).
  Future<GitHubPages> _commentsOf(
    GitHubClient github,
    int pageId,
    _PullAddress address,
  ) async {
    final comments = await github.readPages(
      '/repos/${address.owner}/${address.repository}/pulls/${address.number}'
      '/comments?per_page=100',
    );
    if (comments.changed) {
      _resolvedDue[pageId] = (_resolvedDue[pageId] ?? 0) + 1;
    }
    return comments;
  }

  /// Your review of the PR at [address] begun on GitHub and not
  /// submitted, with its comments, null for none; and the ids of all your
  /// reviews of it, which a review Post sends is found apart from
  /// ([_found]). Its PR's row takes what it read ([_PullLanes.pendingRead]).
  Future<({ReviewPending? pending, Set<int> yours})> _pendingOf(
    GitHubClient github,
    _PullAddress address,
  ) async {
    final repository = '/repos/${address.owner}/${address.repository}';
    final reviews = await github.readPages(
      '$repository/pulls/${address.number}/reviews?per_page=100',
    );
    final login = (await github.login()).toLowerCase();
    final yours = {
      for (final review in reviews.items)
        if (review case {
          'id': final int id,
          'user': {'login': final String by},
        } when by.toLowerCase() == login)
          id,
    };
    for (final review in reviews.items.whereType<Map<String, Object?>>()) {
      if (review case {
        'id': final int id,
        'state': 'PENDING',
        'user': {'login': final String by},
      } when by.toLowerCase() == login) {
        final comments = await github.readPages(
          '$repository/pulls/${address.number}/reviews/$id/comments'
          '?per_page=100',
        );
        final pending = ReviewPending(
          id: id,
          commit: '${review['commit_id'] ?? ''}',
          body: _words(review['body']),
          comments: [
            for (final comment
                in comments.items.whereType<Map<String, Object?>>())
              if (comment case {
                'id': final int id,
                'path': final String path,
              })
                ReviewPostComment(
                  id: id,
                  path: path,
                  line: _int(comment['line']) ?? _int(comment['original_line']),
                  startLine:
                      _int(comment['start_line']) ??
                      _int(comment['original_start_line']),
                  side: _sideOf(comment['side']),
                  body: '${comment['body'] ?? ''}',
                ),
          ],
        );
        _reviews._lanes.pendingRead(
          address,
          pending: true,
          comments: pending.comments.length,
        );
        return (pending: pending, yours: yours);
      }
    }
    _reviews._lanes.pendingRead(address, pending: false);
    return (pending: null, yours: yours);
  }

  /// Reads through GraphQL how each review thread of review [pageId]'s PR at
  /// [address] stands, every page, and how the PR does ([_PullActs.read]), by
  /// its [timeline] where that's been read. Your ✓ on one that GitHub answered
  /// since the question began stands, and so does what another review of the PR
  /// asked after it.
  Future<void> _readThreads(
    int pageId,
    GitHubClient github,
    _PullAddress address, {
    List<Object?>? timeline,
  }) async {
    final login = await github.login();
    final asked = _reviews._acts.asks();
    final found = <int, ThreadStands>{};
    Map<String, Object?>? pull;
    String? after;
    do {
      final data = await github.graphql(
        pullThreadsQuery,
        variables: {..._PullActs._named(address), 'after': after},
      );
      pull = pullIn(data);
      final page = threadsIn(data);
      found.addAll(page.threads);
      after = page.after;
    } while (after != null);
    final key = _PullActs._keyOf(address);
    _threads[key] = {
      for (final MapEntry(key: id, value: stands) in found.entries)
        id: (came: asked, stands: stands),
      for (final MapEntry(key: id, value: held)
          in (_threads[key] ?? const {}).entries)
        if (held.came > asked) id: held,
    };
    if (pull != null) {
      _reviews._acts.read(
        pageId,
        address,
        await _reviews._acts._standsAs(
          address,
          pull,
          login: login,
          timeline: timeline,
        ),
        asked: asked,
      );
    }
  }

  /// The query of force pushes' old heads and new ones, by their events'
  /// node ids (S374), which REST's timeline gives as `node_id`.
  static const _forcePushesQuery = r'''
query($ids: [ID!]!) {
  nodes(ids: $ids) {
    ... on HeadRefForcePushedEvent { id beforeCommit { oid } afterCommit { oid } }
  }
}''';

  /// The commits each force push among review [pageId]'s [timeline]
  /// replaced, by its event's node id (S374): those its old head held that
  /// its new one doesn't, as GitHub's compare of its new head with its old
  /// one lists them, oldest first ([_replacedBetween]), each with the units
  /// that landed it as its review's clone [folder] tells you. GraphQL names
  /// both heads, for those not read yet, a hundred a query, its nodes in
  /// their ids' order, null for one it can't resolve. Kept once read: a
  /// force push's never change. One GraphQL can't resolve or gives no old
  /// head for, or whose old head GitHub no longer holds, has none. A read
  /// that fails leaves those it didn't read for the review's next read.
  Future<Map<String, List<ReviewBlameCommit>?>> _replacedIn(
    GitHubClient github,
    int pageId,
    String folder,
    _PullAddress address,
    List<Object?> timeline,
  ) async {
    final known = _replaced[pageId] ??= {};
    final asked = [
      for (final event in timeline)
        if (event case {
          'event': 'head_ref_force_pushed',
          'node_id': final String id,
        } when !known.containsKey(id))
          id,
    ];
    try {
      for (var from = 0; from < asked.length; from += 100) {
        final ids = asked.skip(from).take(100).toList();
        final data = await github.graphql(
          _forcePushesQuery,
          variables: {'ids': ids},
          nullsMissing: true,
        );
        final nodes = data['nodes'] as List? ?? const [];
        for (final (at, id) in ids.indexed) {
          known[id] = switch (at < nodes.length ? nodes[at] : null) {
            {
              'beforeCommit': {'oid': final String before},
              'afterCommit': {'oid': final String after},
            } =>
              await _replacedBetween(
                github,
                address,
                folder,
                after: after,
                before: before,
              ),
            _ => null,
          };
        }
      }
    } on GitHubException catch (error) {
      _decisions._log(
        'review $pageId: a force push\'s replaced commits not read: '
        '${error.message}',
      );
    }
    return known;
  }

  /// The commits [before], a force push's old head, holds that [after],
  /// its new one, doesn't, oldest first, as GitHub's compare of [after]
  /// with [before] lists them, every page (S374): each with its subject,
  /// its author and when they wrote it, and the units that landed it, you
  /// or another, as your email in the review's clone [folder] tells; null
  /// when GitHub no longer holds [before] (404).
  ///
  /// Throws [GitHubException] for any other failure.
  Future<List<ReviewBlameCommit>?> _replacedBetween(
    GitHubClient github,
    _PullAddress address,
    String folder, {
    required String after,
    required String before,
  }) async {
    final GitHubPages pages;
    try {
      pages = await github.readPages(
        '/repos/${address.owner}/${address.repository}/compare/'
        '$after...$before?per_page=100',
        listOf: 'commits',
      );
    } on GitHubException catch (error) {
      if (error.status == HttpStatus.notFound) return null;
      rethrow;
    }
    final commits = [
      for (final item in pages.items) ?ReviewService.gitHubCommitOf(item),
    ];
    final landed =
        await _decisions.teamUnits?.landedIn({
          for (final commit in commits) commit.sha,
        }) ??
        const {};
    final you = landed.isEmpty ? null : await _reviews._git.userEmail(folder);
    return [
      for (final commit in commits)
        ReviewBlameCommit(
          sha: commit.sha,
          author: commit.author,
          at: commit.at,
          subject: commit.subject,
          landed: switch (landed[commit.sha]) {
            final units? when units.isNotEmpty => [
              for (final (:unit, patch: _) in units)
                reviewLandedOf(unit, email: commit.email, you: you),
            ],
            _ => null,
          },
        ),
    ];
  }

  /// A PR's Conversation (review.md, Round 4): its [description] first,
  /// then each comment, submitted review, run of commits pushed and force
  /// push of its [timeline], in its order, a force push with the commits
  /// it [replaced], by its event's node id (S374); a review's threads are
  /// those [comments] whose comments it holds, and its own comments those
  /// ([ReviewTalk.comments]).
  static List<ReviewTalk> _talkOf(
    _PullDescription description,
    List<Object?> timeline,
    List<Object?> comments, {
    Map<String, List<ReviewBlameCommit>?> replaced = const {},
  }) {
    final threadsOf = <int, List<int>>{};
    final commentsOf = <int, List<int>>{};
    for (final comment in comments.whereType<Map<String, Object?>>()) {
      final id = _int(comment['id']);
      final review = _int(comment['pull_request_review_id']);
      if (id == null || review == null) continue;
      final root = _int(comment['in_reply_to_id']) ?? id;
      final held = threadsOf[review] ??= [];
      if (!held.contains(root)) held.add(root);
      (commentsOf[review] ??= []).add(id);
    }
    final talk = <ReviewTalk>[
      if (description.at case final at?)
        ReviewTalk(
          kind: ReviewTalkKind.description,
          who: description.who,
          avatarUrl: description.avatarUrl,
          at: at,
          body: _words(description.body),
          url: description.url,
        ),
    ];
    for (final event in timeline.whereType<Map<String, Object?>>()) {
      switch (event['event']) {
        case 'committed':
          final sha = event['sha'];
          if (sha is! String) continue;
          final last = talk.lastOrNull;
          if (last != null && last.kind == ReviewTalkKind.push) {
            talk.last = last.copyWith(commits: [...?last.commits, sha]);
            continue;
          }
          final at = _timeOf(event['committer']) ?? _timeOf(event['author']);
          if (at == null) continue;
          talk.add(
            ReviewTalk(
              kind: ReviewTalkKind.push,
              who: switch (event['author']) {
                {'name': final String name} => name,
                _ => null,
              },
              at: at,
              commits: [sha],
            ),
          );
        case 'commented':
          if (_commentedIn(event) case final said?) talk.add(said);
        case 'reviewed':
          // A pending review isn't submitted, and only its author sees it
          // (github.md, Whose move): it's [ReviewGitHub.pending].
          final at = _time(event['submitted_at']);
          final word = '${event['state'] ?? ''}'.toLowerCase();
          if (at == null || word == 'pending') continue;
          final id = _int(event['id']);
          talk.add(
            ReviewTalk(
              kind: ReviewTalkKind.review,
              who: _loginOf(event['user']),
              avatarUrl: _avatarOf(event['user']),
              at: at,
              body: _words(event['body']),
              state: reviewSaid(word),
              stateWord: word,
              url: event['html_url'] as String?,
              threads: [...?threadsOf[id]],
              comments: [...?commentsOf[id]],
            ),
          );
        case 'head_ref_force_pushed':
          final at = _time(event['created_at']);
          if (at == null) continue;
          talk.add(
            ReviewTalk(
              kind: ReviewTalkKind.forcePush,
              who: _loginOf(event['actor']),
              avatarUrl: _avatarOf(event['actor']),
              at: at,
              commits: [
                if (event['commit_id'] case final String sha) sha,
              ],
              replaced: switch (event['node_id']) {
                final String id => replaced[id],
                _ => null,
              },
            ),
          );
      }
    }
    return talk;
  }

  /// [comment] on a PR's Conversation, as its timeline and GitHub's API both
  /// give one; null for one with no time.
  static ReviewTalk? _commentedIn(Map<String, Object?> comment) =>
      switch (_time(comment['created_at'])) {
        final at? => ReviewTalk(
          kind: ReviewTalkKind.comment,
          who: _loginOf(comment['user']),
          avatarUrl: _avatarOf(comment['user']),
          at: at,
          body: _words(comment['body']),
          url: comment['html_url'] as String?,
        ),
        null => null,
      };

  /// GitHub's threads on a PR's lines, of its review [comments]: each
  /// first comment with its replies, in the order GitHub lists the first
  /// comments, those of your review that waits on GitHub, [pendingId], aside.
  /// Whether each is resolved is GraphQL's to say ([_keep]).
  static List<ReviewGitHubThread> _threadsOf(
    List<Object?> comments, {
    required int? pendingId,
  }) {
    final byRoot = <int, List<Map<String, Object?>>>{};
    for (final comment in comments.whereType<Map<String, Object?>>()) {
      final id = _int(comment['id']);
      if (id == null || comment['path'] is! String) continue;
      final review = _int(comment['pull_request_review_id']);
      if (pendingId != null && review == pendingId) continue;
      (byRoot[_int(comment['in_reply_to_id']) ?? id] ??= []).add(comment);
    }
    return [
      for (final MapEntry(key: id, value: held) in byRoot.entries)
        if (held.firstWhere(
              (comment) => comment['id'] == id,
              orElse: () => held.first,
            )
            case final first)
          ReviewGitHubThread(
            id: id,
            path: first['path'] as String,
            line: _int(first['line']),
            startLine: _int(first['start_line']),
            originalLine: _int(first['original_line']),
            originalStartLine: _int(first['original_start_line']),
            side: _sideOf(first['side']),
            commit:
                '${first['original_commit_id'] ?? first['commit_id'] ?? ''}',
            outdated: first['subject_type'] != 'file' && first['line'] == null,
            resolved: false,
            comments: [
              for (final comment in held)
                ReviewGitHubComment(
                  id: comment['id'] as int,
                  who: _loginOf(comment['user']) ?? '',
                  avatarUrl: _avatarOf(comment['user']),
                  at:
                      _time(comment['created_at']) ??
                      DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
                  body: '${comment['body'] ?? ''}',
                  url: comment['html_url'] as String?,
                ),
            ],
          ),
    ];
  }

  /// [threads] of a PR's review whose clone is [folder], null while its code
  /// isn't in, each with its
  /// lines' text where it was written (S323; [ReviewGitHubThread.text]),
  /// its first comment's hunk among [comments]. A thread [before] held,
  /// the review's last read, keeps the text read then: a comment's lines,
  /// its commit and its hunk never change on GitHub, so only a new
  /// thread's are read.
  Future<List<ReviewGitHubThread>> _withTexts(
    String? folder,
    List<ReviewGitHubThread> threads, {
    required List<Object?> comments,
    required ReviewGitHub? before,
  }) async {
    final known = {
      for (final thread in before?.threads ?? const <ReviewGitHubThread>[])
        thread.id: thread.text,
    };
    final hunks = {
      for (final comment in comments.whereType<Map<String, Object?>>())
        if ((_int(comment['id']), comment['diff_hunk']) case (
          final int id,
          final String hunk,
        ))
          id: hunk,
    };
    return [
      for (final thread in threads)
        thread.copyWith(
          text: known.containsKey(thread.id)
              ? known[thread.id]
              : await _textOf(folder, thread, hunks[thread.id]),
        ),
    ];
  }

  /// [threads] of review [pageId]'s PR, each by its file's name at the review's
  /// head (A730): GitHub can call it by the one it had at the commit it was
  /// written on, or at the base, which a push has renamed since. GitHub's name
  /// stays for one git finds no other for, and while the code isn't in, as
  /// [codeIn] says.
  Future<List<ReviewGitHubThread>> _namedNow(
    int pageId,
    List<ReviewGitHubThread> threads, {
    required bool codeIn,
  }) async {
    final row = _reviews._rows[pageId];
    if (!codeIn || threads.isEmpty || row == null) return threads;
    final source = _reviews._sourcesOf(pageId).firstOrNull;
    if (source == null) return threads;
    final files = await _filesBetween(source, row.base, source.at);
    final here = {
      for (final file in files)
        if (file.status != 'D') file.path,
    };
    final ofBase = _renamedIn(files);
    // By the commit a thread was written on: what's renamed from it to the
    // head.
    final since = <String, Map<String, String>>{};
    final named = <ReviewGitHubThread>[];
    for (final thread in threads) {
      final path = thread.path;
      if (here.contains(path)) {
        named.add(thread);
        continue;
      }
      final renamed = since[thread.commit] ??= switch (await _reviews._git
          .commitOf(source.folder, thread.commit)) {
        final at? => _renamedIn(await _filesBetween(source, at, source.at)),
        null => const {},
      };
      named.add(thread.copyWith(path: renamed[path] ?? ofBase[path] ?? path));
    }
    return named;
  }

  /// [thread]'s lines' text where it was written, in the review's clone
  /// [folder]: on the head's side, its lines at its commit. On the base's
  /// side, they're its [hunk]'s, GitHub's own record of them: GitHub names
  /// no commit for them, the base its diff had then, which a retarget has
  /// moved since. The head's are its hunk's too when the clone lacks its
  /// commit, as after a force push, whose replaced commits no ref the
  /// clone fetches holds. Null for a thread on the whole file, or one
  /// neither holds.
  Future<String?> _textOf(
    String? folder,
    ReviewGitHubThread thread,
    String? hunk,
  ) async {
    final last = thread.originalLine;
    if (last == null) return null;
    final first = thread.originalStartLine ?? last;
    if (folder != null && thread.side != ReviewSide.base) {
      final git = _reviews._git;
      if (await git.commitOf(folder, thread.commit) case final at?) {
        if (await git.show(folder, at, thread.path) case final text?) {
          final lines = ReviewService._linesIn(text);
          if (first >= 1 && first <= last && last <= lines.length) {
            return lines.sublist(first - 1, last).join('\n');
          }
        }
      }
    }
    return hunk == null ? null : _hunkLinesOf(hunk, thread.side, first, last);
  }

  /// Lines [first] to [last] on [side] of GitHub's [hunk] of a comment
  /// (`diff_hunk`), as its diff numbers them ([hunksIn]): the head's its
  /// context and added lines, the base's its context and removed ones.
  /// Null for a hunk without them all.
  static String? _hunkLinesOf(
    String hunk,
    ReviewSide side,
    int first,
    int last,
  ) {
    final lines = [
      for (final each in hunksIn(hunk))
        for (final line in each.lines)
          if ((side == ReviewSide.base ? line.oldLine : line.newLine)
              case final number? when number >= first && number <= last)
            line.text,
    ];
    return lines.length == last - first + 1 ? lines.join('\n') : null;
  }

  /// Your note in GitHub's thread [thread] of review [pageId] (S258;
  /// review.md, Round 2: "What you and the agent say in it stays here,
  /// under the comments"): your words in the note that stands in it, or,
  /// your first there, a note of its own, on its file and lines, quoting
  /// its comments for the agent. With [draft], it's Draft comment: it asks
  /// the agent for your reply, which waits as a draft until Post review.
  /// Returns its entry. Its [sendId] is taken once, as a page's note's is
  /// (S491; [PageService.note]): a send of one it took is answered with
  /// that entry, though the server started again since, or GitHub's thread
  /// went, so that it reads no such thread.
  ///
  /// Throws [AgentException]: `notFound` for no such review, or no such
  /// GitHub thread of it as last read; `invalid` for a review of no PR,
  /// blank [text] with no image and no draft asked, an image or a chip
  /// refused, or a page its agent dropped.
  Future<PageEntry> noteOnThread(
    int pageId,
    int thread,
    String text, {
    required bool draft,
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    if (text.trim().isEmpty && images.isEmpty && !draft) {
      throw DecisionService._invalid('a note needs its text');
    }
    _decisions._checkImages(images);
    MessageChips.refuseCommands(chips);
    await _decisions._read.future;
    _pullReviewOf(pageId);
    return _decisions._write(() async {
      final page = await _pages._pageById(pageId);
      final threadNow = await _pages._threadOf(page);
      if (entrySentAs(threadNow, sendId) case final sent?) {
        return PageService._entryOf(sent);
      }
      final row = PageService._undropped(page, unsent: 'note');
      final on = _threadRead(pageId, thread);
      final standing = _standingIn(threadNow, thread);
      final yours = _pages._yours(row, text, chips);
      final id = 'n${nextEntryNumber(threadNow)}';
      if (standing != null) {
        return _pages._addWithImages(row, images, {
          'kind': 'write',
          'id': id,
          'note': standing,
          if (draft) 'draft': true,
          ...yours,
          'sendId': ?sendId,
        });
      }
      return _pages._addWithImages(row, images, {
        ..._begun(on, id),
        if (draft) 'draft': true,
        ...yours,
        'sendId': ?sendId,
      });
    });
  }

  /// Resolve on GitHub's thread [thread] of review [pageId] (S304;
  /// review.md, A GitHub thread: "Resolve resolves it here and leaves
  /// GitHub's thread as it is"): your resolve, as [PageService.resolveYours]
  /// makes it, of your note that stands in it, in one write; with none
  /// there, of the note it first begins there with no words of yours, as
  /// [noteOnThread] begins one. That note gives its agent nothing
  /// ([PageService._givesNothing]): no agent is woken or told, Send notes
  /// never sends it, and GitHub gets nothing. Returns the resolve's entry.
  /// Its [sendId] is taken once, as [noteOnThread]'s is (S714).
  ///
  /// Throws [AgentException]: `notFound` for no such review, or no such
  /// GitHub thread of it as last read; `invalid` for a review of no PR, a
  /// note there resolved already, or a page its agent dropped.
  Future<PageEntry> resolveHere(
    int pageId,
    int thread, {
    String? sendId,
  }) async {
    await _decisions._read.future;
    _pullReviewOf(pageId);
    return _decisions._write(() async {
      final page = await _pages._pageById(pageId);
      final threadNow = await _pages._threadOf(page);
      if (entrySentAs(threadNow, sendId) case final sent?) {
        return PageService._entryOf(sent);
      }
      final row = PageService._undropped(page);
      final on = _threadRead(pageId, thread);
      if (_standingIn(threadNow, thread) case final note?) {
        return _pages._addToThread(row, {
          ...PageService._yourResolveOf(row, threadNow, note),
          'sendId': ?sendId,
        });
      }
      final id = 'n${nextEntryNumber(threadNow)}';
      final begun = {..._begun(on, id), 'text': ''};
      final resolve = {
        ...PageService._yourResolveOf(row, [...threadNow, begun], id),
        'sendId': ?sendId,
      };
      return (await _pages._addAllToThread(row, [begun, resolve])).last;
    });
  }

  /// ✓ on GitHub's thread [thread] of review [pageId], on GitHub, as you, or
  /// with [resolved] false its opening again (S1006; review.md, *✓ on a GitHub
  /// thread resolves it on GitHub too*). Once GitHub answers, every device is
  /// told how it stands there, in each project's review of the PR, and your talk
  /// in it here follows ([_talkMoves]) where it stands as you asked, unless
  /// [onGitHubAlone] (A787). One that stands so already, as someone resolved it
  /// there first, or as GitHub took a ✓ whose answer was lost, is done too.
  /// Returns the thread as it stands then.
  ///
  /// Throws [AgentException]: `notFound` for no such review, or no such thread
  /// as last read; `invalid` for a review of no PR; `unavailable` with GitHub
  /// off on this server; and `failed` for what GitHub refused, in its own
  /// words, or didn't answer, or answered with the thread as it was, which
  /// leaves your talk as it is.
  Future<ReviewGitHubThread> resolveThread(
    int pageId,
    int thread, {
    required bool resolved,
    bool onGitHubAlone = false,
  }) async {
    await _decisions._read.future;
    final row = _pullReviewOf(pageId);
    final github = _decisions.github;
    if (github == null) {
      throw DecisionService._noGitHub(
        'the server reads no GitHub: a thread\'s ✓ there needs gh',
      );
    }
    final address = ReviewService._addressOf(row.url!)!;
    final key = _PullActs._keyOf(address);
    ThreadStands? held() => _threads[key]?[thread]?.stands;
    return _threadMoves.run((pull: key, thread: thread), () async {
      _threadRead(pageId, thread);
      GitHubException? refused;
      try {
        // None was read yet, as GraphQL failed since the server started.
        if (held() == null) await _readThreads(pageId, github, address);
        final on = held();
        if (on == null) {
          throw DecisionService._notFound('GitHub has no thread $thread');
        }
        final data = await github.change(
          resolved ? resolveThreadMutation : unresolveThreadMutation,
          variables: {'id': on.id},
        );
        if (threadDoneIn(data) case final stands?) {
          _threads[key]![thread] = (
            came: _reviews._acts.asks(),
            stands: stands,
          );
        } else {
          await _readThreads(pageId, github, address);
        }
      } on GitHubException catch (error) {
        refused = error;
        try {
          await _readThreads(pageId, github, address);
        } on GitHubException {
          throw _PullActs._refused(error, 'the thread stands as it did');
        }
      }
      _threadsMoved(key);
      // Your talk goes with what GitHub says of the thread, never with the
      // click alone.
      if (held()?.resolved != resolved) {
        throw refused == null
            ? _PullActs._notDone('the thread stands as it did')
            : _PullActs._refused(refused, 'the thread stands as it did');
      }
      if (!onGitHubAlone) {
        await _talkMoves(pageId, thread, resolved: resolved);
      }
      return _threadRead(pageId, thread);
    });
  }

  /// Has each review of PR [key] show how its threads stand now, on every
  /// device.
  void _threadsMoved(String key) {
    for (final MapEntry(key: pageId, value: read) in [..._read.entries]) {
      if (_pulls[pageId] case final pull?
          when _PullActs._keyOf(pull.address) == key) {
        _keep(pageId, read);
      }
    }
  }

  /// Your talk with your agent in GitHub's thread [thread] of review [pageId]
  /// goes with your ✓ there (S1006): your note that stands in it is resolved,
  /// as [PageService.resolveYours] makes it, or with [resolved] false opens
  /// again. One that [resolveHere] began for a ✓ of its own, which holds
  /// nothing, goes as the thread opens. No agent is woken or told. Nothing for
  /// a thread that holds none of yours, or one that stands so already, and for
  /// a page its agent dropped.
  Future<void> _talkMoves(
    int pageId,
    int thread, {
    required bool resolved,
  }) => _decisions._write(() async {
    final page = await _pages._pageById(pageId);
    if (page.droppedAt != null) return;
    final threadNow = await _pages._threadOf(page);
    final note = _standingIn(threadNow, thread);
    if (note == null || PageService._isOpen(threadNow, note) != resolved) {
      return;
    }
    if (resolved) {
      await _pages._addToThread(
        page,
        PageService._yourResolveOf(page, threadNow, note),
      );
    } else if (_holdsNothing(threadNow, note)) {
      await _pages._deleteFrom(page, note, of: note);
    } else {
      await _pages._addToThread(page, {'kind': 'reopen', 'note': note});
    }
  });

  /// Whether [note]'s thread holds no word of anyone's, its resolves aside.
  static bool _holdsNothing(List<Map<String, Object?>> thread, String note) =>
      thread.every(
        (entry) => switch (entry) {
          {'id': final String id} when id == note => PageService._givesNothing(
            entry,
          ),
          {'note': final String of} when of == note =>
            entry['kind'] == 'resolve' ||
                entry['kind'] == 'reopen' ||
                entry['kind'] == 'read',
          _ => true,
        },
      );

  /// GitHub's thread [thread] of review [pageId], as its last read took it.
  ///
  /// Throws [AgentException] `notFound` for none.
  ReviewGitHubThread _threadRead(int pageId, int thread) =>
      _read[pageId]?.threads.where((each) => each.id == thread).firstOrNull ??
      (throw DecisionService._notFound(
        'the review has no GitHub thread $thread',
      ));

  /// GitHub's thread [thread] of review [pageId], for its agent to read
  /// (S979): as last read, or read now where none was since the server
  /// started. Null for one GitHub doesn't give, as a closed PR's.
  Future<ReviewGitHubThread?> threadFor(int pageId, int thread) async {
    final review = _pullReviewOf(pageId);
    if (_read[pageId] == null && review.closed == null) {
      final address = ReviewService._addressOf(review.url!)!;
      try {
        _pulls[pageId] ??= await _reviews._pullOf(address);
        read(pageId);
        await _reads[pageId];
      } on AgentException catch (error) {
        _decisions._log('review $pageId: ${error.message}');
      }
    }
    return _read[pageId]?.threads
        .where((each) => each.id == thread)
        .firstOrNull;
  }

  /// The id of your note that stands in GitHub's thread [github], of a
  /// review's [thread]: the one whose own comment made it ([threadOnGitHub];
  /// A724), else the one your first words there began; null for none, or one
  /// you deleted.
  static String? _standingIn(List<Map<String, Object?>> thread, int github) {
    final gone = deletedIn(thread);
    String? begun;
    for (final entry in thread) {
      if (entry case {
        'kind': 'note' || 'agentNote',
        'id': final String id,
      } when !gone.contains(id)) {
        if (entry['github'] == github) {
          begun ??= id;
        } else if (threadOnGitHub(entry, thread) == github) {
          return id;
        }
      }
    }
    return begun;
  }

  /// The note [id] begun in GitHub's thread [on], your first there: on its
  /// file and lines, quoting its comments for the agent, your words aside.
  static Map<String, Object?> _begun(ReviewGitHubThread on, String id) => {
    'kind': 'note',
    'id': id,
    'path': _linesNamed(on.path, on.line, on.startLine),
    'element': _quoted(on.comments),
    'github': on.id,
  };

  /// Draft comment in note [note]'s thread of review [pageId] (S258): your
  /// [text], which may be none, asking the agent for your reply on GitHub,
  /// a write marked `draft` that goes to it as your writes go, its [chips]
  /// with it (S757). Its thread
  /// holds a draft for GitHub: a thread of GitHub's, one on lines, yours or
  /// its agent's own (S333), or your review's summary's. Returns its entry.
  /// Its [sendId] is taken once, as a page's write's is (S491;
  /// [PageService.write]).
  ///
  /// Throws [AgentException]: `notFound` for no such review or note;
  /// `invalid` for a review of no PR, a thread that holds no draft, a
  /// chip refused, or a page its agent dropped.
  Future<PageEntry> askDraft(
    int pageId,
    String note,
    String text, {
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    MessageChips.refuseCommands(chips);
    await _decisions._read.future;
    _pullReviewOf(pageId);
    return _decisions._write(() async {
      final page = await _pages._pageById(pageId);
      final thread = await _pages._threadOf(page);
      if (entrySentAs(thread, sendId) case final sent?) {
        return PageService._entryOf(sent);
      }
      final row = PageService._undropped(page, unsent: 'note');
      final starter = _draftThreadOf(row, thread, note);
      return _pages._addToThread(row, {
        'kind': 'write',
        'id': 'n${nextEntryNumber(thread)}',
        'note': starter,
        'draft': true,
        ..._pages._yours(row, text, chips),
        'sendId': ?sendId,
      });
    });
  }

  /// Draft comment on your review (S258; review.md, Round 4: "Your review
  /// waits at its foot, its summary drafted by the coordinator"): your
  /// [text] and its [chips] (S757), which may be none, asking the agent for
  /// its summary, in your
  /// review's summary's thread of review [pageId], begun with it when
  /// there's none ([reviewSummaryPath]). Returns its entry. Its [sendId] is
  /// taken once (S714), as [askDraft]'s is.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a review of no PR, a chip refused, or a page its agent dropped.
  Future<PageEntry> askSummary(
    int pageId,
    String text, {
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    MessageChips.refuseCommands(chips);
    await _decisions._read.future;
    _pullReviewOf(pageId);
    return _decisions._write(() async {
      final page = await _pages._pageById(pageId);
      final thread = await _pages._threadOf(page);
      if (entrySentAs(thread, sendId) case final sent?) {
        return PageService._entryOf(sent);
      }
      final row = PageService._undropped(page, unsent: 'note');
      final standing = _summaryNoteIn(thread);
      final yours = _pages._yours(row, text, chips);
      final id = 'n${nextEntryNumber(thread)}';
      return _pages._addToThread(row, {
        'kind': standing == null ? 'note' : 'write',
        'id': id,
        if (standing == null) 'path': reviewSummaryPath else 'note': standing,
        'draft': true,
        ...yours,
        'sendId': ?sendId,
      });
    });
  }

  /// Your edit of the draft in note [note]'s thread of review [pageId]
  /// (S258; "yours to edit or discard"): [text] in its place, a draft
  /// entry marked yours, which Post review sends as it does the agent's.
  /// A thread with no draft yet takes it as its first. Your comment on the
  /// note's lines comes so too: what it [adds], your new words alone, joins the
  /// draft that stands as it's written, as Comment's does ([commentOnThread]),
  /// and [text] is both as you saw them, which a server that reads no [adds]
  /// keeps. Written by [_writeYourDraft], its [sendId] taken once, as a page's note's is
  /// (S497; [PageService.note]): an edit of one it took changes nothing,
  /// and is answered with the draft that one made. Returns its entry.
  ///
  /// Throws [AgentException]: `notFound` for no such review or note;
  /// `invalid` for blank [text], a review of no PR, a thread that holds no
  /// draft, or a page its agent dropped.
  Future<PageEntry> editDraft(
    int pageId,
    String note,
    String text, {
    String? sendId,
    String? adds,
  }) async => (await _writeYourDraft(
    pageId,
    adds ?? text,
    sendId: sendId,
    noteIn: (row, thread) => _draftThreadOf(row, thread, note),
    joins: adds != null,
  )).draft;

  /// Comment in GitHub's thread [thread] of review [pageId], by its first
  /// comment's id (S492; gh-reply/p1 A; review.md, A GitHub thread:
  /// "Comment writes your reply on GitHub, into your review"): your [text]
  /// as the thread's draft, marked yours, in place of one that stands, as from
  /// an app before A620, whose edit of it comes so too, or with [joins] under
  /// it, a blank line between, as an issue's is ([joinedWords]), through the
  /// same writer as your edit of it ([editDraft]; [_writeYourDraft]), its
  /// [sendId] taken once (S497): a Comment sent again, as the app sends one
  /// whose answer it lost, writes nothing, so it never takes the place of words
  /// written since, nor stands there twice, and is answered with
  /// the draft it made, the server started again since included (S504).
  /// Post review sends it. With a note of yours standing
  /// there, it's in that note's thread; with none, in the thread of the
  /// note it first begins there with no words of yours, as Resolve begins
  /// one ([resolveHere]), in one write. Its agent hears nothing of it:
  /// neither entry gives it anything ([PageService._givesNothing]), so
  /// nothing is typed in and nothing waits for Send notes. Returns the
  /// draft's entry.
  ///
  /// Throws [AgentException]: `notFound` for no such review, or no such
  /// GitHub thread of it as last read, for a [sendId] it hasn't taken;
  /// `invalid` for blank [text], a review of no PR, or a page its agent
  /// dropped.
  Future<PageEntry> commentOnThread(
    int pageId,
    int thread,
    String text, {
    String? sendId,
    bool joins = false,
  }) async {
    late final ReviewGitHubThread on;
    return (await _writeYourDraft(
      pageId,
      text,
      sendId: sendId,
      read: (_) async => on = _threadRead(pageId, thread),
      noteIn: (row, threadNow) => _standingIn(threadNow, thread),
      begin: (id) => {..._begun(on, id), 'text': ''},
      joins: joins,
    )).draft;
  }

  /// Start a review, or Add review comment once one waits (S516;
  /// review.md, A note's card: "A comment posts as GitHub does: Add single
  /// comment now, or Start a review, which Post review sends. Once a
  /// review waits, Add review comment"): your [text] as your comment on
  /// GitHub on [path], a file's lines at the commit [address] names, the
  /// review's head when null, as a note on lines takes them
  /// ([PageService.note]), drafted into your review. It begins a note on
  /// those lines with no words of yours, which gives its agent nothing
  /// ([PageService._givesNothing]), and your draft in its thread, in one
  /// write, through the writer of Comment's ([commentOnThread];
  /// [_writeYourDraft]): it stands there as your reply drafted by Comment
  /// does, yours to edit or discard, and its [sendId] is taken once (S497,
  /// S504). Post review sends it with your review, on its lines and the
  /// end its commit is on ([_sideOfDraft]); behind a review begun on
  /// GitHub, at your next Post (S258's rulings). Returns the draft's entry.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// blank [text], a review of no PR, or one closed with its PR
  /// ([_refuseClosed]), a [path] of no file's lines, or lines its commit's
  /// file doesn't have, or a page its agent dropped.
  Future<PageEntry> commentOnLines(
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
  }) async => (await _commentDrafted(
    pageId,
    path,
    address,
    text,
    sendId: sendId,
  )).draft;

  /// Add single comment (S516; review.md, A note's card): your [text] as
  /// your comment on GitHub on [path]'s lines at [address], drafted as
  /// [commentOnLines] drafts it, then sent now, alone, as one review
  /// comment and no review (`pulls/{n}/comments`): the click is its Post,
  /// so it goes through Post's writer ([_send]), after Post's writes under
  /// way and before those that come ([_writes]), and its thread's `posted`
  /// entry names what GitHub made of it. It goes on the commit it was
  /// written on, or the PR's head for the base's lines, and the review's
  /// GitHub parts are read again, bringing its thread on GitHub. A draft
  /// that's no longer its thread's draft as it goes, a Post or your
  /// discard having taken it, is sent no more. Its [sendId] is taken once:
  /// sent again, it drafts nothing and sends nothing, and is answered with
  /// the draft that send made. Returns the draft's entry.
  ///
  /// Throws [AgentException] as [commentOnLines] does, and: `unavailable`
  /// with GitHub off on this server, drafting nothing; `failed` when
  /// GitHub can't be read, or refused the comment, which stays your draft,
  /// or didn't answer, which leaves it unconfirmed, as Post leaves its
  /// writes, for your next Post review to look for first ([_settle]).
  Future<PageEntry> commentOnLinesNow(
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
  }) async {
    if (_decisions.github == null) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'GitHub is off on this server',
      );
    }
    final (:draft, :taken) = await _commentDrafted(
      pageId,
      path,
      address,
      text,
      sendId: sendId,
    );
    if (!taken) await _writes.run(pageId, () => _sendAlone(pageId, draft));
    return draft;
  }

  /// Your comment on [path]'s lines of review [pageId] at [address],
  /// [text], drafted as [commentOnLines] says; with whether its [sendId]
  /// was taken already, which drafted nothing.
  Future<({PageEntry draft, bool taken})> _commentDrafted(
    int pageId,
    String path,
    String? address,
    String text, {
    required String? sendId,
  }) {
    late final Map<String, Object?> on;
    return _writeYourDraft(
      pageId,
      text,
      sendId: sendId,
      read: (page) async {
        _refuseClosed(pageId);
        on = await _reviews._linesOf(page, path: path, address: address);
      },
      noteIn: (_, _) {
        // Closed while its lines were read.
        _refuseClosed(pageId);
        return null;
      },
      begin: (id) => {'kind': 'note', 'id': id, ...on, 'text': ''},
    );
  }

  /// Sends [draft], your comment on lines of review [pageId], alone, as
  /// [commentOnLinesNow] says, when it's still its thread's draft.
  Future<void> _sendAlone(int pageId, PageEntry draft) async {
    _refuseClosed(pageId);
    final github = _decisions.github!;
    final row = _pullReviewOf(pageId);
    final page = await _pages._pageById(pageId);
    final thread = await _decisions._write(() => _pages._threadOf(page));
    final note = draft.note!;
    if (draftsIn(thread)[note]?['id'] != draft.id) return;
    final entry = thread.firstWhere(
      (entry) => entry['kind'] == 'note' && entry['id'] == note,
    );
    final named = fileLinesOf('${entry['path']}')!;
    final written = '${entry['address']}';
    final side = await _sideOfDraft(row, written);
    final address = ReviewService._addressOf(row.url!)!;
    final _Pull pull;
    try {
      pull = await _reviews._pullOf(address);
    } on AgentException catch (error) {
      throw error.copyWith(kind: AgentErrorKind.failed);
    }
    _pulls[pageId] = pull;
    // Its PR merged or closed as the review's read hadn't seen yet (S291).
    if (pull.closed case (:final how, at: _)?) {
      throw DecisionService._invalid(
        'the PR is ${how == ReviewClose.merged ? 'merged' : 'closed'}, so '
        'its review closes and Add single comment sent nothing: see it on '
        'GitHub at ${row.url}',
      );
    }
    final commit = side == ReviewSide.head ? written : pull.headSha;
    // Of its lines, those GitHub's diff shows (A723).
    final reading = await _asGitHubHasIt(pageId, pull);
    final now = _pullReviewOf(pageId);
    _refuseClosed(pageId);
    final source = reading.sources.firstOrNull;
    final drafted = (
      note: note,
      lines: (
        id: note,
        file: named.path,
        first: named.first,
        last: named.last,
        address: written,
      ),
      side: side,
    );
    final landed = source == null
        ? (file: named.path, first: named.first, last: named.last)
        : await _landedLines(now, source, drafted, commit);
    // The base changed the lines it was written on, or a push those its
    // suggestion replaces.
    if (landed == null ||
        source != null &&
            suggestionsIn('${draft.text}') > 0 &&
            await _landedLines(now, source, drafted, pull.headSha) == null) {
      throw refusal(
        AgentErrorKind.invalid,
        '$itsLinesChanged. Your comment on '
        '${_linesNamed(named.path, named.last, named.first)} stays a draft '
        'in your review',
        says: '$itsLinesChanged. Your comment stays a draft in your review.',
      );
    }
    final on = (first: landed.first, last: landed.last);
    final diff = source == null
        ? null
        : await _gitHubShows(now, source, commit, {landed.file});
    final shown = diff == null ? on : diff.shows(landed.file, side, on);
    if (shown == null || _suggestsMore('${draft.text}', on, shown)) {
      final why = shown == null
          ? nearAChange
          : suggestionCut(shown.first, shown.last);
      throw refusal(
        AgentErrorKind.invalid,
        '$why. Your comment on '
        '${_linesNamed(named.path, named.last, named.first)} stays a draft '
        'in your review',
        says: '$why. Your comment stays a draft in your review.',
      );
    }
    final Set<int> before;
    try {
      before = {
        for (final comment in (await _commentsOf(
          github,
          pageId,
          address,
        )).items)
          if (comment case {'id': final int id}) id,
      };
    } on GitHubException catch (error) {
      throw refusal(
        AgentErrorKind.failed,
        'GitHub can\'t be read: ${error.message}',
        says: error.says,
        at: error.until,
      );
    }
    final comment = ReviewPostComment(
      note: note,
      path: _gitHubPathOf(landed.file, side, diff?.renamed ?? const {}),
      line: shown.last,
      startLine: shown.first == shown.last ? null : shown.first,
      side: side,
      body: '${draft.text}',
    );
    final lines = _linesNamed(named.path, shown.last, shown.first);
    final sent = (
      what: 'your comment on $lines',
      drafts: [(note: note, draft: draft.id!)],
      lines: const <String, _Went>{},
      pendingId: null,
      commit: commit,
      to: null,
      anchor: (
        commit: commit,
        path: comment.path,
        line: shown.last,
        startLine: comment.startLine,
        side: comment.side,
      ),
      body: comment.body,
      before: before,
    );
    final ({int? id, String? url})? answer;
    try {
      answer = await _send(
        pageId,
        sent,
        () => github.post(
          '/repos/${address.owner}/${address.repository}/pulls/'
          '${address.number}/comments',
          {'commit_id': commit, ..._commentOf(comment)},
          words: _decisions._gitHubWordsOf(page.projectId),
        ),
      );
    } on GitHubException catch (error) {
      throw refusal(
        AgentErrorKind.failed,
        'GitHub didn\'t take your comment on $lines: ${error.message}. '
        'It stays a draft in your review',
        says: '${error.says} Your comment stays a draft in your review.',
        at: error.until,
      );
    }
    if (answer == null) {
      throw AgentException(
        kind: AgentErrorKind.failed,
        message:
            'GitHub didn\'t answer, so it may have taken your comment on '
            '$lines. Your next Post review looks for it first',
      );
    }
    await _posted(pageId, sent, answer);
    read(pageId);
  }

  /// Draft comment from a new note's card on lines (S516; review.md, A
  /// note's card: "Add note, with Draft comment before it on a PR's
  /// review"): your note on [path]'s lines of review [pageId] at
  /// [address], as [PageService.note] writes one, with its [images] and
  /// [chips], marked `draft`, so it asks the agent for your comment on
  /// GitHub on those lines, as Draft comment in a GitHub thread asks for
  /// your reply ([noteOnThread]). [text] may be blank. Its agent's draft
  /// stands in its thread, as the lines' draft, until Post review; nothing
  /// reaches GitHub before. Its [sendId] is taken once (S491). Returns its
  /// entry.
  ///
  /// On the review itself, [path] its [reviewItselfPath], it's Draft reply from
  /// the box at the Conversation's foot, which asks for your comment there
  /// (A784): it [takes] that box's draft, as an issue's does ([PageService.note]).
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a review of no PR, or one closed with its PR, a [path] of no file's
  /// lines, or lines its commit's file doesn't have, an image or a chip
  /// refused, or a page its agent dropped.
  Future<PageEntry> draftOnLines(
    int pageId,
    String path,
    String? address,
    String text, {
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    int? takes,
  }) async {
    await _decisions._read.future;
    _pullReviewOf(pageId);
    _refuseClosed(pageId);
    return _pages.note(
      pageId,
      version: 0,
      path: path,
      element: '',
      address: address,
      text: text,
      images: images,
      chips: chips,
      sendId: sendId,
      draft: true,
      takes: takes,
    );
  }

  /// The one writer of your drafts for GitHub (S258, S492, S497, S516):
  /// your [text]'s words as the draft, marked yours, which Post review
  /// sends as it does the agent's, in review [pageId]'s thread of the note
  /// [noteIn] names, in place of one that stands there, or under it where it
  /// [joins] that; with none, and [begin] given, in the thread of the
  /// note it begins, by its id, written with it in one write. A [sendId]
  /// it took already writes nothing, and is answered with the draft that
  /// send made, whatever was written since, and before [read] runs: a send
  /// whose answer was lost is taken once even when what [read] reads is
  /// gone, as GitHub's threads are once the server starts again until a
  /// device reads the review (S504). [read] runs for any other, first,
  /// given the review's page. Returns the draft's entry, with whether its
  /// [sendId] was taken already.
  ///
  /// Throws [AgentException]: `invalid` for blank [text], or a page its
  /// agent dropped; and whatever [read] and [noteIn] throw.
  Future<({PageEntry draft, bool taken})> _writeYourDraft(
    int pageId,
    String text, {
    required String? sendId,
    required String? Function(Page row, List<Map<String, Object?>> thread)
    noteIn,
    Future<void> Function(Page page)? read,
    Map<String, Object?> Function(String id)? begin,
    bool joins = false,
  }) async {
    final words = _draftWords(text);
    await _decisions._read.future;
    _pullReviewOf(pageId);
    final drafted = await _pages._pageById(pageId);
    if (entrySentAs(await _pages._threadOf(drafted), sendId) case final sent?) {
      return (draft: PageService._entryOf(sent), taken: true);
    }
    // Before the write, as it may read git (S600).
    await read?.call(drafted);
    return _decisions._write(() async {
      final page = await _pages._pageById(pageId);
      final thread = await _pages._threadOf(page);
      if (entrySentAs(thread, sendId) case final sent?) {
        return (draft: PageService._entryOf(sent), taken: true);
      }
      final row = PageService._undropped(page);
      if (noteIn(row, thread) case final note?) {
        final standing = joins ? draftsIn(thread)[note] : null;
        final draft = await _pages._addToThread(
          row,
          _yourDraft(
            thread,
            note,
            standing == null
                ? words
                : joinedWords(standing['text']! as String, words),
            sendId: sendId,
          ),
        );
        return (draft: draft, taken: false);
      }
      final id = 'n${nextEntryNumber(thread)}';
      final begun = begin!(id);
      final draft = _yourDraft([...thread, begun], id, words, sendId: sendId);
      final written = await _pages._addAllToThread(row, [begun, draft]);
      return (draft: written.last, taken: false);
    });
  }

  /// [text]'s words, as a draft of yours for GitHub takes them.
  ///
  /// Throws [AgentException] `invalid` for none.
  static String _draftWords(String text) {
    final words = text.trim();
    if (words.isEmpty) {
      throw DecisionService._invalid(
        'a draft needs its words: discard it instead',
      );
    }
    return words;
  }

  /// Your draft [words] in note [note]'s thread, the next entry of
  /// [thread]: marked yours, which Post review sends as it does the
  /// agent's (S258), with the [sendId] that wrote it (S497).
  static Map<String, Object?> _yourDraft(
    List<Map<String, Object?>> thread,
    String note,
    String words, {
    String? sendId,
  }) => {
    'kind': 'draft',
    'id': 'n${nextEntryNumber(thread)}',
    'note': note,
    'text': words,
    'yours': true,
    'sendId': ?sendId,
  };

  /// Make it the draft (S304; review.md, A GitHub thread: "an answer of
  /// the agent's, Make it the draft"): the words of its agent's reply
  /// [answer], as `n4`, as they stand in review [pageId]'s thread, become
  /// the draft of the thread it's in, one that holds a draft for GitHub.
  /// Its agent stays the draft's author, as with a draft it writes, but
  /// making it is your word in the thread (A717), and the draft marks no new
  /// word of its ([PageService._agentSaid]); your edit after it is yours
  /// ([editDraft]). Returns its entry.
  ///
  /// Throws [AgentException]: `notFound` for no such review or entry;
  /// `invalid` for a review of no PR, an entry that isn't its agent's
  /// reply, a thread that holds no draft, or a page its agent dropped.
  Future<PageEntry> makeDraft(int pageId, String answer) async {
    await _decisions._read.future;
    _pullReviewOf(pageId);
    return _decisions._write(() async {
      final row = PageService._undropped(await _pages._pageById(pageId));
      final thread = await _pages._threadOf(row);
      final starter = _draftThreadOf(row, thread, answer);
      final reply = thread.firstWhere((entry) => entry['id'] == answer);
      if (reply['kind'] != 'reply') {
        throw DecisionService._invalid(
          '${row.topic}/$answer is no reply of its agent\'s: only its answer '
          'is made the draft',
        );
      }
      return _pages._addToThread(row, {
        'kind': 'draft',
        'id': 'n${nextEntryNumber(thread)}',
        'note': starter,
        'text': reply['text'],
        'answer': answer,
        'yourWord': true,
        'byChatId': ?PageService._writerOf(row, thread, reply),
      });
    });
  }

  /// Your discard of the draft in note [note]'s thread of review [pageId]
  /// (S258): it never reaches GitHub. Returns its entry.
  ///
  /// Throws [AgentException]: `notFound` for no such review or note;
  /// `invalid` for a review of no PR, a thread with no draft, or a page its
  /// agent dropped.
  Future<PageEntry> discardDraft(int pageId, String note) async {
    final taken = await discarded(pageId, note: note);
    if (taken != null) return taken.entries.single;
    final row = await _pages._pageById(pageId);
    final starter = _draftThreadOf(row, await _pages._threadOf(row), note);
    throw DecisionService._invalid('${row.topic}/$starter holds no draft');
  }

  /// Discards what waits for Post in review [pageId], in one write of its
  /// thread: every draft, or the one in note [note]'s thread alone. Returns
  /// the entries written, with the ids of the [drafts] they took, by which
  /// they come back ([_Unposted.restore]); null with none there.
  ///
  /// Throws [AgentException]: `notFound` for no such review or note;
  /// `invalid` for a review of no PR, or a page its agent dropped.
  Future<({List<PageEntry> entries, List<String> drafts})?> discarded(
    int pageId, {
    String? note,
  }) async {
    await _decisions._read.future;
    _pullReviewOf(pageId);
    return _decisions._write(() async {
      final row = PageService._undropped(await _pages._pageById(pageId));
      final thread = await _pages._threadOf(row);
      final only = note == null ? null : _draftThreadOf(row, thread, note);
      final taken = {
        for (final MapEntry(key: starter, value: draft) in draftsIn(
          thread,
        ).entries)
          if (only == null || starter == only) starter: draft['id']! as String,
      };
      if (taken.isEmpty) return null;
      return (
        entries: await _pages._addAllToThread(row, [
          for (final starter in taken.keys)
            {'kind': 'discard', 'note': starter},
        ]),
        drafts: [...taken.values],
      );
    });
  }

  /// The note whose thread [note] is in, of [row]'s [thread], one that
  /// holds a draft for GitHub ([draftOf]).
  ///
  /// Throws [AgentException]: `notFound` for no such note; `invalid` for
  /// one whose thread holds none.
  static String _draftThreadOf(
    Page row,
    List<Map<String, Object?>> thread,
    String note,
  ) {
    final starter = PageService._noteOf(thread, note);
    // Your note, or its agent's own (S333), starts it.
    final entry = starter == null
        ? null
        : thread
              .where(
                (entry) =>
                    (entry['kind'] == 'note' || entry['kind'] == 'agentNote') &&
                    entry['id'] == starter,
              )
              .firstOrNull;
    if (entry == null) {
      throw DecisionService._notFound('${row.topic} has no note $note');
    }
    if (draftOf(entry, thread) == null) {
      throw DecisionService._invalid(
        '${row.topic}/$starter is on the review itself: a draft for GitHub '
        'stands in a thread on lines, one of GitHub\'s, or your review\'s '
        'summary',
      );
    }
    return starter!;
  }

  /// What a draft in [note]'s thread is on GitHub, a note of a review's
  /// [thread]: `reply` in a thread of GitHub's ([threadOnGitHub]), `line` on a
  /// note's lines, yours or its agent's own (S333), `summary` for your
  /// review's summary; null for a note on the review itself, where none
  /// stands.
  static String? draftOf(
    Map<String, Object?> note,
    List<Map<String, Object?>> thread,
  ) => switch (note) {
    {'path': reviewSummaryPath} => 'summary',
    _ when threadOnGitHub(note, thread) != null => 'reply',
    {'path': final String path, 'address': String _}
        when fileLinesOf(path) != null =>
      'line',
    _ => null,
  };

  /// GitHub's thread that [note], of a review's [thread], is in, by its first
  /// comment's id: the one your first words there began it in, else the one
  /// its own comment on lines made as it was posted (S516; A724), which what's
  /// drafted there since answers. Null for neither, before that comment has a
  /// name ([_nameComments]), and once it's deleted on GitHub.
  static int? threadOnGitHub(
    Map<String, Object?> note,
    List<Map<String, Object?>> thread,
  ) {
    if (note['github'] case final int begunIn) return begunIn;
    if (note['path'] == reviewSummaryPath) return null;
    for (final entry in thread) {
      if (entry['kind'] == 'posted' &&
          entry['note'] == note['id'] &&
          entry['goneAt'] == null) {
        if (commentOf(entry) case final made?) return made;
      }
    }
    return null;
  }

  /// The comment that [posted], a `posted` entry, is on GitHub, by its id;
  /// null for your summary's, and for one that went in a review whose comments
  /// weren't read since ([reviewOf]).
  static int? commentOf(Map<String, Object?> posted) =>
      _wentInReview(posted) ? null : posted['github'] as int?;

  /// The review that [posted], a `posted` entry, went in on GitHub, by its id;
  /// null for a reply or a single comment.
  static int? reviewOf(Map<String, Object?> posted) =>
      posted['review'] as int? ??
      (_wentInReview(posted) ? posted['github'] as int? : null);

  /// Whether [posted] is from before its `review` was kept apart (A724), its
  /// `github` the review it went in, as GitHub's page of it says.
  static bool _wentInReview(Map<String, Object?> posted) =>
      !posted.containsKey('review') &&
      '${posted['url'] ?? ''}'.contains('#pullrequestreview-');

  /// [thread], a page's, with one `posted` entry for each draft that went
  /// (A724): what was written of it last, in the first's place. One with no
  /// more than one for each is [thread] itself.
  static List<Map<String, Object?>> postedOnce(
    List<Map<String, Object?>> thread,
  ) {
    final places = <Object, int>{};
    final once = <Map<String, Object?>>[];
    for (final entry in thread) {
      if (entry case {'kind': 'posted', 'sent': final Object sent}) {
        if (places[sent] case final place?) {
          once[place] = entry;
          continue;
        }
        places[sent] = once.length;
      }
      once.add(entry);
    }
    return once.length == thread.length ? thread : once;
  }

  /// Each draft of a review's [thread], by its note's id: the latest draft
  /// in its thread after its last discard or post, none for a note you
  /// deleted.
  static Map<String, Map<String, Object?>> draftsIn(
    List<Map<String, Object?>> thread,
  ) {
    final drafts = <String, Map<String, Object?>>{};
    for (final entry in thread) {
      switch (entry) {
        case {'kind': 'draft', 'note': final String note}:
          drafts[note] = entry;
        case {'kind': 'discard', 'note': final String note}:
          drafts.remove(note);
        case {'kind': 'posted', 'note': final String note}:
          // Only the draft it sent: one written while it went stays.
          final sent = entry['sent'];
          if (sent == null || drafts[note]?['id'] == sent) drafts.remove(note);
      }
    }
    final gone = deletedIn(thread);
    drafts.removeWhere((note, _) => gone.contains(note));
    return drafts;
  }

  /// The draft its agent wrote that [draft], yours, took the place of in a
  /// review's [thread] (S979), whichever of your edits came between; null for
  /// one of your own from its start. One your Undo put back is where it was.
  static Map<String, Object?>? agentsBefore(
    List<Map<String, Object?>> thread,
    Map<String, Object?> draft,
  ) {
    for (var at = thread.indexOf(draft); at >= 0; at--) {
      final entry = thread[at];
      if (entry['note'] != draft['note']) continue;
      switch (entry['kind']) {
        case 'discard' || 'posted':
          return null;
        case 'draft' when entry['yours'] != true:
          return entry;
        case 'draft' when entry['restores'] != null:
          at = thread.indexWhere((each) => each['id'] == entry['restores']) + 1;
      }
    }
    return null;
  }

  /// The id [draft], of a review's [thread], was first written under, which
  /// each Undo that put it back gave another (S709).
  static String firstIdOf(
    List<Map<String, Object?>> thread,
    Map<String, Object?> draft,
  ) {
    final restored = draft['restores'];
    final from = restored == null
        ? null
        : thread.where((entry) => entry['id'] == restored).firstOrNull;
    return from == null ? '${draft['id']}' : firstIdOf(thread, from);
  }

  /// The note of your review's summary in a review's [thread], by id; null
  /// for none, or one you deleted.
  static String? _summaryNoteIn(List<Map<String, Object?>> thread) {
    final gone = deletedIn(thread);
    for (final entry in thread) {
      if (entry case {
        'kind': 'note',
        'id': final String id,
        'path': reviewSummaryPath,
      } when !gone.contains(id)) {
        return id;
      }
    }
    return null;
  }

  /// Throws [AgentException] `invalid` once review [pageId] closed with its
  /// PR, its PR merged or closed (S291, review/p7 A): it keeps its threads,
  /// your drafts among them, not its code, so Post reads nothing of it and
  /// sends nothing, whether its sheet was read before it closed or after.
  /// Its words name how its PR went and link it on GitHub.
  void _refuseClosed(int pageId) {
    final row = _reviews._rows[pageId];
    final how = switch (row?.closed) {
      null => null,
      ReviewClose.merged => 'merged',
      _ => 'closed',
    };
    if (how == null) return;
    throw DecisionService._invalid(
      'the PR is $how, so its review closed and Post sends nothing: see it '
      'on GitHub at ${row!.url}',
    );
  }

  /// Review [pageId]'s row, a PR's review's.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// one of no PR.
  Review _pullReviewOf(int pageId) {
    final row = _reviews._rows[pageId];
    if (row == null) throw DecisionService._notFound('no review $pageId');
    if (row.source != ReviewSource.pr) {
      throw refusal(
        AgentErrorKind.invalid,
        'review $pageId reads no PR: only a PR\'s review goes to GitHub',
        says: 'Only a pull request\'s review can be posted to GitHub.',
      );
    }
    return row;
  }

  /// Post's sheet of review [pageId] (S258; github.md, Post shows what
  /// leaves), read again from GitHub: your pending review there and its
  /// comments, and the compare from where your review lands to the PR's
  /// head.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a review of no PR, or one closed with its PR ([_refuseClosed]);
  /// `unavailable` with GitHub off on this server; `failed` with what
  /// GitHub said when it can't be read.
  Future<ReviewPostSheet> sheet(int pageId) async =>
      (await _sheetRead(pageId)).sheet;

  /// Post review of review [pageId] (S258; github.md, What Post sends),
  /// only on your click in the app, with your [verdict] and [summary] as
  /// its sheet has them: its sheet read again, and nothing sent when it
  /// differs from the one read at [stamp], or a draft of it moved; else, in
  /// its sheet's order, its review, then each reply, each draft that went
  /// leaving a `posted` entry in its thread. A comment on lines GitHub's diff
  /// shows none of stays a draft, and the rest goes (A723). A Post while one
  /// is under way answers as that one does, so nothing goes twice.
  ///
  /// Throws [AgentException] as [sheet] does, and: `invalid` for no
  /// verdict, a review that closed while its sheet was read, a sheet that
  /// moved since [stamp], a draft whose lines moved, or nothing to send;
  /// `failed` with what GitHub said when it didn't take a part, naming what
  /// went before it.
  Future<ReviewPosted> post(
    int pageId,
    ReviewVerdict verdict,
    String summary,
    String stamp,
  ) {
    if (_posting[pageId] case final under?) return under;
    // After a single comment under way (S516), so none goes twice.
    final posting = _posting[pageId] = _writes.run(
      pageId,
      () => _post(pageId, verdict, summary, stamp),
    );
    return posting.whenComplete(() {
      if (identical(_posting[pageId], posting)) _posting.remove(pageId);
    });
  }

  Future<ReviewPosted> _post(
    int pageId,
    ReviewVerdict verdict,
    String summary,
    String stamp,
  ) async {
    final event = switch (verdict) {
      ReviewVerdict.comment => 'COMMENT',
      ReviewVerdict.approve => 'APPROVE',
      ReviewVerdict.requestChanges => 'REQUEST_CHANGES',
      ReviewVerdict.unknown => throw DecisionService._invalid(
        'a review\'s verdict is Comment, Approve or Request changes',
      ),
    };
    final (:sheet, :summaryNote, :yours, :comments, :drafted) =
        await _sheetRead(pageId);
    // Closed while its sheet was read, it sends nothing (S291).
    _refuseClosed(pageId);
    if (_movedSince(stamp, sheet.stamp) case final moved?) {
      throw DecisionService._invalid('$moved: Post sent nothing');
    }
    final review = sheet.review;
    for (final comment in review.comments) {
      if (comment.moved ?? false) {
        throw refusal(
          AgentErrorKind.invalid,
          'your draft on ${_linesNamed(comment.path, comment.line, comment.startLine)} '
          'was written on an older commit, and its lines changed by '
          '${ReviewService._short(review.commit)}, where your review lands: '
          'write it again or discard it. Post sent nothing',
          says:
              'The lines under a comment have changed. Write it again or '
              'discard it. Nothing was posted.',
        );
      }
    }
    // Those GitHub shows no line of stay drafts, and the rest goes (A723).
    final going = [
      for (final comment in review.comments)
        if (!(comment.outside ?? false)) comment,
    ];
    final said = await _wordsOf(pageId);
    final words = await said(summary.trim());
    final sendsReview =
        review.pendingId != null ||
        going.isNotEmpty ||
        words.isNotEmpty ||
        verdict != ReviewVerdict.comment;
    if (!sendsReview && sheet.replies.isEmpty) {
      throw DecisionService._invalid(
        'nothing waits for Post review: no draft, no summary, and Comment '
        'with no words',
      );
    }
    final github = _decisions.github!;
    final address = _pulls[pageId]!.address;
    final pull =
        '/repos/${address.owner}/${address.repository}/pulls/'
        '${address.number}';
    String? url;
    var sentComments = 0;
    if (sendsReview) {
      final sent = (
        what: 'your review',
        drafts: [
          for (final comment in going)
            if (comment.note case final note?)
              (note: note, draft: drafted[note]!),
          if (summaryNote != null)
            (note: summaryNote, draft: drafted[summaryNote]!),
        ],
        lines: {
          for (final comment in going)
            if ((comment.note, comment.line) case (final note?, final last?))
              drafted[note]!: (
                file: comment.path,
                first: comment.startLine ?? last,
                last: last,
              ),
        },
        pendingId: review.pendingId,
        commit: review.commit,
        to: null,
        anchor: null,
        body: words,
        before: yours,
      );
      final ({int? id, String? url})? answer;
      try {
        answer = await _send(
          pageId,
          sent,
          switch (review.pendingId) {
            final pendingId? => () => github.post(
              '$pull/reviews/$pendingId/events',
              {'event': event, if (words.isNotEmpty) 'body': words},
              words: said,
            ),
            null => () => github.post('$pull/reviews', {
              'commit_id': review.commit,
              'event': event,
              if (words.isNotEmpty) 'body': words,
              'comments': [
                for (final comment in going) _commentOf(comment),
              ],
            }, words: said),
          },
        );
      } on GitHubException catch (error) {
        throw refusal(
          AgentErrorKind.failed,
          'GitHub didn\'t take your review: ${error.message}. Nothing was '
          'sent',
          says: '${error.says} Nothing was sent.',
          at: error.until,
        );
      }
      if (answer == null) {
        throw AgentException(
          kind: AgentErrorKind.failed,
          message:
              'GitHub didn\'t answer, so it may have taken your review. Your '
              'next Post review looks for it first',
        );
      }
      url = answer.url;
      sentComments = going.length;
      await _posted(pageId, sent, answer);
      if (answer.id case final id?) {
        await _nameCommentsOf(pageId, github, address, review: id);
      }
    }
    var replies = 0;
    for (final reply in sheet.replies) {
      final lines = _linesNamed(reply.path, reply.line, null);
      final went = [
        if (sendsReview) 'your review',
        if (replies > 0) '$replies ${replies == 1 ? 'reply' : 'replies'}',
      ];
      final sent = (
        what: 'your reply on $lines',
        drafts: [(note: reply.note, draft: drafted[reply.note]!)],
        lines: const <String, _Went>{},
        pendingId: null,
        commit: null,
        to: reply.to,
        anchor: null,
        body: reply.body,
        before: comments,
      );
      final ({int? id, String? url})? answer;
      try {
        answer = await _send(
          pageId,
          sent,
          () => github.post('$pull/comments/${reply.to}/replies', {
            'body': reply.body,
          }, words: said),
        );
      } on GitHubException catch (error) {
        throw refusal(
          AgentErrorKind.failed,
          '${went.isEmpty ? 'GitHub didn\'t take' : 'GitHub took ${wordList(went)}, but not'} '
          'your reply on $lines: ${error.message}. It and the replies '
          'after it stay drafts',
          says:
              '${went.isEmpty ? '' : 'GitHub took ${wordList(went)}. '}${error.says} Your reply on $lines and the replies after it stay drafts.',
          at: error.until,
        );
      }
      if (answer == null) {
        throw AgentException(
          kind: AgentErrorKind.failed,
          message:
              '${went.isEmpty ? '' : 'GitHub took ${wordList(went)}. '}'
              'GitHub didn\'t answer, so it may have taken your reply on '
              '$lines. Your next Post review looks for it first, and the '
              'replies after it stay drafts',
        );
      }
      await _posted(pageId, sent, answer);
      replies++;
    }
    read(pageId);
    return ReviewPosted(url: url, comments: sentComments, replies: replies);
  }

  /// Sends [sent], a write of Post's, by [write], and answers its id and
  /// URL on GitHub. A write whose answer was lost on its way back
  /// ([GitHubFailure.unreachable]) may be one GitHub took, whatever a read
  /// right after it shows, as GitHub's lists can lag (S258's rulings): it
  /// stays unconfirmed in [_unanswered], its drafts drafts, and null
  /// answers; a later sheet's read that shows it confirms it ([_settle]).
  /// One waiting that carried any of [sent]'s drafts goes as [sent] goes,
  /// which takes its place; for the rest, what [sent] is answered as is
  /// never theirs, as it's known to be [sent]'s.
  ///
  /// Throws [GitHubException] when GitHub refused it.
  Future<({int? id, String? url})?> _send(
    int pageId,
    _Sent sent,
    Future<Object?> Function() write,
  ) async {
    _unanswered.resent(
      pageId,
      (waiting) => waiting.drafts.any(sent.drafts.contains),
    );
    try {
      final posted = _postedAs(await write());
      if (posted.id case final id?) {
        _unanswered.answered(pageId, _wroteBy(sent, id));
      }
      return posted;
    } on GitHubException catch (error) {
      if (error.failure != GitHubFailure.unreachable) rethrow;
      _unanswered.lost(pageId, sent);
      _decisions._log(
        'review $pageId: GitHub didn\'t answer whether it took '
        '${sent.what}: ${error.message}',
      );
      return null;
    }
  }

  /// Words as GitHub gets them from review [pageId]
  /// ([DecisionService._gitHubWordsOf]; L645).
  Future<GitHubWords> _wordsOf(int pageId) async => _decisions._gitHubWordsOf(
    (await _pages._pageById(pageId)).projectId,
  );

  /// Looks on GitHub, read now, for each write of review [pageId]'s Posts
  /// whose answer was lost ([_send]): the drafts of one GitHub holds leave
  /// their `posted` entries, as they went; those of one it doesn't show go
  /// with the rest, and it waits on until a read shows it or they go again
  /// (S258's rulings; [UnansweredWrites]).
  ///
  /// Throws [AgentException] `failed` when GitHub can't be read: nothing
  /// is sent until it can.
  Future<void> _settle(
    int pageId,
    GitHubClient github,
    _PullAddress address,
  ) => _unanswered.settle<({int? id, String? url})>(
    pageId,
    find: (sent, wrote) async {
      try {
        return await _found(github, pageId, address, sent, wrote);
      } on GitHubException catch (error) {
        throw refusal(
          AgentErrorKind.failed,
          'GitHub didn\'t answer whether it took ${sent.what} as you '
          'last posted, and can\'t be read now: ${error.message}. Post '
          'sends nothing until it can',
          says:
              '${error.says} Post sends nothing until GitHub says whether it took what you last posted.',
          at: error.until,
        );
      }
    },
    wroteOf: (sent, found) => _wroteBy(sent, found.id),
    confirmed: (sent, found) => _posted(pageId, sent, found),
  );

  /// What [sent] wrote on GitHub, as its id [id] there: a review, or a
  /// review comment.
  static _Wrote _wroteBy(_Sent sent, int? id) =>
      (review: sent.to == null && sent.anchor == null, id: id);

  /// [sent] as GitHub holds it, read now, by your login: a review begun
  /// on GitHub no longer pending; a review drafted here on its commit
  /// with its words, none of your reviews before it; a reply to its
  /// comment, or a single comment that answers none on its commit, its
  /// file, its lines and their side (S516), with its words, none of the
  /// PR's review comments before it. Never one of [wrote], what Post's
  /// other writes are known to have written. Null for none.
  ///
  /// Throws [GitHubException] when GitHub can't be read.
  Future<({int? id, String? url})?> _found(
    GitHubClient github,
    int pageId,
    _PullAddress address,
    _Sent sent,
    Set<_Wrote> wrote,
  ) async {
    final me = (await github.login()).toLowerCase();
    bool yours(Map<String, Object?> item) => switch (item['user']) {
      {'login': final String by} => by.toLowerCase() == me,
      _ => false,
    };
    if (sent.to != null || sent.anchor != null) {
      final comments = await _commentsOf(github, pageId, address);
      final fileOf = switch (sent.anchor) {
        null => null,
        final anchor => await _filesNamed(pageId, anchor.commit),
      };
      for (final comment in comments.items.whereType<Map<String, Object?>>()) {
        if (comment case {'id': final int id}
            when comment['in_reply_to_id'] == sent.to &&
                switch (sent.anchor) {
                  null => true,
                  final anchor => _anchoredAt(comment, anchor, fileOf!),
                } &&
                yours(comment) &&
                !sent.before.contains(id) &&
                !wrote.contains(_wroteBy(sent, id)) &&
                comment['body'] == sent.body) {
          return _postedAs(comment);
        }
      }
      return null;
    }
    final reviews = await github.readPages(
      '/repos/${address.owner}/${address.repository}/pulls/'
      '${address.number}/reviews?per_page=100',
    );
    for (final review in reviews.items.whereType<Map<String, Object?>>()) {
      if (review case {
        'id': final int id,
        'state': final String state,
      } when state != 'PENDING' && yours(review)) {
        final took = switch (sent.pendingId) {
          final pendingId? => id == pendingId,
          null =>
            !sent.before.contains(id) &&
                !wrote.contains(_wroteBy(sent, id)) &&
                review['commit_id'] == sent.commit &&
                (review['body'] ?? '') == sent.body,
        };
        if (took) return _postedAs(review);
      }
    }
    return null;
  }

  /// Whether [comment], a review comment as GitHub gives it, is on
  /// [anchor]'s commit, file, lines and side, as it was written there, its
  /// file by whichever of its names [fileOf] knows it by.
  static bool _anchoredAt(
    Map<String, Object?> comment,
    _Anchor anchor,
    String Function(String path) fileOf,
  ) =>
      (comment['original_commit_id'] ?? comment['commit_id']) ==
          anchor.commit &&
      fileOf('${comment['path']}') == fileOf(anchor.path) &&
      _int(comment['original_line'] ?? comment['line']) == anchor.line &&
      _int(comment['original_start_line'] ?? comment['start_line']) ==
          anchor.startLine &&
      _sideOf(comment['side']) == anchor.side;

  /// The id and URL GitHub's [answer] to a write gives what it wrote.
  static ({int? id, String? url}) _postedAs(Object? answer) => (
    id: switch (answer) {
      {'id': final int id} => id,
      _ => null,
    },
    url: switch (answer) {
      {'html_url': final String url} => url,
      _ => null,
    },
  );

  /// [comment] as `pulls/{n}/reviews` takes one of its `comments`.
  static Map<String, Object?> _commentOf(ReviewPostComment comment) {
    final side = comment.side == ReviewSide.base ? 'LEFT' : 'RIGHT';
    return {
      'path': comment.path,
      'line': comment.line,
      'side': side,
      if (comment.startLine case final start? when start != comment.line) ...{
        'start_line': start,
        'start_side': side,
      },
      'body': comment.body,
    };
  }

  /// Writes a `posted` entry in the thread of each draft [sent] sent of
  /// review [pageId], naming the draft's entry that went, as GitHub [took] it:
  /// a reply or a single comment by its own id, and what went in a review by
  /// that review's, with the lines it went on, its own comment named once
  /// GitHub's list of them is read ([_nameComments]). Your summary's keeps the words that went, as you left
  /// them on the sheet. A draft written there since stays one.
  Future<void> _posted(
    int pageId,
    _Sent sent,
    ({int? id, String? url}) took,
  ) => _decisions._write(() async {
    final row = await _pages._pageById(pageId);
    final inReview = _wroteBy(sent, took.id).review;
    final summaries = {
      for (final entry in await _pages._threadOf(row))
        if (entry['path'] == reviewSummaryPath) entry['id'],
    };
    for (final (:note, :draft) in sent.drafts) {
      await _pages._addToThread(row, {
        'kind': 'posted',
        'note': note,
        'sent': draft,
        if (summaries.contains(note)) 'text': sent.body,
        'file': ?sent.lines[draft]?.file,
        'first': ?sent.lines[draft]?.first,
        'last': ?sent.lines[draft]?.last,
        (inReview ? 'review' : 'github'): ?took.id,
        'url': ?took.url,
      });
    }
  });

  /// Names the comments that went in [review] of review [pageId]'s PR at
  /// [address], which GitHub has just taken, each in its thread
  /// ([_nameComments]). Those GitHub doesn't give now are named by the next
  /// read of the PR's comments ([_readNow]): the review went all the same.
  Future<void> _nameCommentsOf(
    int pageId,
    GitHubClient github,
    _PullAddress address, {
    required int review,
  }) async {
    final GitHubPages comments;
    try {
      comments = await github.readPages(
        '/repos/${address.owner}/${address.repository}/pulls/'
        '${address.number}/reviews/$review/comments?per_page=100',
      );
    } on GitHubException catch (error) {
      _decisions._log(
        'review $pageId: the comments of your review not read: '
        '${error.message}',
      );
      return;
    }
    await _nameComments(pageId, comments.items, of: review);
  }

  /// Names each comment of yours that went in a review, in review [pageId]'s
  /// thread, as [_namedAmong] finds it, for what reads the thread next. One
  /// that couldn't be keeps what it had, and fails nothing that reads GitHub.
  Future<void> _nameComments(
    int pageId,
    List<Object?> comments, {
    int? of,
  }) async {
    try {
      await _namedAmong(pageId, comments, of: of);
    } on Object catch (error) {
      _decisions._log('review $pageId: its comments not named: $error');
    }
  }

  /// Writes, in review [pageId]'s thread, which of GitHub's [comments] each
  /// comment of yours is that went in a review ([reviewOf]): those of one
  /// review, [of] it, as GitHub gives them, else the PR's. It's the one of its
  /// file, lines, side and words; else the one alone on its lines, its words
  /// edited there since; and of those GitHub gives no lines of, as one
  /// review's, the one alone in its file with its words. Its lines are those it
  /// went on; for one from before they were kept, where its draft's are at the
  /// commit GitHub has it on. Of the PR's, one there as last read and there no more is marked
  /// gone, its words staying here, and one there again no longer is (A724).
  Future<void> _namedAmong(
    int pageId,
    List<Object?> comments, {
    required int? of,
  }) async {
    final review = _reviews._rows[pageId];
    final page = _pages._rows[pageId];
    if (review == null || page == null) return;
    final thread = await _pages._threadOf(page);
    final posted = [
      for (final entry in thread)
        if (entry['kind'] == 'posted' && entry['sent'] != null) entry,
    ];
    if (posted.isEmpty) return;
    final there = {
      for (final comment in comments.whereType<Map<String, Object?>>())
        ?_int(comment['id']): comment,
    };
    final again = <Map<String, Object?>>[];
    final unnamed = <int, List<Map<String, Object?>>>{};
    for (final entry in posted) {
      if (commentOf(entry) case final id?) {
        if (of != null) continue;
        final gone = !there.containsKey(id);
        // GitHub's list can lag behind a comment it has just taken: one it
        // hasn't shown yet is gone as a second read lacks it too.
        final stood =
            _read[pageId]?.threads.any(
              (thread) => thread.comments.any((comment) => comment.id == id),
            ) ??
            true;
        if (gone && entry['goneAt'] == null && (stood || !_missed.add(id))) {
          again.add({
            ...entry,
            'goneAt': _decisions._now().toUtc().toIso8601String(),
          });
        } else if (!gone && entry['goneAt'] != null) {
          again.add({...entry}..remove('goneAt'));
        }
      } else if (reviewOf(entry) case final id? when of == null || of == id) {
        (unnamed[id] ??= []).add(entry);
      }
    }
    if (unnamed.isNotEmpty) {
      final named = {for (final entry in posted) ?commentOf(entry)};
      final said = await _wordsOf(pageId);
      final entries = {for (final entry in thread) ?entry['id']: entry};
      final source = _reviews._sourcesOf(pageId).firstOrNull;
      for (final MapEntry(key: id, value: went) in unnamed.entries) {
        final theirs = [
          for (final MapEntry(key: comment, :value) in there.entries)
            if (!named.contains(comment) &&
                value['in_reply_to_id'] == null &&
                (of ?? _int(value['pull_request_review_id'])) == id)
              value,
        ];
        if (theirs.isEmpty) continue;
        final commit = theirs
            .map((comment) => comment['original_commit_id'])
            .whereType<String>()
            .firstOrNull;
        final fileOf = await _filesNamed(pageId, commit);
        final mine = <_PostedLines>[];
        for (final entry in went) {
          final on = entries[entry['note']];
          if (on == null || draftOf(on, const []) != 'line') continue;
          final drafted = fileLinesOf('${on['path']}')!;
          final address = '${on['address']}';
          final side = await _sideOfDraft(review, address);
          final written = (
            file: drafted.path,
            first: drafted.first,
            last: drafted.last,
          );
          final lines = switch ((entry['first'], entry['last'])) {
            (final int first, final int last) => (
              file: drafted.path,
              first: first,
              last: last,
            ),
            _ when source != null && commit != null =>
              await _landedLines(review, source, (
                    note: '${on['id']}',
                    lines: (
                      id: '${on['id']}',
                      file: drafted.path,
                      first: drafted.first,
                      last: drafted.last,
                      address: address,
                    ),
                    side: side,
                  ), commit) ??
                  written,
            _ => written,
          };
          mine.add((
            entry: entry,
            // What the base's lines are drafted under is the file's name there
            // already.
            path: switch (entry['file']) {
              final String went => fileOf(went),
              _ when side == ReviewSide.base => lines.file,
              _ => fileOf(lines.file),
            },
            first: lines.first,
            last: lines.last,
            side: side,
            words: await said('${entries[entry['sent']]?['text'] ?? ''}'),
          ));
        }
        again.addAll(
          _pairedWith(mine, theirs, review: id, fileOf: fileOf),
        );
      }
    }
    if (again.isEmpty) return;
    await _decisions._write(() async {
      // What another read said of one meanwhile stands.
      final asRead = Set<Object>.identity()..addAll(posted);
      final still = {
        for (final entry in await _pages._threadOf(page))
          if (asRead.contains(entry)) entry['sent'],
      };
      final written = [
        for (final entry in again)
          if (still.contains(entry['sent'])) entry,
      ];
      if (written.isEmpty) return;
      await _pages._addAllToThread(_pages._rows[pageId] ?? page, written);
    });
  }

  /// The `posted` entries of [mine], what went in GitHub's [review], each
  /// naming its own of [theirs], that review's comments, as [_namedAmong]
  /// says. Where GitHub gives a comment's lines, its words alone name none.
  /// Several alike whose lines aren't given are left for the PR's comments,
  /// which have them.
  static List<Map<String, Object?>> _pairedWith(
    List<_PostedLines> mine,
    List<Map<String, Object?>> theirs, {
    required int review,
    required String Function(String path) fileOf,
  }) {
    int? last(Map<String, Object?> comment) =>
        _int(comment['original_line']) ?? _int(comment['line']);
    int? first(Map<String, Object?> comment) =>
        _int(comment['original_start_line']) ??
        _int(comment['start_line']) ??
        last(comment);
    final left = [...mine]
      ..sort((a, b) => a.last == b.last ? a.first - b.first : a.last - b.last);
    final open = [...theirs]
      ..sort(
        (a, b) => switch ((last(a) ?? 0) - (last(b) ?? 0)) {
          0 => _int(a['id'])! - _int(b['id'])!,
          final order => order,
        },
      );
    final paired = <Map<String, Object?>>[];
    void pair(
      Object Function(_PostedLines mine) keyOf,
      Object? Function(Map<String, Object?> comment) keyThere, {
      required bool alone,
    }) {
      for (final key in {for (final each in left) keyOf(each)}) {
        final ours = [
          for (final each in left)
            if (keyOf(each) == key) each,
        ];
        final found = [
          for (final each in open)
            if (keyThere(each) == key) each,
        ];
        if (ours.length != found.length || alone && ours.length > 1) continue;
        for (final (at, one) in ours.indexed) {
          final comment = found[at];
          left.remove(one);
          open.remove(comment);
          paired.add({
            ...one.entry,
            'review': review,
            'github': _int(comment['id']),
            'url': ?(comment['html_url'] ?? one.entry['url']),
          });
        }
      }
    }

    // Null for one with no lines given, as no key of yours is.
    Object? linesOf(Map<String, Object?> comment) => last(comment) == null
        ? null
        : (
            fileOf('${comment['path']}'),
            first(comment),
            last(comment),
            _sideOf(comment['side']),
          );
    pair(
      (each) => ((each.path, each.first, each.last, each.side), each.words),
      (comment) => (linesOf(comment), comment['body']),
      alone: false,
    );
    pair(
      (each) => (each.path, each.first, each.last, each.side),
      linesOf,
      alone: true,
    );
    pair(
      (each) => (each.path, each.words),
      (comment) => last(comment) == null
          ? (fileOf('${comment['path']}'), comment['body'])
          : null,
      alone: true,
    );
    return paired;
  }

  /// What moved between the sheet read at [was] and the one read at [now],
  /// their stamps, as Post says it; null for nothing.
  static String? _movedSince(String was, String now) {
    if (was == now) return null;
    final before = was.split('.');
    final after = now.split('.');
    if (before.length != 4 || after.length != 4) {
      return 'what Post sends moved since you read it';
    }
    final moved = [
      if (before[0] != after[0]) 'your pending comments on GitHub',
      if (before[1] != after[1]) 'the PR\'s branch',
      if (before[2] != after[2]) 'your drafts',
    ];
    // The lines alone: any of the others moves them too.
    if (moved.isEmpty) moved.add('the lines your comments go on');
    return '${wordList(moved)} moved since you read '
        '${moved.length == 1 && moved.single == 'the PR\'s branch' ? 'it' : 'them'}';
  }

  /// Post's sheet of review [pageId], read again ([sheet]), with its
  /// summary's note when a draft of it stands, the ids of your reviews of
  /// its PR and of its review comments, as GitHub has them now, and each
  /// draft's entry by its note. What a Post sent whose answer was lost is
  /// looked for first ([_settle]).
  Future<
    ({
      ReviewPostSheet sheet,
      String? summaryNote,
      Set<int> yours,
      Set<int> comments,
      Map<String, String> drafted,
    })
  >
  _sheetRead(int pageId) async {
    await _decisions._read.future;
    var row = _pullReviewOf(pageId);
    _refuseClosed(pageId);
    final github =
        _decisions.github ??
        (throw AgentException(
          kind: AgentErrorKind.unavailable,
          message: 'GitHub is off on this server',
        ));
    final address = ReviewService._addressOf(row.url!)!;
    final _Pull pull;
    try {
      pull = await _reviews._pullOf(address);
    } on AgentException catch (error) {
      throw error.copyWith(kind: AgentErrorKind.failed);
    }
    _pulls[pageId] = pull;
    await _settle(pageId, github, address);
    final String login;
    final ReviewPending? pending;
    final Set<int> yours;
    final List<Object?> listed;
    try {
      login = await github.login();
      (:pending, :yours) = await _pendingOf(github, address);
      listed = (await _commentsOf(github, pageId, address)).items;
    } on GitHubException catch (error) {
      throw refusal(
        AgentErrorKind.failed,
        'GitHub can\'t be read: ${error.message}',
        says: error.says,
        at: error.until,
      );
    }
    // Before its drafts are read: one in a thread that a comment of yours made
    // is a reply there.
    await _nameComments(pageId, listed);
    final comments = {
      for (final comment in listed)
        if (comment case {'id': final int id}) id,
    };
    // Its commits and its folder as GitHub has them now.
    final read = await _asGitHubHasIt(pageId, pull);
    row = _pullReviewOf(pageId);
    _refuseClosed(pageId);
    final page = await _pages._pageById(pageId);
    final thread = await _decisions._write(() => _pages._threadOf(page));
    // Your notes and its agent's own (S333), whose drafts go on lines.
    final notes = {
      for (final entry in thread)
        if (entry case {'kind': 'note' || 'agentNote', 'id': final String id})
          id: entry,
    };
    final threads = {
      for (final thread in _read[pageId]?.threads ?? <ReviewGitHubThread>[])
        thread.id: thread,
    };
    final lines = <({String note, _LinesNote lines, ReviewSide side})>[];
    final replies = <ReviewPostReply>[];
    String? summary;
    String? summaryNote;
    final texts = <String, String>{};
    final drafted = <String, String>{};
    // A draft kept before L645 reads here as it goes, too.
    final said = _decisions._gitHubWordsOf(page.projectId);
    for (final MapEntry(key: note, value: draft) in draftsIn(thread).entries) {
      final entry = notes[note];
      if (entry == null) continue;
      final text = await said('${draft['text'] ?? ''}');
      texts[note] = text;
      drafted[note] = '${draft['id']}';
      switch (draftOf(entry, thread)) {
        case 'reply':
          final id = threadOnGitHub(entry, thread)!;
          final named = fileLinesOf('${entry['path']}');
          final on = threads[id];
          replies.add(
            ReviewPostReply(
              note: note,
              draft: drafted[note],
              to: id,
              path: on?.path ?? named?.path ?? '${entry['path']}',
              line: on == null ? named?.last : on.line,
              body: text,
            ),
          );
        case 'summary':
          summary = text;
          summaryNote = note;
        case 'line':
          final named = fileLinesOf('${entry['path']}')!;
          final address = '${entry['address']}';
          lines.add((
            note: note,
            lines: (
              id: note,
              file: named.path,
              first: named.first,
              last: named.last,
              address: address,
            ),
            side: await _sideOfDraft(row, address),
          ));
      }
    }
    replies.sort(_byLine((reply) => (reply.path, reply.line)));
    final ReviewPostReview review;
    final int waiting;
    if (pending != null) {
      waiting = lines.length;
      review = ReviewPostReview(
        pendingId: pending.id,
        commit: pending.commit,
        past: 0,
        // Its words begun on GitHub, while none is drafted here.
        summary: summary ?? pending.body,
        comments: [...pending.comments]
          ..sort(_byLine((comment) => (comment.path, comment.line))),
      );
    } else {
      waiting = 0;
      final landing = _landingOf(read.view.commits, pull.headSha, [
        for (final draft in lines)
          if (draft.side == ReviewSide.head) draft.lines.address,
      ]);
      final source = read.sources.firstOrNull;
      // Where each draft's lines are there, in their file by its name there.
      final landings = {
        for (final draft in lines)
          draft.note: source == null
              ? (
                  file: draft.lines.file,
                  first: draft.lines.first,
                  last: draft.lines.last,
                )
              : await _landedLines(row, source, draft, landing),
      };
      final diff = source == null || lines.isEmpty
          ? null
          : await _gitHubShows(row, source, landing, {
              for (final landed in landings.values) ?landed?.file,
            });
      final comments = <ReviewPostComment>[];
      for (final draft in lines) {
        final written = (first: draft.lines.first, last: draft.lines.last);
        final there = landings[draft.note];
        final landed = there == null
            ? null
            : (first: there.first, last: there.last);
        // Of them, those GitHub's diff shows (A723).
        final taken = landed == null || diff == null
            ? landed
            : diff.shows(there!.file, draft.side, landed);
        final whole = !_suggestsMore(texts[draft.note]!, landed, taken);
        // Lines that changed go as written, and stop Post; one that can't go
        // is named on the lines it stands on, and doesn't.
        final on = (whole ? taken : null) ?? landed ?? written;
        comments.add(
          ReviewPostComment(
            note: draft.note,
            draft: drafted[draft.note],
            path: _gitHubPathOf(
              there?.file ?? draft.lines.file,
              draft.side,
              diff?.renamed ?? const {},
            ),
            line: on.last,
            startLine: on.first == on.last ? null : on.first,
            side: draft.side,
            body: texts[draft.note]!,
            moved: landed == null,
            outside: landed != null && (taken == null || !whole),
            shownFirst: whole ? null : taken?.first,
            shownLast: whole ? null : taken?.last,
          ),
        );
      }
      review = ReviewPostReview(
        commit: landing,
        past: 0,
        summary: summary,
        comments: comments
          ..sort(_byLine((comment) => (comment.path, comment.line))),
      );
    }
    final touched = await _touchedPast(github, address, review.commit, pull);
    final landed = review.copyWith(
      past: touched.past,
      comments: [
        for (final comment in review.comments)
          comment.copyWith(touched: touched.files.contains(comment.path)),
      ],
    );
    final notifies = notifiedOf(login, [
      pull.description.who,
      for (final reply in replies)
        for (final comment in threads[reply.to]?.comments ?? const [])
          comment.who,
    ]);
    String hashOf(Object? value) => sha256
        .convert(utf8.encode(jsonEncode(value)))
        .toString()
        .substring(0, 16);
    final stamp = [
      hashOf(pending?.toJson()),
      hashOf([pull.headSha, landed.commit, landed.past]),
      hashOf([
        for (final MapEntry(:key, :value) in texts.entries) [key, value],
      ]),
      // Where each comment goes, and which can't (A723), as the PR's base
      // moves them too, its head the same.
      hashOf([
        for (final comment in landed.comments)
          [
            comment.note,
            comment.path,
            comment.startLine,
            comment.line,
            comment.side.name,
            comment.moved,
            comment.outside,
            comment.shownFirst,
            comment.shownLast,
          ],
      ]),
    ].join('.');
    return (
      sheet: ReviewPostSheet(
        login: login,
        repository: '${address.owner}/${address.repository}',
        number: address.number,
        notifies: notifies,
        review: landed,
        replies: replies,
        waiting: waiting,
        stamp: stamp,
      ),
      summaryNote: summaryNote,
      yours: yours,
      comments: comments,
      drafted: drafted,
    );
  }

  /// The end a draft written on [address] of review [row] is on: the
  /// base's, for its base or an older one, else the head's.
  Future<ReviewSide> _sideOfDraft(Review row, String address) async {
    if (address == row.base) return ReviewSide.base;
    try {
      final later = await _reviews._git.notIn(row.folder, row.base, [address]);
      return later.isEmpty ? ReviewSide.base : ReviewSide.head;
    } on ReviewGitException {
      return ReviewSide.head;
    }
  }

  /// Where a review drafted in Ruddr lands (S258; the coordinator's
  /// answer to S258's Q7): the newest of [written], the commits its drafts
  /// on the head's lines were written on, in the order its [commits] run;
  /// [head], the PR's, for none among them.
  static String _landingOf(
    List<ReviewCommit> commits,
    String head,
    List<String> written,
  ) {
    final shas = [for (final commit in commits) commit.sha];
    var newest = -1;
    for (final address in written) {
      final at = shas.indexOf(address);
      if (at > newest) newest = at;
    }
    return newest < 0 ? head : shas[newest];
  }

  /// Where [draft]'s lines are at [landing], where its review lands, as
  /// what changed above them since the older commit it was written on
  /// moved them, in their file by its name there; on the base's lines, at the
  /// review's base. Null when they changed by then, as for a commit git can't
  /// read.
  Future<({String file, int first, int last})?> _landedLines(
    Review row,
    _Source source,
    ({String note, _LinesNote lines, ReviewSide side}) draft,
    String landing,
  ) async {
    final to = draft.side == ReviewSide.base ? row.base : landing;
    if (draft.lines.address == to) {
      return (
        file: draft.lines.file,
        first: draft.lines.first,
        last: draft.lines.last,
      );
    }
    return _reviews._linesOn(source, draft.lines.file, draft.lines, to);
  }

  /// The files changed from commit [from] to [to], as [source]'s folder has
  /// them, none of their hunks read. None where git can't read one of the two.
  Future<List<DiffFile>> _filesBetween(
    _Source source,
    String from,
    String to,
  ) async {
    try {
      return await _reviews._git.diff(source.folder, from, to, hunks: false);
    } on ReviewGitException {
      return const [];
    }
  }

  /// The files a diff renames, among [files]: each one's name after it, by its
  /// name before.
  static Map<String, String> _renamedIn(List<DiffFile> files) => {
    for (final file in files)
      if (file case DiffFile(status: 'R', :final from?)) from: file.path,
  };

  /// What GitHub calls [file] in a comment on its lines at [side] (A730): its
  /// name where the comment lands, on the base's lines too, which the diff
  /// [renamed] from there; a file that's gone has its one name.
  static String _gitHubPathOf(
    String file,
    ReviewSide side,
    Map<String, String> renamed,
  ) => side == ReviewSide.base ? renamed[file] ?? file : file;

  /// What tells whether two names of review [pageId]'s files, as GitHub gives
  /// them, are one file's (A730): each to its file's name at the review's
  /// base, renamed by [commit], where a comment was written, or by the head,
  /// since GitHub may call it by either. A name neither renamed is its own.
  Future<String Function(String path)> _filesNamed(
    int pageId,
    String? commit,
  ) async {
    final row = _reviews._rows[pageId];
    final source = _reviews._sourcesOf(pageId).firstOrNull;
    if (row == null || source == null) return (String path) => path;
    final names = <String, String>{};
    for (final at in {source.at, ?commit}) {
      final files = await _filesBetween(source, row.base, at);
      for (final MapEntry(key: from, value: to) in _renamedIn(files).entries) {
        names[to] = from;
      }
    }
    return (String path) => names[path] ?? path;
  }

  /// What the diff of review [row] from its base to commit [at], where its
  /// comments land, shows of [files], as GitHub takes comments by it (A723): of
  /// a file's lines, by its name on the side they're on, those in one hunk, a
  /// change and the three lines around it as git cuts them
  /// ([linesGitHubTakes]); null for none, as in a file git reads as binary.
  ///
  /// It's read once for all of [files], and holds where their hunks stand, none
  /// of their lines, so that a file of any length says, with each file it
  /// renamed, by its name at the base ([_gitHubPathOf]).
  /// Throws [AgentException] `failed` when git can't read the diff, so that no
  /// line it hasn't seen there goes.
  Future<_GitHubDiff> _gitHubShows(
    Review row,
    _Source source,
    String at,
    Set<String> files,
  ) async {
    final hunks = <(String, ReviewSide), List<HunkLines>>{};
    final renamed = <String, String>{};
    try {
      // Its files first, as git finds a rename among them all.
      final listed = await _reviews._git.diff(
        source.folder,
        row.base,
        at,
        hunks: false,
      );
      renamed.addAll(_renamedIn(listed));
      final paths = {
        for (final file in listed)
          if (files.contains(file.path) || files.contains(file.from)) ...[
            ':(top,literal)${file.path}',
            if (file.from case final from?) ':(top,literal)$from',
          ],
      };
      if (paths.isNotEmpty) {
        for (final file in await _reviews._git.diff(
          source.folder,
          row.base,
          at,
          paths: paths.toList(),
          heads: true,
        )) {
          hunks[(file.from ?? file.path, ReviewSide.base)] = [
            for (final hunk in file.hunks)
              (start: hunk.oldStart, count: hunk.oldCount),
          ];
          hunks[(file.path, ReviewSide.head)] = [
            for (final hunk in file.hunks)
              (start: hunk.newStart, count: hunk.newCount),
          ];
        }
      }
    } on ReviewGitException catch (error) {
      throw refusal(
        AgentErrorKind.failed,
        'the PR\'s diff at ${ReviewService._short(at)} can\'t be read: $error',
        says: 'This pull request\'s code couldn\'t be read. Try again.',
      );
    }
    return (
      shows: (String file, ReviewSide side, ({int first, int last}) lines) =>
          linesGitHubTakes(
            lines.first,
            lines.last,
            hunks[(file, side)] ?? const [],
          ),
      renamed: renamed,
    );
  }

  /// Review [pageId] as GitHub has its [pull] now (A723): its head and its base
  /// read again and brought in first, as its head's own check does, since
  /// GitHub takes a comment by its diff between the two, whatever this review
  /// last read of them.
  Future<_ReadReview> _asGitHubHasIt(int pageId, _Pull pull) =>
      _reviews._inReview(pageId, () async {
        if (pull.closed == null) await _reviews._readHead(pageId);
        return _reviews._readOf(pageId);
      });

  /// Whether [text], a comment written on [lines], suggests a change of them
  /// where GitHub takes it on fewer, [taken]: GitHub would put the suggestion
  /// in place of those alone, the rest standing twice (A723).
  static bool _suggestsMore(
    String text,
    ({int first, int last})? lines,
    ({int first, int last})? taken,
  ) => taken != null && taken != lines && suggestionsIn(text) > 0;

  /// How many commits [pull]'s head is past [commit], and the files they
  /// change, as GitHub's compare reads them; none when it's the head.
  ///
  /// Throws [AgentException] `failed` when GitHub can't be read.
  Future<({int past, Set<String> files})> _touchedPast(
    GitHubClient github,
    _PullAddress address,
    String commit,
    _Pull pull,
  ) async {
    if (commit.isEmpty || commit == pull.headSha) {
      return (past: 0, files: <String>{});
    }
    try {
      final read = await github.read(
        '/repos/${address.owner}/${address.repository}/compare/'
        '$commit...${pull.headSha}',
      );
      final compare = read.json as Map<String, Object?>;
      return (
        past: _int(compare['ahead_by']) ?? 0,
        files: {
          for (final file
              in (compare['files'] as List? ?? const [])
                  .whereType<Map<String, Object?>>()) ...[
            if (file['filename'] case final String name) name,
            if (file['previous_filename'] case final String name) name,
          ],
        },
      );
    } on GitHubException catch (error) {
      throw refusal(
        AgentErrorKind.failed,
        'GitHub can\'t compare ${ReviewService._short(commit)} with '
        'the PR\'s head: ${error.message}',
        says: error.says,
        at: error.until,
      );
    }
  }

  /// Orders by file, then line, a line of none first.
  static int Function(T, T) _byLine<T>((String, int?) Function(T) of) =>
      (a, b) {
        final (pathA, lineA) = of(a);
        final (pathB, lineB) = of(b);
        final byPath = pathA.compareTo(pathB);
        return byPath != 0 ? byPath : (lineA ?? 0).compareTo(lineB ?? 0);
      };

  /// A file and lines as a note names them: `lib/x.dart:12`,
  /// `lib/x.dart:10-12`, or the file alone with no line.
  static String _linesNamed(String path, int? line, int? start) =>
      switch ((line, start)) {
        (null, _) => path,
        (final line?, final start?) when start != line => '$path:$start-$line',
        (final line?, _) => '$path:$line',
      };

  /// [comments], a GitHub thread's, as your note in it quotes them for the
  /// agent: a line each, `@who: words`, its words on one line and cut past
  /// [_quotedChars].
  static String _quoted(List<ReviewGitHubComment> comments) => [
    for (final comment in comments)
      '@${comment.who}: ${onOneLine(comment.body, max: _quotedChars)}',
  ].join('\n');

  /// How many characters of a GitHub comment a note quotes.
  static const _quotedChars = 300;

  static int? _int(Object? value) => value is int ? value : null;

  static DateTime? _time(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toUtc() : null;

  /// A commit's person's date, as the timeline gives it.
  static DateTime? _timeOf(Object? person) => switch (person) {
    {'date': final String date} => DateTime.tryParse(date)?.toUtc(),
    _ => null,
  };

  static String? _loginOf(Object? user) => switch (user) {
    {'login': final String login} => login,
    _ => null,
  };

  static String? _avatarOf(Object? user) => switch (user) {
    {'avatar_url': final String url} => url,
    _ => null,
  };

  /// [value], Markdown as GitHub gives it, none for blank.
  static String? _words(Object? value) =>
      value is String && value.trim().isNotEmpty ? value : null;

  /// The end GitHub's `side` names: `LEFT` the base's, else the head's.
  static ReviewSide _sideOf(Object? side) =>
      side == 'LEFT' ? ReviewSide.base : ReviewSide.head;
}

/// A write of Post review's (S258's review), or of Add single comment's
/// (S516): what Post calls it, as "your review"; the drafts it carries,
/// by their notes and their entries, and the [lines] a review's went on, by
/// their entries, where its commit has them; and what finds it in what GitHub
/// holds ([_PullGitHub._found]): a review begun on GitHub by its
/// [pendingId]; one drafted here by its [commit] and [body], none of your
/// reviews [before] it; a reply by the comment it answers, [to], and its
/// [body], a single comment by where it was written, its [anchor], and
/// its [body], none of the PR's review comments [before] it, as read as
/// it began.
typedef _Sent = ({
  String what,
  List<({String note, String draft})> drafts,
  Map<String, _Went> lines,
  int? pendingId,
  String? commit,
  int? to,
  _Anchor? anchor,
  String body,
  Set<int> before,
});

/// Of the lines of a file, by its name on the side they're on, those GitHub
/// takes a comment on; null for none ([_PullGitHub._gitHubShows]).
typedef _GitHubShows =
    ({int first, int last})? Function(
      String file,
      ReviewSide side,
      ({int first, int last}) lines,
    );

/// What a PR's diff to where its comments land says of them: which of a file's
/// lines GitHub takes one on, and each file it renamed, its name there by its
/// name at the base.
typedef _GitHubDiff = ({_GitHubShows shows, Map<String, String> renamed});

/// Where a review's comment went: its file, by the name GitHub got (A730), and
/// its lines.
typedef _Went = ({String file, int first, int last});

/// What one of Post's writes wrote on GitHub, known by its id there: a
/// review, or a review comment, as their ids are counted apart.
typedef _Wrote = ({bool review, int? id});

/// A comment of yours that went in a review, by its `posted` [entry], with the
/// lines it was drafted on, their side and its [words] as they went
/// ([_PullGitHub._namedAmong]).
typedef _PostedLines = ({
  Map<String, Object?> entry,
  String path,
  int first,
  int last,
  ReviewSide side,
  String words,
});

/// Where a single comment was written on GitHub (S516): its commit, its
/// file, its last line and its first when it spans several, and their
/// side.
typedef _Anchor = ({
  String commit,
  String path,
  int line,
  int? startLine,
  ReviewSide side,
});
