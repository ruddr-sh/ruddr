part of 'decision_service.dart';

/// A thread's draft for GitHub as it stands (S979; [_NoteReads]): the [note]
/// whose thread it's in, null for an issue's one reply, or your comment in a
/// PR's Conversation ([_NoteReads._takesReply]); the [id] it's known
/// by ([DraftGiven.draft]); its [words] and when they were written, [at];
/// whether they're [yours], else the chat whose agent wrote them, [by]; and
/// what its agent had written there [before] yours, null for one that was
/// yours from its start.
typedef _Draft = ({
  String? note,
  String id,
  String words,
  DateTime at,
  bool yours,
  int? by,
  ({String words, DateTime at, int? by})? before,
});

/// The drafts for GitHub that go with yours as an agent is given them (S979;
/// [_NoteReads.under]): each that [goes] in under one of yours, by that one's
/// id; and an issue's reply [waiting], while that's yours, which your Draft
/// reply quotes whether its agent has it or not.
typedef _Under = ({Map<Object?, _Draft> goes, _Draft? waiting});

/// Your last Post reply on an issue, as the server keeps it: when it went, its
/// [url] and its [comment]'s id on GitHub, null where GitHub gave none, and its
/// [words].
typedef _Posted = ({DateTime at, String? url, int? comment, String words});

/// One message of a thread as its agent reads it: its head, whose it is and
/// when, and its words, none for what has none.
typedef _Said = ({DateTime at, String head, String words});

/// A page's threads as the agent of the chat that holds it reads them back
/// (S979; review.md, *An agent reads a draft you edited*).
///
/// **Your words bring the draft you edited** ([under]): what you write in a
/// thread goes in with that thread's draft for GitHub as it stands, whole,
/// while that's yours and its agent doesn't have it. It has one that went in
/// so, or that it read itself, by what the page keeps ([Page.draftsGiven]),
/// for as long as the words it went in with count as given: an Undo owes both
/// again. An agent's own draft is never sent back to it, and your edit alone
/// sends nothing. An issue has one reply, for all its threads, and a PR's
/// Conversation one comment of yours, for those on its review itself (A784).
///
/// **`ruddr note show`** ([show]) prints one thread, and **`ruddr note ls`**
/// ([list]) a line for each of a page's, both of the thread as the server
/// holds it. What you wrote that waits to be sent, and what stands in a box,
/// is in neither.
final class _NoteReads {
  _NoteReads(this._pages);

  final PageService _pages;

  DecisionService get _decisions => _pages._decisions;

  /// A decision's note's full id: its decision's, then its own.
  static final _decisionNote = RegExp(r'^([^/]+/[^/]+)/(n[1-9][0-9]*)$');

  // ---- The draft that goes in with your words.

  /// The drafts that go with [gives], yours of [row]'s [thread] its agent is
  /// given now: each it doesn't have, under the last of yours in its thread, or
  /// your Draft reply that quotes it; and an issue's reply that waits.
  Future<_Under> under(
    Page row,
    List<Map<String, Object?>> thread,
    List<_Yours> gives,
  ) async {
    final goes = <Object?, _Draft>{};
    if (gives.isEmpty) return (goes: goes, waiting: null);
    _Draft? waiting;
    for (final draft in await _draftsOf(row, thread)) {
      if (!draft.yours) continue;
      if (draft.note == null) waiting = draft;
      if (!_isOwed(row, draft)) continue;
      final there = [
        for (final (:entry, id: _, stand: _) in gives)
          if (switch ((draft.note, PageService._threadIdOf(entry))) {
            (null, final note) => _takesReply(row, thread, note),
            (final there, final note) => note == there,
          })
            entry,
      ];
      if (there.isEmpty) continue;
      final last = there.lastWhere(
        (entry) => _IssuePages._quotes(entry, draft),
        orElse: () => there.last,
      );
      goes[last['id']] = draft;
    }
    return (goes: goes, waiting: waiting);
  }

  /// What [row] keeps once the drafts [under] yours went in with them.
  List<DraftGiven> givenOf(Page row, _Under under) => [
    for (final MapEntry(key: id, value: draft) in under.goes.entries)
      _givenWith(row, draft, entryNumberOf(id)),
  ];

  static DraftGiven _givenWith(Page row, _Draft draft, int number) =>
      DraftGiven(
        note: draft.note,
        draft: draft.id,
        wentWith: number,
        chatId: row.chatId,
      );

