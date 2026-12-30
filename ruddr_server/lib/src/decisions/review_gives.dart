part of 'decision_service.dart';

/// A PR's review held by no chat, and its gives (S567; github-prs/p3 A;
/// github.md, *Pull requests, Collaborators*).
///
/// A click on a PR's row opens the project's review of it ([openPull]),
/// yours alone: no chat holds it ([PageHolder]), nothing runs, and your
/// marks, your notes and your drafts stay with it, your notes given to no
/// agent. Its box holds the ask, kept with it ([setAsk]).
///
/// Ask an agent gives it to a chat ([giveTo]): that chat's agent gets one
/// message, the ask, the PR and your notes no agent was given, of which only
/// what you wrote of the ask is yours ([askSent]; S900), and the review
/// becomes its page, its card there from then on, its later notes
/// going to that chat as any page's do. New reviewer ([startReviewer])
/// starts the chat it's given to, in its project, named after its PR, on
/// the card's picks. Undo ([takeBack]) gives it back to you, as it was
/// before the give: its notes and marks kept, those the message carried
/// owed again to the next give, and the message sent; a reviewer that
/// New reviewer started is stopped and deleted.
///
/// One review per PR: one a chat holds is given to that chat alone, and
/// its row's open offers that chat.
final class _ReviewGives {
  _ReviewGives(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  PageService get _pages => _reviews._pages;

  /// Each review's gives and starts of a reviewer, one after another: the
  /// same start again while the first is under way finds the chat it made
  /// (S591), and the same give its message (S714).
  final _starts = KeyedSerial<int>('reviewer starts');

  /// The line on changes, after the notes that go with an ask: which of
  /// them the agent acts on alone (n25).
  static const changesLine =
      'Where a note explicitly asks for a change, make it. Otherwise, '
      'discuss it with me before changing anything.';

  /// The line that goes after the notes on [page] with an ask: what you left
  /// in [changesLine]'s place ([PageService.setNotesLine]; A675), empty where
  /// you emptied it, else [changesLine].
  static String lineOf(Page page) => page.notesLineKept ?? changesLine;

  /// What goes with an ask for your notes on a page, [lines], a line each, by
  /// what the page keeps of the line on them, [kept]
  /// ([Page.notesLineKept]; A675): the [line] you wrote, one of your own words
  /// ([askSent]), with no space at either end; and the [rest], those notes,
  /// then [changesLine] where you left it as it came. Neither for no notes,
  /// and no line at all for one you emptied.
  static ({String line, List<String> rest}) withNotes(
    List<String> lines,
    String? kept,
  ) => (
    line: lines.isEmpty ? '' : kept?.trim() ?? '',
    rest: [
      if (lines.isNotEmpty) ...[
        lines.join('\n'),
        if (kept == null) changesLine,
      ],
    ],
  );

  /// Opens project [projectId]'s review of its repository's PR #[number]
  /// (S567): the one it has, as it stands, one dropped or closed brought
  /// back as [ReviewService.reopen] brings one back; else a new one, as
  /// GitHub says what the PR is ([ReviewService._pullReview]), its code
  /// read after, as an agent's open reads it (S712), held by no chat.
  /// Returns its page.
  ///
  /// Throws [AgentException] `invalid` for a project with no repository
  /// on GitHub, a topic another page holds, a server that reads no
  /// GitHub, or a PR gh can't read, `unavailable` where another go may.
  Future<Page> openPull(int projectId, int number) async {
    await _decisions._read.future;
    final repository = await _decisions.reviews._lanes._repositoryOf(
      projectId,
    );
    final address = ReviewService._addressOf(
      'https://github.com/$repository/pull/$number',
    );
    if (address == null || number < 1) {
      throw DecisionService._invalid(
        '$repository has no PR #$number to review',
      );
    }
    final topic = ReviewService._pullTopicOf(address);
    if (await _heldOf(projectId, topic, address) case final page?) {
      return page;
    }
    // Read before the decisions' write, which never waits on GitHub.
    final (:review, :pull) = await _reviews._pullReview(address);
    final opened = await _decisions._write(() async {
      if (_pages._pageOf(projectId, topic) != null) return null;
      return _pages._openWithNoFile(
        projectId,
        topic,
        kind: PageKind.review,
        chatId: null,
        beside: (inserted) async {
          final pageId = inserted.id!;
          _reviews._rows[pageId] = await _decisions.withSession(
            (session) =>
                Review.db.insertRow(session, review.copyWith(pageId: pageId)),
          );
        },
      );
    });
    // Another open made it meanwhile.
    if (opened == null) return (await _heldOf(projectId, topic, address))!;
    final pageId = opened.id!;
    _reviews._follow(pageId, pull: pull);
    return _pages._rows[pageId]!;
  }

  /// The review of [address] that project [projectId] has under [topic],
  /// as it stands, brought back when dropped or closed, as Reopen brings
  /// one back ([ReviewService._broughtBack]); null for none.
  ///
  /// Throws [AgentException] `invalid` for a page on [topic] that's
  /// another's.
  Future<Page?> _heldOf(
    int projectId,
    String topic,
    _PullAddress address,
  ) async {
    final held = _pages._pageOf(projectId, topic);
    if (held == null) return null;
    final pageId = held.id!;
    if (held.kind != PageKind.review ||
        !ReviewService._samePull(_reviews._rows[pageId]?.url, address)) {
      throw DecisionService._invalid(
        '$topic is another page\'s: one topic has one page',
      );
    }
    await _reviews._broughtBack(pageId);
    return _pages._rows[pageId];
  }

  /// Keeps [ask] as PR review [pageId]'s ask, its box's words, and tells
  /// every device following it ([ReviewState.ask]). Nothing changes when
  /// it holds [ask] already.
  ///
  /// Throws [AgentException]: `notFound` for no review [pageId]; `invalid`
  /// for one of no PR.
  Future<void> setAsk(int pageId, String ask) async {
    await _pullReviewOf(pageId);
    await _reviews._inReview(pageId, () => _keepAsk(pageId, ask));
  }

  /// Keeps [ask] on review [pageId]'s row, and tells its state again to
  /// the devices following it, once one read it.
  Future<void> _keepAsk(int pageId, String ask) async {
    final row = _reviews._rows[pageId]!;
    if (row.ask == ask) return;
    _reviews._rows[pageId] = await _reviews._updated(
      row.copyWith(ask: ask),
      (t) => [t.ask],
    );
    // A review no device has read yet tells its ask in its first snapshot.
    if (_reviews._read[pageId] == null) return;
    _reviews._tell(
      pageId,
      ReviewEvent(
        kind: ReviewEventKind.state,
        state: await _reviews._stateOf(pageId),
      ),
    );
  }

  /// Ask an agent, to chat [chatId] of its project: gives PR review
  /// [pageId] to it, with [ask], the box's words, kept as [setAsk] keeps
  /// them. In one of the decisions' writes, the review becomes that
  /// chat's page ([PageService._moveTo]), your notes' images going into
  /// its folder, and your notes no agent was given count as given; then
  /// its agent gets one message, as `agents.sendToChat` sends one
  /// for a note (L156), its draft kept: [ask], the PR's URL, those notes
  /// as a watch prints them, with their images' paths, then the line that
  /// goes after them, as it came. What you wrote, of [ask] and in place of
  /// that line, is your message in the chat, and the rest draws nothing there
  /// ([askSent]). A message that
  /// went nowhere gives the review back, as Undo does; one that may have gone
  /// in, its answer lost, or that the server's next start types, leaves it
  /// given ([_send]).
  /// With [keepAsk] false, as an ask about one of its checks, the review's
  /// own ask stays as it was (S698). The skills, commands and files you
  /// picked in [ask], its [chips], are written in that chat's agent's own
  /// form, as a message's are (S757). With [check], one of its checks by its
  /// row's id, the message names where that one's log is kept, so its agent
  /// asks GitHub nothing for it (S970; [_logLine]). Returns its page.
  ///
  /// With the app's [sendId], it's given once (S714): the same give again,
  /// as after an answer lost on the way, or a restart, whose message went
  /// already, gives nothing more, and answers with the page as it stands.
  /// A note you wrote between the two is still owed to its chat.
  ///
  /// Throws [AgentException]: `notFound` for no review [pageId], or no
  /// chat [chatId]; `invalid` for a review of no PR, a chat of another
  /// project, archived or deleted, a review another chat holds, or a
  /// message its chat refuses.
  Future<Page> giveTo(
    int pageId,
    int chatId,
    String ask, {
    List<MessageChip> chips = const [],
    bool keepAsk = true,
    String? sendId,
    String? check,
  }) => _starts.run(
    pageId,
    () => _giveTo(
      pageId,
      chatId,
      ask,
      chips: chips,
      keepAsk: keepAsk,
      sendId: sendId,
      check: check,
    ),
  );

  /// [giveTo], in review [pageId]'s turn of [_starts].
  Future<Page> _giveTo(
    int pageId,
    int chatId,
    String ask, {
    required List<MessageChip> chips,
    required bool keepAsk,
    required String? sendId,
    required String? check,
  }) async {
    await _pullReviewOf(pageId);
    final agents = _decisions.agents;
    if (agents == null) throw DecisionService._notFound('no chat $chatId');
    return agents.sendOnce.send(
      sendId,
      chatId,
      (attempt) => _giveOnce(
        pageId,
        chatId,
        ask,
        attempt,
        chips: chips,
        keepAsk: keepAsk,
        check: check,
      ),
      again: (_) => _pages._rows[pageId]!,
    );
  }

  /// [_giveTo]'s give, the first of its id, its message sent as [attempt].
  Future<Page> _giveOnce(
    int pageId,
    int chatId,
    String ask,
    SendAttempt attempt, {
    required List<MessageChip> chips,
    required bool keepAsk,
    required String? check,
  }) async {
    _checkTaker(pageId, chatId);
    final asked = MessageChips.bare(ask, chips);
    final log = await _logLine(pageId, check);
    final message = await _decisions._write(() async {
      final page = _pages._rows[pageId]!;
      if (page.holder case final holder? when holder != chatId) {
        throw refusal(
          AgentErrorKind.invalid,
          'chat $holder holds review ${page.topic}: one review a PR, given '
          'to the chat that holds it',
          says: 'Another chat has this review. Each pull request has one.',
        );
      }
      return _given(pageId, chatId, asked.text, reviewer: false, log: log);
    });
    if (keepAsk) await _reviews._inReview(pageId, () => _keepAsk(pageId, ask));
    await _send(pageId, chatId, message, asked.chips, attempt);
    return _pages._rows[pageId]!;
  }

  /// New reviewer's Start reviewer: launches [request] as `agents.launch`
  /// takes it, the card's role, agent, model and effort, in PR review
  /// [pageId]'s project's folder, named after its PR, then gives the
  /// review to the new chat as [giveTo] does, with [request]'s task as its
  /// ask, its chips with it (S757), kept as the review's own unless
  /// [keepAsk] is false: that message
  /// is the new chat's first. Its agent starts at once,
  /// and the message goes in once it's ready. Undo stops and deletes it
  /// ([takeBack]); so does a message that went nowhere. With [check], the
  /// message names where that check's log is kept, as [giveTo]'s does (S970).
  /// Returns the new chat's agent.
  ///
  /// With the app's [sendId], it starts once (S591), its chat's row keeping
  /// the id, as any launch's does (S629; [AgentService.launch]): the same
  /// start again, as after an answer lost on the way, or a restart, answers
  /// with the agent the first started, for as long as its chat holds the
  /// review.
  ///
  /// Throws [AgentException]: `notFound` for no review [pageId]; `invalid`
  /// for a review of no PR, one a chat holds, a server that starts no
  /// agents, a project with no folder, and as `agents.launch`.
  Future<AgentView> startReviewer(
    int pageId,
    LaunchRequest request, {
    bool keepAsk = true,
    String? sendId,
    String? check,
  }) => _starts.run(
    pageId,
    () => _startReviewer(
      pageId,
      request,
      keepAsk: keepAsk,
      sendId: sendId,
      check: check,
    ),
  );

  /// [startReviewer], in review [pageId]'s turn of [_starts].
  Future<AgentView> _startReviewer(
    int pageId,
    LaunchRequest request, {
    required bool keepAsk,
    required String? sendId,
    required String? check,
  }) async {
    final review = await _pullReviewOf(pageId);
    final agents = _decisions.agents;
    final page = _pages._rows[pageId]!;
    if (page.holder case final holder?) {
      if (agents != null &&
          sendId != null &&
          review.reviewerChatId == holder &&
          agents.chat(holder)?.sendId == sendId) {
        return agents.launch(request, sendId: sendId);
      }
      throw refusal(
        AgentErrorKind.invalid,
        'chat $holder holds review ${page.topic}: one review a PR, given '
        'to the chat that holds it',
        says: 'Another chat has this review. Each pull request has one.',
      );
    }
    if (agents == null) {
      throw DecisionService._invalid('the server starts no agents');
    }
    final folder = await _decisions.projects?.folderOf(page.projectId);
    if (folder == null) {
      throw refusal(
        AgentErrorKind.invalid,
        'project ${page.projectId} has no folder to start a reviewer in',
        says: 'This project has no folder, so no reviewer can start in it.',
      );
    }
    final ask = request.task ?? '';
    final asked = MessageChips.bare(ask, request.chips ?? const []);
    // Its first message is the give's, once its notes' images are in its
    // folder, which only its launch makes.
    final started = await agents.launch(
      request.copyWith(
        cwd: folder,
        name: switch (review.title) {
          final title? => startedNameOf(title),
          null => '#${_numberOf(review)}',
        },
        task: null,
        images: null,
        chips: null,
        session: null,
        stop: null,
        coordinatorChatId: null,
      ),
      sendId: sendId,
    );
    final chatId = started.chatId;
    final log = await _logLine(pageId, check);
    final AskSent message;
    try {
      message = await _decisions._write(() async {
        final now = _pages._rows[pageId]!;
        if (now.holder case final holder?) {
          throw refusal(
            AgentErrorKind.invalid,
            'chat $holder took review ${now.topic} meanwhile',
            says: 'Another chat took this review meanwhile.',
          );
        }
        return _given(pageId, chatId, asked.text, reviewer: true, log: log);
      });
    } on Object {
      await _deleted(chatId);
      rethrow;
    }
    if (keepAsk) await _reviews._inReview(pageId, () => _keepAsk(pageId, ask));
    // One that went nowhere gives the review back, which deletes it.
    await _send(pageId, chatId, message, asked.chips, SendAttempt());
    return started;
  }

  /// Undo of a give: PR review [pageId] is yours again, held by no chat,
  /// as it was before the give ([_ReviewGives]): its notes and marks kept,
  /// their images copied back into its own folder, and those the give
  /// counted as given owed again, the message sent. The chat it leaves
  /// keeps a line where its card stood; a reviewer [startReviewer]
  /// started for it is stopped and deleted, with none. One no chat holds
  /// stays as it is. Returns its page.
  ///
  /// Throws [AgentException]: `notFound` for no review [pageId]; `invalid`
  /// for one of no PR.
  Future<Page> takeBack(int pageId) async {
    await _pullReviewOf(pageId);
    final from = _pages._rows[pageId]!.holder;
    final reviewer = await _decisions._write(() async {
      final page = _pages._rows[pageId]!;
      final row = _reviews._rows[pageId]!;
      final holder = page.holder;
      if (holder == null) return null;
      final reviewer = row.reviewerChatId == holder ? holder : null;
      final moved = await _pages._moveTo(page, null, line: reviewer == null);
      await _pages._owedAgain(moved, row.givenBefore);
      _reviews._rows[pageId] = await _reviews._updated(
        row.copyWith(reviewerChatId: null, givenBefore: null),
        (t) => [t.reviewerChatId, t.givenBefore],
      );
      return reviewer;
    });
    _reviews._workMoved(pageId);
    if (from != null) _decisions.chatIssuesMoved?.call(from);
    if (reviewer != null) await _deleted(reviewer);
    return _pages._rows[pageId]!;
  }

  /// Gives review [pageId] to chat [chatId], in the decisions' write: it
  /// becomes that chat's page, unless it holds it already, and your notes
  /// no agent was given count as given, where they stood kept for Undo;
  /// with [reviewer], the chat counts as the one New reviewer started for
  /// it. A give to the chat that holds it already, as a second copy of the
  /// same ask, keeps what Undo gives back as the first give left it: where
  /// your notes stood before it, and the reviewer it started. Its
  /// language servers stay its own: the chat's pause stops them while it
  /// holds the review ([ReviewService._chatMoved]). Returns the message the
  /// chat gets, [ask] first, with no space at either end, with [log], the line
  /// on its check's log, after the PR's address.
  Future<AskSent> _given(
    int pageId,
    int chatId,
    String ask, {
    required bool reviewer,
    required String? log,
  }) async {
    var page = _pages._rows[pageId]!;
    final row = _reviews._rows[pageId]!;
    final again = page.holder == chatId;
    final before = again
        ? row.givenBefore ?? page.watchedUpTo
        : page.watchedUpTo;
    if (!again) page = await _pages._moveTo(page, chatId);
    final notes = await _pages._toGive(page);
    await _pages._wentIn(page, notes.wentIn, notes.drafts);
    _reviews._rows[pageId] = await _reviews._updated(
      row.copyWith(
        reviewerChatId: reviewer || (again && row.reviewerChatId == chatId)
            ? chatId
            : null,
        givenBefore: before,
      ),
      (t) => [t.reviewerChatId, t.givenBefore],
    );
    _reviews._workMoved(pageId);
    _decisions.chatIssuesMoved?.call(chatId);
    final number = _numberOf(row);
    final (:line, :rest) = withNotes(notes.lines, page.notesLineKept);
    return askSent(
      ask,
      boxes: {
        reviewAsk(number),
        // One of its checks, by the names they were last read with.
        for (final check
            in _reviews._checks.readOf(pageId)?.rows ??
                const <ReviewChecksRow>[])
          ...checkAsks(check.name, number),
      },
      line: line,
      rest: [row.url!, ?log, ...rest],
    );
  }

  /// What an ask about check [check] of review [pageId] says of its log to the
  /// agent it goes to (S970): how to read it here, so that GitHub isn't asked
  /// for it. Null for an ask about no check, and for one with no log kept.
  Future<String?> _logLine(int pageId, String? check) async {
    if (check == null) return null;
    return switch (await _reviews._opened.logFor(pageId, check)) {
      (:final name, :final path) =>
        'The log of $name is kept here, so don\'t ask GitHub for it: read it '
            'with `gzip -dc ${shellWord(path)}`.',
      null => null,
    };
  }

  /// Sends [message], with [chips] in your words of it, to chat
  /// [chatId], its draft kept, as the app sends a note's (L156),
  /// as [attempt]. One that fails is rethrown, and where it went nowhere, it
  /// gives review [pageId] back to you, as Undo does. One whose answer was
  /// lost may have gone in, and one the server's stop broke off goes in as
  /// it starts: the review stays that chat's, as a thread stays yours in
  /// ([SendAttempt.wentNowhere]).
  Future<void> _send(
    int pageId,
    int chatId,
    AskSent message,
    List<MessageChip> chips,
    SendAttempt attempt,
  ) async {
    try {
      await _decisions.agents!.sendToChat(
        chatId,
        message.yours,
        after: message.after,
        chips: message.yours.isEmpty ? const [] : chips,
        keepsDraft: true,
        attempt: attempt,
      );
    } on Object {
      if (attempt.wentNowhere) await takeBack(pageId);
      rethrow;
    }
  }

  /// Deletes chat [chatId], a reviewer New reviewer started, or a
  /// coordinator an issue's Start did (S579), as Delete does (S101): its
  /// agent ends. A failure is logged.
  Future<void> _deleted(int chatId) async {
    final delete = _decisions.deleteChat;
    if (delete == null) return;
    try {
      await delete(chatId);
    } on Object catch (error) {
      _decisions._log('could not delete chat $chatId: $error');
    }
  }

  /// Throws [AgentException] unless chat [chatId] may take review
  /// [pageId] ([_checkChat]).
  void _checkTaker(int pageId, int chatId) =>
      _checkChat(_pages._rows[pageId]!.projectId, chatId, 'a review');

  /// Throws [AgentException] unless chat [chatId] may take [what], work of
  /// project [projectId]'s, a review or an issue (S579): `notFound` for no
  /// such chat; `invalid` for one of another project, archived or
  /// deleted.
  void _checkChat(int projectId, int chatId, String what) {
    final agents = _decisions.agents;
    final chat = agents?.chat(chatId);
    if (agents == null || chat == null) {
      throw DecisionService._notFound('no chat $chatId');
    }
    if (chat.projectId != projectId ||
        chat.deletedAt != null ||
        agents.rowOf(chatId)?.archivedAt != null) {
      throw refusal(
        AgentErrorKind.invalid,
        'chat $chatId isn\'t one of project $projectId\'s chats to give '
        '$what to',
        says: 'That chat isn\'t one of this project\'s any more.',
      );
    }
  }

  /// PR review [pageId]'s row, once the rows kept were read.
  ///
  /// Throws [AgentException]: `notFound` for no review [pageId]; `invalid`
  /// for one of no PR, which its chat always holds.
  Future<Review> _pullReviewOf(int pageId) async {
    final row = await _reviews._reviewOf(pageId);
    if (row.source != ReviewSource.pr) {
      throw refusal(
        AgentErrorKind.invalid,
        'review $pageId is a branch\'s: only a PR\'s review is given',
        says: 'Only a pull request\'s review can be given to a chat.',
      );
    }
    return row;
  }

  /// [review]'s PR's number, from its URL.
  static int _numberOf(Review review) =>
      ReviewService._addressOf(review.url ?? '')?.number ?? 0;
}