  /// Whether [draft], on [row], is yours and its agent doesn't have it.
  bool _isOwed(Page row, _Draft draft) {
    if (!draft.yours) return false;
    final given = _pages._givenOf(row);
    return !(row.draftsGiven ?? const <DraftGiven>[]).any(
      (had) =>
          had.chatId == row.holder &&
          had.note == draft.note &&
          had.draft == draft.id &&
          !given.isNew(had.wentWith),
    );
  }

  /// Whether the thread of [note] on [row], whose thread is [thread], is one
  /// the reply it has no note for goes with: any of an issue's, and one on a
  /// PR's review itself, where your comment in its Conversation is drafted.
  static bool _takesReply(
    Page row,
    List<Map<String, Object?>> thread,
    Object? note,
  ) => row.kind == PageKind.issue || PageService._isOnItself(thread, note);

  /// What the reply that waits on [row], known by no note, is.
  static String _replyNamed(Page row) => row.kind == PageKind.issue
      ? 'the reply on the issue'
      : 'the comment on the pull request';

  /// [draft] as it stands on [row] under your words: `  The draft for GitHub
  /// there, as the owner edited it at 16:07:`, then its words, quoted.
  String belowOf(Page row, _Draft draft) {
    final reply = _replyNamed(row);
    final what = draft.note == null
        ? '${reply[0].toUpperCase()}${reply.substring(1)} that waits'
        : 'The draft for GitHub there';
    return '  $what, ${asEdited(draft)}:\n${quoted(draft.words)}';
  }

  /// When you wrote [draft], yours, as its agent is told it: `as the owner
  /// edited it at 16:07`, or `wrote` for one that was yours from its start.
  String asEdited(_Draft draft) =>
      'as the owner ${draft.before == null ? 'wrote' : 'edited'} it at '
      '${_timeOf(draft.at)}';

  /// [words], a draft's, a line each under what names it.
  static String quoted(String words) =>
      words.split('\n').map((line) => '  > $line').join('\n');

  /// Each draft for GitHub that stands on [row], whose thread is [thread]: a
  /// review's in its threads, and an issue's one reply, or your comment in its
  /// PR's Conversation ([_replyOn]).
  Future<List<_Draft>> _draftsOf(
    Page row,
    List<Map<String, Object?>> thread,
  ) async => switch (row.kind) {
    PageKind.review => [
      for (final MapEntry(key: note, value: draft) in _PullGitHub.draftsIn(
        thread,
      ).entries)
        (
          note: note,
          id: _PullGitHub.firstIdOf(thread, draft),
          words: '${draft['text'] ?? ''}',
          at: _atOf(draft),
          yours: draft['yours'] == true,
          by: _writerOf(row, thread, draft),
          before: switch (draft['yours'] == true
              ? _PullGitHub.agentsBefore(thread, draft)
              : null) {
            final own? => (
              words: '${own['text'] ?? ''}',
              at: _atOf(own),
              by: _writerOf(row, thread, own),
            ),
            null => null,
          },
        ),
      ?await _replyOn(row),
    ],
    PageKind.issue => [?await _replyOn(row)],
    PageKind.file || PageKind.unknown => const [],
  };

  /// Your reply that waits on what [row] answers, its issue or its review's PR
  /// ([_IssuePages._answersOn]); null for none.
  Future<_Draft?> _replyOn(Page row) async {
    final reviews = _decisions.reviews;
    final reply = switch (reviews._issuePages._answersOn(row)) {
      final key? => await reviews._glances._replyOf(key),
      null => null,
    };
    if (reply == null) return null;
    return (
      note: null,
      id: reply.writtenAt.toUtc().toIso8601String(),
      words: reply.words,
      at: reply.writtenAt,
      yours: reply.byChatId == null,
      by: reply.byChatId,
      before: switch ((reply.agentWords, reply.agentWroteAt)) {
        (final words?, final at?) => (
          words: words,
          at: at,
          by: reply.agentChatId,
        ),
        _ => null,
      },
    );
  }

  static DateTime _atOf(Map<String, Object?> entry) =>
      DateTime.parse(entry['at']! as String);

  static int? _writerOf(
    Page row,
    List<Map<String, Object?>> thread,
    Map<String, Object?> entry,
  ) => PageService._writerOf(row, thread, entry);

  // ---- `ruddr note show`, `ruddr note ls`.

  /// [note]'s thread on the caller's page, a review, an issue's page or a
  /// decision, as `ruddr note show` prints it: a line with its id, whose turn
  /// it is and what it's on, then that as its watch line shows it; each of its
  /// messages, GitHub's among them, under whose it is and when; and its draft
  /// for GitHub as it stands, whose words those are, with the agent's own from
  /// before your edit. What the agent reads so, it has ([_isOwed]).
  ///
  /// Throws [AgentException]: `unauthorized` as [PageService.open]; `invalid`
  /// for an id that's none, or another chat's page or decision, naming whose;
  /// `notFound` for no such note, or one that waits to be sent.
  Future<String> show(String token, String note) async {
    final caller = await _decisions._callerOf(token);
    if (_decisionNote.firstMatch(note) case final match?) {
      return _ofDecision(caller, match.group(1)!, match.group(2)!);
    }
    final (topic, id) = PageService._fullIdOf(note);
    final (:row, :sent, :drafts, :lastPosted) = await _decisions._write(
      () async {
        final row = _heldBy(caller, topic);
        final thread = await _pages._threadOf(row);
        return (
          row: row,
          sent: _sentOf(row, thread),
          drafts: await _draftsOf(row, thread),
          lastPosted: await _postedOn(row),
        );
      },
    );
    final starter = PageService._noteOf(sent, id);
    final first = _startersOf(
      sent,
    ).where((entry) => entry['id'] == starter).firstOrNull;
    if (first == null) throw DecisionService._notFound('no note $note');
    final onGitHub = await _onGitHub(row, sent, first);
    final (:on, :shows) = PageService._placeOf(row, first);
    // GitHub's comments, read below, are what its thread's line quotes.
    final under = onGitHub != null && first['github'] != null ? '' : shows;
    final takesReply = _takesReply(row, sent, starter);
    final posted = takesReply ? lastPosted : null;
    final onIssue =
        row.kind == PageKind.issue && first['element'] != _IssuePages.whole;
    final issue = posted != null || onIssue ? await _issueOf(row) : null;
    final said = [
      ..._saidIn(caller, row, sent, '$starter'),
      if (onGitHub != null) ..._saidOnGitHub(sent, '$starter', onGitHub),
      if (onIssue) ?_saidOnIssue(issue, first, posted),
      if (posted != null) _saidPosted(issue, posted),
    ];
    final standing = drafts
        .where(
          (draft) => draft.note == null ? takesReply : draft.note == starter,
        )
        .firstOrNull;
    final text = [
      '$topic/$starter · '
          '${_turnOf(
            row,
            sent,
            '$starter',
            takesReply ? _repliedAt(drafts, posted) : null,
          )} · $on$under',
      ..._inOrder(said),
      if (standing != null) ..._drafted(caller, row, standing),
    ].join('\n\n');
    if (standing != null) await _hasRead(caller, row.id!, standing);
    return text;
  }

  /// The threads of the caller's page on [topic], as `ruddr note ls` prints
  /// them, a line each in the order they were begun: its id, what it's on,
  /// whose turn it is, and the draft for GitHub that stands in it, whose words
  /// and since when; and an issue's one reply that waits, or your comment in a
  /// PR's Conversation, by itself.
  ///
  /// Throws [AgentException]: as [show] for the caller and [topic]; `notFound`
  /// for no page on it.
  Future<String> list(String token, String topic) async {
    final caller = await _decisions._callerOf(token);
    return _decisions._write(() async {
      final row = _heldBy(caller, topic);
      final thread = await _pages._threadOf(row);
      final sent = _sentOf(row, thread);
      final standing = await _draftsOf(row, thread);
      final drafts = {for (final draft in standing) draft.note: draft};
      final repliedAt = _repliedAt(standing, await _postedOn(row));
      final lines = [
        for (final first in _startersOf(sent))
          [
            '$topic/${first['id']}',
            PageService._placeOf(row, first).on,
            _turnOf(
              row,
              sent,
              '${first['id']}',
              _takesReply(row, sent, first['id']) ? repliedAt : null,
            ),
            if (drafts[first['id']] case final draft?)
              'draft ${_wroteBy(caller, draft)}',
          ].join(' · '),
        if (drafts[null] case final reply?)
          '${_replyNamed(row)} · ${_wroteBy(caller, reply)}',
      ];
      return lines.isEmpty ? 'no notes on $topic' : lines.join('\n');
    });
  }

  /// [caller]'s page of [topic] ([PageService._heldBy]), another chat's
  /// refused with whose it is.
  Page _heldBy(_Caller caller, String topic) {
    final row = _pages._pageOf(caller.place, topic);
    if (row != null && row.droppedAt == null && row.chatId != caller.chatId) {
      throw _whose(topic, row.holder);
    }
    return _pages._heldBy(caller, topic);
  }

  /// What refuses an agent the threads of [what], held by chat [holder], or
  /// by none.
  AgentException _whose(String what, int? holder) => DecisionService._invalid(
    holder == null
        ? '$what is no agent\'s: the owner has given it to none'
        : '$what is ${_named(holder)}\'s: only its own agent reads its '
              'threads',
  );

  /// Chat [chatId], as an agent is told of it: `chat:5 “Slides”`.
  String _named(int chatId) => switch (_decisions.chatName?.call(chatId)) {
    final name? => 'chat:$chatId “$name”',
    null => 'chat:$chatId',
  };

  /// Whose [chatId]'s words are to [caller]: `you`, or the chat they're of.
  String _by(_Caller caller, int? chatId) => chatId == caller.chatId
      ? 'you'
      : chatId == null
      ? 'an agent'
      : _named(chatId);

  /// [when], as a line for an agent names it ([timeNamed]).
  String _timeOf(DateTime when) => timeNamed(when, _decisions._now());

  /// [row]'s [thread] as its agent has it: your notes and writes that wait to
  /// be sent aside, of which it knows nothing yet. What the agent is told of a
  /// thread, whose turn it is included, is read of this.
  List<Map<String, Object?>> _sentOf(
    Page row,
    List<Map<String, Object?>> thread,
  ) => [
    for (final entry in thread)
      if ((entry['kind'] != 'note' && entry['kind'] != 'write') ||
          PageService._givesNothing(entry) ||
          !_pages._waits(row, entryNumberOf(entry['id'])))
        entry,
  ];

  /// The notes that start the threads of a page, yours and its agent's own, in
  /// [sent]'s order ([_sentOf]), those you deleted aside.
  static List<Map<String, Object?>> _startersOf(
    List<Map<String, Object?>> sent,
  ) {
    final gone = deletedIn(sent);
    return [
      for (final entry in sent)
        if ((entry['kind'] == 'note' || entry['kind'] == 'agentNote') &&
            !gone.contains(entry['id']))
          entry,
    ];
  }

  /// Whose turn [note]'s thread on [row] is, by what its agent has of it,
  /// [sent] ([_sentOf]): `on you` while your words there wait for its agent,
  /// `on the owner` while it's open else, or `resolved`.
  /// Your ask there for an issue's reply waits for none once that was written,
  /// [repliedAt], as the reply is no entry of the thread.
  String _turnOf(
    Page row,
    List<Map<String, Object?>> sent,
    String note,
    DateTime? repliedAt,
  ) {
    if (!PageService._isOpen(sent, note)) return 'resolved';
    if (!_pages._awaitingIn(row, sent).contains(note)) return 'on the owner';
    final asked = PageService._draftAskIn(sent, note);
    final drafted =
        asked != null &&
        repliedAt != null &&
        entryNumberOf(asked['id']) == PageService._lastYoursOn(sent, note) &&
        repliedAt.isAfter(_atOf(asked));
    return drafted ? 'on the owner' : 'on you';
  }

  /// When an issue's one reply was last written, among [drafts], or [posted];
  /// null for none, and for any other page.
  static DateTime? _repliedAt(List<_Draft> drafts, _Posted? posted) =>
      drafts.where((draft) => draft.note == null).firstOrNull?.at ?? posted?.at;

  /// The messages of [note]'s thread on [row], as [sent] has them
  /// ([_sentOf]): yours, its agents', and what became of its drafts.
  List<_Said> _saidIn(
    _Caller caller,
    Page row,
    List<Map<String, Object?>> sent,
    String note,
  ) {
    final gone = deletedIn(sent);
    final backAgain = {for (final entry in sent) ?entry['restores']};
    final said = <_Said>[];
    void says(Map<String, Object?> entry, String head, [String words = '']) =>
        said.add((at: _atOf(entry), head: head, words: words));
    Object? draft;
    for (final entry in sent) {
      if (entry['id'] != note && entry['note'] != note ||
          gone.contains(entry['id'])) {
        continue;
      }
      final when = _timeOf(_atOf(entry));
      switch (entry['kind']) {
        case 'note' || 'write' when !PageService._givesNothing(entry):
          final asks = entry['draft'] == true ? ', asking for a draft' : '';
          says(
            entry,
            '${entry['id']} · the owner$asks · $when',
            ChatImages.messageWith(
              '${_pages._asGiven(row, entry)['text'] ?? ''}',
              _decisions._pagePathsOf(row, entry),
            ),
          );
        case 'agentNote' || 'reply':
          final by = _by(caller, _writerOf(row, sent, entry));
          says(
            entry,
            '${entry['id']} · $by · $when',
            '${entry['text'] ?? ''}',
          );
        case 'draft':
          draft = entry['id'];
        // One your Undo put back was never discarded.
        case 'discard' when !backAgain.contains(draft):
          says(entry, 'the owner discarded the draft · $when');
        case 'posted':
          final went = sent
              .where((each) => each['id'] == entry['sent'])
              .firstOrNull;
          says(
            entry,
            _postedAt(
              when,
              entry['url'] as String?,
              gone: entry['goneAt'] != null,
            ),
            '${entry['text'] ?? went?['text'] ?? ''}',
          );
      }
    }
    return said;
  }

  static String _postedAt(String when, String? url, {bool gone = false}) => [
    'posted on GitHub by the owner',
    when,
    ?url,
    if (gone) 'deleted there since',
  ].join(' · ');

  /// GitHub's thread that [first], a note of review [row]'s [thread], is in;
  /// null for a note in none, and for one GitHub doesn't give now, whose
  /// comments [first] quotes.
  Future<ReviewGitHubThread?> _onGitHub(
    Page row,
    List<Map<String, Object?>> thread,
    Map<String, Object?> first,
  ) async {
    if (row.kind != PageKind.review) return null;
    final id = _PullGitHub.threadOnGitHub(first, thread);
    return id == null
        ? null
        : _decisions.reviews._github.threadFor(row.id!, id);
  }

  /// The comments of [onGitHub], those you posted from [note]'s thread in
  /// [thread] aside, which that says itself.
  List<_Said> _saidOnGitHub(
    List<Map<String, Object?>> thread,
    String note,
    ReviewGitHubThread onGitHub,
  ) {
    final posted = {
      for (final entry in thread)
        if (entry['kind'] == 'posted' && entry['note'] == note)
          ?_PullGitHub.commentOf(entry),
    };
    return [
      for (final comment in onGitHub.comments)
        if (!posted.contains(comment.id))
          _saidBy(comment.who, comment.at, comment.body),
    ];
  }

  /// What [who] wrote on GitHub at [at], [words].
  _Said _saidBy(String who, DateTime at, String words) => (
    at: at,
    head: '$who on GitHub · ${_timeOf(at)}',
    words: words.trim(),
  );

  /// Issue page [row]'s issue, or its review's PR read as one, as last read
  /// ([_IssueGlances.held]); null for any other page, and with GitHub out of
  /// reach, where a note's thread is printed all the same.
  Future<_IssueRead?> _issueOf(Page row) async {
    final key = _decisions.reviews._issuePages._answersOn(row);
    if (key == null) return null;
    try {
      return await _decisions.reviews._glances.held(key);
    } on AgentException catch (error) {
      _decisions._log('${row.topic}: its issue not read: ${error.message}');
      return null;
    }
  }

  /// Your [posted] reply as its agent reads it: its words as they stand on
  /// GitHub by [issue], for you may have changed them there, or that it was
  /// deleted there since. The words you posted, where [issue] is from before
  /// them, or none could be read.
  _Said _saidPosted(_IssueRead? issue, _Posted posted) {
    final (:at, :url, :comment, :words) = posted;
    final item = issue == null || comment == null
        ? null
        : _IssuePages._itemAt(issue, _IssuePages.commentPlace(comment));
    final gone =
        issue != null &&
        comment != null &&
        item == null &&
        // GitHub's update of an issue is no older than what's posted there.
        !_IssueGlances._updatedOf(issue.issue).isBefore(at);
    return (
      at: at,
      head: _postedAt(_timeOf(at), url, gone: gone),
      words: item == null ? words : _IssueGlances._commentOf(item).body.trim(),
    );
  }

  /// The words on GitHub that [first], a note on [issue], is on, its post or a
  /// comment; null for a note on the whole issue, for a comment gone since, and
  /// for your own [posted] reply, which says itself ([_saidPosted]).
  _Said? _saidOnIssue(
    _IssueRead? issue,
    Map<String, Object?> first,
    _Posted? posted,
  ) {
    if (issue == null || first['element'] == _IssuePages.whole) return null;
    final item = _IssuePages._itemAt(issue, '${first['element']}');
    if (item == null) return null;
    // By its id: the project's copy of its issues keeps no address of one.
    if (posted?.comment case final comment?
        when first['element'] == _IssuePages.commentPlace(comment)) {
      return null;
    }
    final said = _IssueGlances._commentOf(item);
    return _saidBy(said.login, said.at, said.body);
  }

  /// Your last Post reply on [row]'s issue, or in its review's PR's
  /// Conversation; null for none, and for any other page.
  Future<_Posted?> _postedOn(Page row) async {
    final key = _decisions.reviews._issuePages._answersOn(row);
    if (key == null) return null;
    final yours = await _decisions.reviews._issueBoxes.of(key);
    return switch (yours?.repliedAt) {
      final at? => (
        at: at,
        url: yours!.repliedUrl,
        comment: yours.repliedComment,
        words: yours.repliedWords ?? '',
      ),
      null => null,
    };
  }

  /// [said], oldest first, each under its head.
  static List<String> _inOrder(List<_Said> said) => [
    for (final (_, each)
        in [...said.indexed]..sort((a, b) {
          final byTime = a.$2.at.compareTo(b.$2.at);
          return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
        }))
      _under(each.head, each.words),
  ];

  static String _under(String head, String words) =>
      words.isEmpty ? '[$head]' : '[$head]\n$words';

  /// [draft] as it stands on [row], then its agent's own from before your edit.
  List<String> _drafted(_Caller caller, Page row, _Draft draft) => [
    _under(
      '${draft.note == null ? _replyNamed(row) : 'the draft for GitHub'}'
      ', not posted · ${_wroteBy(caller, draft)}',
      draft.words,
    ),
    if (draft.before case (:final words, :final at, :final by))
      _under(
        '${by == caller.chatId ? 'your' : '${_by(caller, by)}\'s'} draft '
        'before that · ${_timeOf(at)}',
        words,
      ),
  ];

  /// Whose words [draft] is and since when: `edited by the owner at 16:07`.
  String _wroteBy(_Caller caller, _Draft draft) {
    final by = draft.yours ? 'the owner' : _by(caller, draft.by);
    final did = draft.before == null ? 'written' : 'edited';
    return '$did by $by at ${_timeOf(draft.at)}';
  }

  /// [caller]'s agent read [draft] on page [pageId] itself: it has it.
  Future<void> _hasRead(_Caller caller, int pageId, _Draft draft) =>
      _decisions._write(() async {
        final row = _pages._rows[pageId];
        if (row == null ||
            row.chatId != caller.chatId ||
            !_isOwed(row, draft)) {
          return;
        }
        await _pages._wentIn(row, const [], [_givenWith(row, draft, 0)]);
      });

  /// The thread of the caller's decision [id], whole, as each decision has
  /// one, [note] in it: the line `ruddr decision show` starts with, then
  /// your notes and answers, but those that wait, and its agent's replies.
  Future<String> _ofDecision(
    _Caller caller,
    String id,
    String note,
  ) => _decisions._write(() async {
    final row = _decisions._rowOf(caller, id);
    final heard = _decisions._heardIn(row);
    if (heard != caller.chatId) throw _whose(id, heard);
    final thread = await _decisions._threadOf(row);
    final gone = deletedIn(thread);
    final given = _decisions._givenOf(row);
    final said = {
      for (final entry in thread)
        if (entry case {
          'id': final String number,
          'kind': final kind,
        } when !gone.contains(number))
          if (kind == 'reply')
            number: _under(
              '$number · its agent, to ${entry['replyTo']} · '
                  '${_timeOf(_atOf(entry))}',
              '${entry['text'] ?? ''}',
            )
          else if ((kind == 'note' || kind == 'answer') &&
              !given.waits(entryNumberOf(number)))
            number: _under(
              '$number · the owner${kind == 'note' ? ', ${DecisionService._pinnedOf(row, entry)}' : '\'s answer, ${DecisionService._pickedOf(row, entry)}'} · '
              '${_timeOf(_atOf(entry))}',
              ChatImages.messageWith(
                '${_decisions._asGiven(heard, entry)['text'] ?? ''}',
                _decisions._pathsOf(row.chatId, entry),
              ),
            ),
    };
    if (!said.containsKey(note)) {
      throw DecisionService._notFound('$id has no note $note');
    }
    return [
      await _decisions._standingLineOf(caller, row),
      ...said.values,
    ].join('\n\n');
  });
}
