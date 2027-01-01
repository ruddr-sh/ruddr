part of 'decision_service.dart';

/// Your first note on an issue, which asks who answers it (S591): it goes
/// with the issue to the chat that takes it. On [element], as
/// [PageService.note] takes an issue's, and the [words] you selected there;
/// with [draft], a Draft reply, whose [text] may be blank.
final class FirstNote {
  const FirstNote({
    required this.element,
    required this.text,
    this.words,
    this.images = const [],
    this.chips = const [],
    this.draft = false,
    this.takes,
  });

  final String element;
  final String text;
  final QuotedWords? words;
  final List<ChatImage> images;
  final List<MessageChip> chips;
  final bool draft;

  /// Which draft of the issue's box it takes ([_IssuePages._boxOf]).
  final int? takes;
}

/// An issue's page (S591; github.md, *An issue, opened*): your notes on the
/// words of its post and its comments, and on the whole issue, each a
/// thread as a page's are (threads.md), one more place they stand on.
///
/// It's made as you first open the issue ([open]), or as your first note
/// asks who answers ([noteTo]), one an issue of a project's repository: one
/// that reads another repository from then on has another page for that
/// one's issue of the same number. No chat holds it
/// ([PageHolder]) until Start gives the issue to one (S579;
/// [_IssueLists.giveTo]): the page goes with it ([_given]), and the notes
/// already there go in that chat's one message. From then on each goes to
/// that chat as a page's note does, and its agent answers with `ruddr note
/// reply`. Undo gives it back to you as it was ([_takenBack]).
///
/// It has no file and no versions. A note keeps the words it's on, whose
/// they are and where they started, and is found again after an edit on
/// GitHub, or said to be gone ([_checked]); its thread stays either way.
///
/// Its agent's reply for GitHub, `ruddr note draft` on one of its notes, is
/// the issue's one reply ([_IssueGlances]), never a draft of its thread.
final class _IssuePages {
  _IssuePages(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  PageService get _pages => _reviews._pages;

  _IssueLists get _lists => _reviews._issueLists;

  _IssueGlances get _glances => _reviews._glances;

  /// The place of a note on the whole issue, from its box's Note.
  static const whole = 'issue';

  /// The place of a note on the issue's opening post.
  static const post = 'post';

  /// The place of a note on comment [id], as GitHub numbers it: `comment-701`.
  static String commentPlace(int id) => 'comment-$id';

  /// [commentPlace], read back.
  static final _comment = RegExp(r'^comment-(\d+)$');

  /// Where each note's words stand, when not as written, by its page and
  /// its id, as the database keeps them.
  final _places = <int, Map<String, IssueNotePlace>>{};

  /// Each page's checks of its notes' words, one after another.
  final _checks = KeyedSerial<int>('issue notes');

  /// The topic a new page of issue [key]'s takes, as `issue-harbor-5` for
  /// `mira/harbor`'s; with its owner too, `issue-sam-harbor-5`, where the
  /// project's page of another repository's issue has that one, as a fork's
  /// source and the fork share their name.
  String _topicFor(_IssueKey key) {
    final [owner, name] = key.repository.split('/');
    final short = 'issue-${ReviewService._slugOf(name)}-${key.number}';
    return _pages._pageOf(key.projectId, short)?.kind == PageKind.issue
        ? 'issue-${ReviewService._slugOf('$owner-$name')}-${key.number}'
        : short;
  }

  /// Takes where the notes' words stand, [rows], as the decisions start.
  void _take(List<IssueNotePlace> rows) {
    _places.clear();
    for (final row in rows) {
      (_places[row.pageId] ??= {})[row.note] = row;
    }
  }

  /// Issue [key]'s page, null for none yet.
  Page? _pageOf(_IssueKey key) => _pages._rows.values
      .where(
        (page) =>
            page.projectId == key.projectId &&
            page.issue == key.number &&
            page.repository == key.repository,
      )
      .firstOrNull;

  /// The chat that holds project [projectId]'s issue [number]'s page; null
  /// for none.
  int? chatOf(int projectId, int number) => _pages._rows.values
      .where((page) => page.projectId == projectId && page.issue == number)
      .firstOrNull
      ?.holder;

  /// The issue [page], an issue's, is of.
  static _IssueKey _keyOf(Page page) => (
    projectId: page.projectId,
    repository: page.repository!,
    number: page.issue!,
  );

  /// Opens project [projectId]'s issue [number]'s page: the one it has, else
  /// a new one, held by the chat Start gave the issue to, or by none.
  /// Returns it.
  ///
  /// With its [repository], it's that one's issue, whichever the project
  /// reads now (S709).
  ///
  /// Throws [AgentException]: `invalid` for a project with no repository on
  /// GitHub, or a topic another page holds; `notFound` for no such issue;
  /// `failed` for one GitHub can't read now.
  Future<Page> open(int projectId, int number, {String? repository}) =>
      _lists._starts.run(
        projectId,
        () => _opened(projectId, number, repository: repository),
      );

  /// [open], in project [projectId]'s Start and Undo turn.
  Future<Page> _opened(int projectId, int number, {String? repository}) async {
    final key = await _glances.keyOf(
      projectId,
      number,
      repository: repository,
    );
    if (_pageOf(key) case final held?) return held;
    await _glances.held(key);
    await _lists._linksOf(projectId);
    final chatId = _lists.chatOf(projectId, key.repository, number);
    return _decisions._write(() async {
      if (_pageOf(key) case final held?) return held;
      final topic = _topicFor(key);
      if (_pages._pageOf(projectId, topic) != null) {
        throw DecisionService._invalid(
          '$topic is another page\'s: one topic has one page',
        );
      }
      return _pages._openWithNoFile(
        projectId,
        topic,
        kind: PageKind.issue,
        chatId: chatId,
        issue: key,
      );
    });
  }

  /// Your first note on project [projectId]'s issue [number], and the chat
  /// that answers it: [note], as [PageService.note] takes it, and the issue
  /// given to chat [chatId] as [_IssueLists.giveTo] gives it, the note in
  /// that chat's one message. Undo gives the issue and its page back to
  /// you, the note kept. A message its chat refuses leaves the note on the
  /// issue, for the next chat; the same [sendId] again gives that note,
  /// never a second. Returns the note's entry.
  ///
  /// Throws [AgentException] as [open], [PageService.note] and
  /// [_IssueLists.giveTo] do, and `invalid` for a page a chat holds, one that's
  /// archived apart, which lets go of the issue ([_IssueLists._letGo]; S1020): a
  /// note on it goes through [PageService.note].
  Future<PageEntry> noteTo(
    int projectId,
    int number,
    int chatId,
    FirstNote note, {
    String? sendId,
  }) async {
    final box = await _boxOf(
      projectId,
      number,
      note.element,
      takes: note.takes,
    );
    return _lists._starts.run(
      projectId,
      () => _notedTo(projectId, number, chatId, note, sendId, box),
    );
  }

  /// [noteTo], in project [projectId]'s Start and Undo turn, [box] the draft
  /// it took.
  Future<PageEntry> _notedTo(
    int projectId,
    int number,
    int chatId,
    FirstNote note,
    String? sendId,
    int? box,
  ) async {
    final page = await _opened(projectId, number);
    if (page.holder case final holder?) {
      final sent = entrySentAs(
        await _pages._threadOf(page),
        sendId,
      );
      if (sent != null) return PageService._entryOf(sent);
      if (_reviews._stands(holder)) {
        throw refusal(
          AgentErrorKind.invalid,
          'chat $holder answers on #$number: your note goes to it as any note '
          'on its page does',
          says:
              'Another chat answers on #$number already. Your note goes to it, as any note on its page does.',
        );
      }
    }
    _reviews._gives._checkChat(projectId, chatId, 'an issue');
    // One closed since goes to no chat, so nothing is kept for one.
    await _lists._issueOf(projectId, number);
    await _lists._letGo(projectId, (page.repository!, number));
    final noted = await _firstNote(page, note, sendId: sendId, box: box);
    await _lists._give(projectId, number, chatId, '');
    await _boxSent(page, noted.box);
    return noted.entry;
  }

  /// Which draft your note on [element] of project [projectId]'s issue
  /// [number] takes from the issue's box, by its number, as the note comes,
  /// before anything it waits for ([_IssueBoxes.standing]): one on the whole
  /// issue is the box's. One that says which it [takes], as the device that sent
  /// it knew the box, takes that alone (S832). Null for a note on its post or a
  /// comment, for a box that holds nothing, and for one another device wrote in
  /// since.
  Future<int?> _boxOf(
    int projectId,
    int number,
    String element, {
    String? repository,
    int? takes,
  }) async {
    if (element != whole) return null;
    final stands = await _reviews._issueBoxes.standing(
      await _glances.keyOf(projectId, number, repository: repository),
    );
    return takes == null || takes == stands ? stands : null;
  }

  /// Your [note] on [page], an issue's no chat holds, which goes with the
  /// issue to the chat that takes it: the [box]'s draft it took keeps its
  /// words until then ([_boxSent]).
  Future<({PageEntry entry, int? box})> _firstNote(
    Page page,
    FirstNote note, {
    String? sendId,
    required int? box,
  }) => _pages._noted(
    page.id!,
    version: 1,
    path: note.element,
    element: note.element,
    words: note.words,
    text: note.text,
    images: note.images,
    chips: note.chips,
    sendId: sendId,
    draft: note.draft,
    box: box,
  );

  /// Takes [note] back from [page], as the start it was the first note of
  /// failed.
  Future<void> _unnoted(Page page, PageEntry note) => _decisions._write(
    () => _pages._deleteFrom(
      _pages._rows[page.id] ?? page,
      note.id!,
      of: note.id!,
    ),
  );

  /// A note of yours on [page], an issue's or a PR's review's, went with the
  /// box's draft numbered [box]: its words go, on every device, but any written
  /// since. None goes with null.
  Future<void> _boxSent(Page page, int? box) async {
    if (box == null) return;
    await _reviews._issueBoxes.cleared(_answersOn(page)!, box);
  }

  /// What a reply drafted from [page] is on: its issue, or the PR its review is
  /// of (A784); null for any other page.
  _IssueKey? _answersOn(Page page) => switch (page.kind) {
    PageKind.issue => _keyOf(page),
    PageKind.review => _reviews._unposted._pullOf(page),
    PageKind.file || PageKind.unknown => null,
  };

  /// Draft reply on project [projectId]'s issue [number]: your [text], which
  /// may be blank, asks its agent for your reply on GitHub, in note [note]'s
  /// thread, or, with none, in a new note on the whole issue, as the box's
  /// Note asks it. It goes to the agent as a note does. With a reply
  /// waiting already, the ask is to write that one again (n34): there's
  /// never a second. Its [chips] go as a note's do (S757), its [sendId] is
  /// taken once (S491), and it [takes] the box's draft, or with [keepsDraft]
  /// leaves the box as it is, as [PageService.note] does. Returns its entry.
  ///
  /// Throws [AgentException] as [open] does, `notFound` for no such note,
  /// and `invalid` for a chip refused.
  Future<PageEntry> askDraft(
    int projectId,
    int number,
    String? note,
    String text, {
    List<MessageChip> chips = const [],
    String? repository,
    String? sendId,
    bool keepsDraft = false,
    int? takes,
  }) async {
    MessageChips.refuseCommands(chips);
    final box = note != null || keepsDraft
        ? null
        : await _boxOf(
            projectId,
            number,
            whole,
            repository: repository,
            takes: takes,
          );
    final page = await open(projectId, number, repository: repository);
    if (note == null) {
      final asked = await _firstNote(
        page,
        FirstNote(element: whole, text: text, chips: chips, draft: true),
        sendId: sendId,
        box: box,
      );
      await _boxSent(page, asked.box);
      return asked.entry;
    }
    final waiting = await _glances.replyWaiting(_keyOf(page));
    return _decisions._write(() async {
      final row = await _pages._pageById(page.id!);
      final thread = await _pages._threadOf(row);
      if (entrySentAs(thread, sendId) case final sent?) {
        return PageService._entryOf(sent);
      }
      return _pages._addToThread(row, {
        'kind': 'write',
        'id': 'n${nextEntryNumber(thread)}',
        'note': PageService._starterOf(row, thread, note),
        'draft': true,
        'again': ?waiting,
        ..._pages._yours(row, text, chips),
        'sendId': ?sendId,
      });
    });
  }

  /// The words of your reply that waits on what [page] answers, yours or an
  /// agent's ([_answersOn]); null for none.
  Future<String?> _waitingOf(Page page) async => switch (_answersOn(page)) {
    final key? => await _glances.replyWaiting(key),
    null => null,
  };

  /// The reply for GitHub [caller]'s agent drafted, [markdown], on note [id]
  /// of issue page [row], as `ruddr note draft` puts it: the issue's one reply,
  /// in place of an agent's before it, which waits for your Post; on a PR's
  /// review itself, your comment in its Conversation, by the same rule (A784).
  /// It's its agent's word for you, as a reply is. Returns the note's full id,
  /// as `issue-harbor-5/n3`.
  ///
  /// Throws [AgentException]: `notFound` for no such note; `invalid` for no
  /// Markdown, or while words of yours stand there that no Draft reply on this
  /// note gave it to write again ([_IssueGlances.drafted]; A620).
  Future<String> _drafted(
    _Caller caller,
    Page row,
    String id,
    String markdown,
  ) async {
    final words = DecisionService.trimmedMarkdown(markdown);
    if (words.isEmpty) {
      throw DecisionService._invalid('draft needs its Markdown');
    }
    final thread = await _pages._threadOf(row);
    final note = PageService._starterOf(row, thread, id);
    final asked = PageService._draftAskIn(thread, note);
    final at = await _glances.drafted(
      _answersOn(row)!,
      words,
      by: caller.chatId,
      again: asked?['again'] as String?,
    );
    unawaited(_decisions.agents?.forYou(row.chatId, ForYouKind.reply, at));
    return '${row.topic}/$note';
  }

  /// Where a note of yours on issue page [page] goes, as its entry keeps it:
  /// on [element], the whole issue, its post or a comment, its author with
  /// it, and on the [words] you selected there; a [draft] ask's, with the
  /// reply that waits already, which it's to write again.
  ///
  /// Throws [AgentException]: `invalid` for no such place; `notFound` for a
  /// comment the issue doesn't have.
  Future<Map<String, Object?>> _placeFor(
    Page page,
    String element,
    QuotedWords? words, {
    bool draft = false,
  }) async {
    final key = _keyOf(page);
    final again = draft ? await _glances.replyWaiting(key) : null;
    if (element == whole) {
      return {'path': whole, 'element': whole, 'again': ?again};
    }
    if (element != post && !_comment.hasMatch(element)) {
      throw DecisionService._invalid(
        'a note on an issue is on $whole, $post or comment-<id>, not $element',
      );
    }
    final said = _saidAt(await _glances.held(key), element);
    if (said == null) {
      throw DecisionService._notFound('#${key.number} has no $element');
    }
    return {
      'path': element,
      'element': element,
      'author': said.author,
      'words': ?wordsKept(words),
      'again': ?again,
    };
  }

  /// The post or the comment at [element] of an issue as last [read], as GitHub
  /// gives it; null for a comment it doesn't have.
  static Map<String, Object?>? _itemAt(_IssueRead read, String element) =>
      switch (_comment.firstMatch(element)?.group(1)) {
        null => read.issue,
        final id =>
          read.comments.where((each) => '${each['id']}' == id).firstOrNull,
      };

  /// The Markdown at [element] of an issue as last [read], and its author;
  /// null for a comment it doesn't have.
  static ({String body, String author})? _saidAt(
    _IssueRead read,
    String element,
  ) {
    final item = _itemAt(read, element);
    if (item == null) return null;
    return (
      body: item['body'] as String? ?? '',
      author: _IssueGlances._loginOf(item) ?? 'ghost',
    );
  }

  /// What a note of yours in [entry] is on, as its agent is told it: `the
  /// issue`, `the words “north basin” in its post, by mira`, or `tove's
  /// comment`.
  static String _onOf(Map<String, Object?> entry) {
    if (entry['element'] == whole) return 'the issue';
    final on = entry['element'] == post
        ? 'its post, by ${entry['author']}'
        : '${entry['author']}\'s comment';
    return '${PageService._onWordsOf(entry)}$on';
  }

  /// The call that answers [entry], your Draft reply on [row], an issue's page
  /// or a PR's review, in the thread
  /// of note [note], on lines of its own, with the reply it's to write
  /// again, if one waited as you asked, [edited] saying that you did, and
  /// when (S979).
  static String _draftAskOf(
    Page row,
    Map<String, Object?> entry,
    Object? note,
    String edited,
  ) {
    final waiting = switch (entry['again']) {
      final String words =>
        '\n  It takes the place of the one that waits$edited:\n'
            '${_NoteReads.quoted(words)}',
      _ => '',
    };
    return '\n  Draft reply: draft it for GitHub with `ruddr note draft '
        '${row.topic}/$note`; it waits for the owner\'s Post reply.$waiting';
  }

  /// Whether [entry], your Draft reply, quotes [draft] itself, as the reply
  /// it's to write again ([_draftAskOf]).
  static bool _quotes(Map<String, Object?> entry, _Draft draft) =>
      entry['draft'] == true && entry['again'] == draft.words;

  // ---- An agent joins, and leaves.

  /// Gives [link]'s issue's page, if it has one, to the chat it links the
  /// issue to: it becomes that chat's, and your notes no agent was given
  /// count as given. Returns those notes as the chat's message holds them,
  /// a line each, what the page keeps of the line on them
  /// ([Page.notesLineKept]), and where they stood before, for Undo; null for
  /// no page.
  Future<({List<String> lines, String? kept, int before})?> _given(
    IssueChat link,
  ) => _decisions._write(() async {
    var page = _pageOf(_linkedBy(link));
    if (page == null) return null;
    final before = page.watchedUpTo;
    if (page.holder != link.chatId) {
      page = await _pages._moveTo(page, link.chatId, line: false);
    }
    final notes = await _pages._toGive(page);
    await _pages._wentIn(page, notes.wentIn, notes.drafts);
    return (lines: notes.lines, kept: page.notesLineKept, before: before);
  });

  /// The issue [link] gives to its chat.
  static _IssueKey _linkedBy(IssueChat link) => (
    projectId: link.projectId,
    repository: link.repository,
    number: link.number,
  );

  /// [link]'s issue's page is yours again, held by no chat, as [_given] is
  /// taken back. [undone], by Undo or a message that didn't go, its notes
  /// that went with the issue are owed again to the next chat, but the
  /// first note its Start made, which goes, unless it [keepsFirst], as one you
  /// didn't undo yourself (S1020). Else, its chat deleted, each stays given.
  Future<void> _takenBack(
    IssueChat link, {
    required bool undone,
    bool keepsFirst = false,
  }) => _decisions._write(() async {
    final page = _pageOf(_linkedBy(link));
    if (page == null || page.holder != link.chatId) return;
    final row = await _pages._moveTo(page, null, line: false);
    if (!undone) return;
    await _pages._owedAgain(row, link.givenBefore);
    if (link.firstNote case final note? when !keepsFirst) {
      await _pages._deleteFrom(row, note, of: note);
    }
  });

  // ---- Its words, as GitHub edits them.

  /// The entries of issue page [row]'s [thread], as the app gets them: each
  /// note with where its words stand now ([_places]).
  List<PageEntry> _entriesOf(Page row, List<Map<String, Object?>> thread) => [
    for (final line in thread) _placed(row, PageService._entryOf(line)),
  ];

  /// [entry] of [row], a note's with where its words stand now.
  PageEntry _placed(Page row, PageEntry entry) =>
      switch (_places[row.id]?[entry.id]) {
        final place? when entry.kind == PageEntryKind.note => entry.copyWith(
          movedTo: place.movedTo,
          goneAt: place.goneAt,
        ),
        _ => entry,
      };

  /// Issue [key] was read from GitHub as [read]: the notes on its words, on
  /// its page if it has one, are found in it again, and the page takes its
  /// title.
  void issueRead(_IssueKey key, _IssueRead read) {
    final page = _pageOf(key);
    if (page == null) return;
    unawaited(
      _checks.run(page.id!, () => _checked(page.id!, read)).catchError((
        Object error,
      ) {
        _decisions._log('${page.topic}: its notes not found again: $error');
      }),
    );
  }

  /// Issue page [row]'s title: its issue's number and title, as last read,
  /// its number alone before that.
  String _titleOf(Page row) => switch (_glances._read[_keyOf(row)]) {
    final read? => '#${row.issue} ${read.issue['title'] ?? ''}'.trim(),
    null => row.title ?? '#${row.issue}',
  };

  /// Finds each note on page [pageId]'s issue's words in the issue as
  /// [read]: where they start now, or that they're gone, and since when;
  /// each that moved is kept, and told to the page's watches.
  Future<void> _checked(int pageId, _IssueRead read) => _decisions._write(
    () async {
      final row = _pages._rows[pageId];
      if (row == null) return;
      if (_titleOf(row) != row.title) await _pages._told(row);
      final thread = await _pages._threadOf(row);
      final gone = deletedIn(thread);
      for (final entry in thread) {
        final id = entry['id'];
        if (entry['kind'] != 'note' ||
            id is! String ||
            gone.contains(id) ||
            entry['element'] == whole) {
          continue;
        }
        final held = _places[pageId]?[id];
        final now = _foundIn(read, entry);
        if (now.gone == (held?.goneAt != null) && now.at == held?.movedTo) {
          continue;
        }
        await _keep(
          pageId,
          id,
          held,
          movedTo: now.at,
          goneAt: now.gone ? _decisions._now().toUtc() : null,
        );
        _pages._tell(
          row,
          PageViewEvent(
            kind: PageViewEventKind.entry,
            entry: _placed(row, PageService._entryOf(entry)),
          ),
        );
      }
    },
  );

  /// Where the words of [entry], a note's, are in the issue as [read]: `at`
  /// where they start now, null where they stand as written or are `gone`.
  /// Words that moved are found where they stand nearest to where they
  /// were, as the same words may stand twice. A note on a whole post or
  /// comment is gone with it alone.
  static ({int? at, bool gone}) _foundIn(
    _IssueRead read,
    Map<String, Object?> entry,
  ) {
    final said = _saidAt(read, '${entry['element']}');
    if (said == null) return (at: null, gone: true);
    final words = wordsIn(entry);
    // An edit may leave the text shorter than where they started.
    if (words == null ||
        words.start <= said.body.length &&
            said.body.startsWith(words.text, words.start)) {
      return (at: null, gone: false);
    }
    int? nearest;
    for (
      var at = said.body.indexOf(words.text);
      at >= 0;
      at = said.body.indexOf(words.text, at + 1)
    ) {
      if (nearest == null ||
          (at - words.start).abs() < (nearest - words.start).abs()) {
        nearest = at;
      }
    }
    return (at: nearest, gone: nearest == null);
  }

  /// Keeps where note [note]'s words on page [pageId] stand, in place of
  /// [held]: [movedTo], or gone since [goneAt]; as written with neither.
  Future<void> _keep(
    int pageId,
    String note,
    IssueNotePlace? held, {
    required int? movedTo,
    required DateTime? goneAt,
  }) async {
    final places = _places[pageId] ??= {};
    if (movedTo == null && goneAt == null) {
      if (held == null) return;
      await _decisions.withSession(
        (session) => IssueNotePlace.db.deleteRow(session, held),
      );
      places.remove(note);
      return;
    }
    places[note] = await _decisions.withSession(
      (session) => held == null
          ? IssueNotePlace.db.insertRow(
              session,
              IssueNotePlace(
                pageId: pageId,
                note: note,
                movedTo: movedTo,
                goneAt: goneAt,
              ),
            )
          : IssueNotePlace.db.updateRow(
              session,
              held.copyWith(movedTo: movedTo, goneAt: goneAt),
            ),
    );
  }

  /// Done once each check of the notes' words under way ended.
  Future<void> close() => _checks.idle;
}

/// The words on an issue's box's Reply side ([_IssueBoxes.replyTyped]).
typedef _ReplyTyped = ({
  String words,
  DateTime at,
  int draft,
  DateTime? edits,
  bool pictures,
});

/// What's written with an issue's box, in the same [Transaction].
typedef _AlsoWrites = Future<void> Function(Session session, Transaction? tx);

/// What's yours in each issue, on every device (S591; github.md, *An
/// issue, opened*): how far you've read it ([seen]), and the words you left
/// in its box ([setDraft]), kept as a chat's draft is, by the same piece
/// ([BoxDrafts]). Each glance of the issue is told of both.
final class _IssueBoxes {
  _IssueBoxes(this._reviews);

  final ReviewService _reviews;

  DecisionService get _decisions => _reviews._decisions;

  _IssueGlances get _glances => _reviews._glances;

  /// Each issue's row, once read: null for none.
  final _rows = <_IssueKey, IssueYours?>{};

  /// What each repository's reads gave of its issues, kept one after
  /// another ([issuesRead]).
  final _reads = KeyedSerial<String>('issue titles');

  /// Each issue's writes of how far you've read it, one after another.
  final _seen = KeyedSerial<_IssueKey>('issue places');

  late final _drafts = BoxDrafts<_IssueKey>(
    _decisions._now,
    name: 'issue boxes',
    images: _decisions.images,
  );

  /// Issue [key]'s row, read from the database once; null for none.
  Future<IssueYours?> of(_IssueKey key) async {
    if (_rows.containsKey(key)) return _rows[key];
    final row = await _decisions.withSession(
      (session) => IssueYours.db.findFirstRow(
        session,
        where: (t) =>
            t.projectId.equals(key.projectId) &
            t.repository.equals(key.repository) &
            t.number.equals(key.number),
      ),
    );
    final now = row == null || !await _went(key, row)
        ? row
        : row.copyWith(
            draft: null,
            draftVersion: row.draftVersion + 1,
            draftNote: false,
            draftImages: null,
            draftChips: null,
            draftExtra: null,
            draftWrite: null,
          );
    // A write meanwhile holds the newer.
    return _rows.containsKey(key) ? _rows[key] : _rows[key] = now;
  }

  /// Whether the draft in [row], issue [key]'s, went, though the box's own
  /// write was cut, or refused by a full disk (S802): what took it keeps its
  /// number, as a chat's message does ([SentMessage.draftVersion]), a note of
  /// yours on the whole issue, whose chat has it, or on a PR's review itself,
  /// whoever has that (A784), or the reply that waits for
  /// Post. Never by when they were written: a draft is dated by when it was
  /// typed (A589), and one typed before a note went out can come after it.
  Future<bool> _went(_IssueKey key, IssueYours row) async {
    if (row.draft == null && row.draftImages == null) return false;
    final draft = row.draftVersion;
    final replied = await _decisions.withSession(
      (session) => IssueReplyDraft.db.count(
        session,
        where: (t) =>
            t.projectId.equals(key.projectId) &
            t.repository.equals(key.repository) &
            t.number.equals(key.number) &
            t.draftVersion.equals(draft),
      ),
    );
    if (replied > 0) return true;
    final issue = _reviews._issuePages._pageOf(key);
    final page = issue?.holder == null
        ? _reviews._unposted._reviewOf(key)
        : issue;
    if (page == null) return false;
    final thread = await _decisions.pages._threadOf(page);
    final gone = deletedIn(thread);
    return thread.any(
      (entry) => entry['box'] == draft && !gone.contains(entry['id']),
    );
  }

  /// Which draft stands in issue [key]'s box, by its number, once the writes
  /// before are stored: the one that what goes from the box now takes, and
  /// keeps the number of ([_went]). Null for a box that holds nothing.
  Future<int?> standing(_IssueKey key) async {
    await of(key);
    int? draft;
    await _drafts.after(key, () async {
      final row = _rows[key];
      if (row?.draft == null && row?.draftImages == null) return;
      draft = row!.draftVersion;
    });
    return draft;
  }

  /// Issue [key]'s row as held, once [of] read it.
  IssueYours? heldOf(_IssueKey key) => _rows[key];

  /// The words in issue [key]'s box, and their side, as a glance tells
  /// them: none, numbered 0, before any were written.
  ChatDraft draftOf(_IssueKey key) {
    final row = _rows[key];
    return ChatDraft(
      text: row?.draft ?? '',
      at: row?.draftAt ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      version: row?.draftVersion ?? 0,
      staged: const [],
      images: [...?row?.draftImages],
      chips: [...?row?.draftChips],
      extra: row?.draftExtra,
      write: row?.draftWrite,
    );
  }

  /// The pictures every issue's box holds (S748), read from the database: a
  /// row is only held once its issue was opened.
  Future<Set<String>> pictures() async => {
    for (final row in await _decisions.withSession(
      (session) => IssueYours.db.find(
        session,
        where: (t) => t.draftVersion > 0,
      ),
    ))
      for (final image in row.draftImages ?? const <DraftImage>[]) image.id,
  };

  /// Replaces the words in project [projectId]'s issue [number]'s box with
  /// [text], written on its Note side with [note], else on its Comment side,
  /// and its [images], [chips] and [extra] as a chat's draft takes them
  /// (S748; [AgentService.setDraft]). The last write wins, from any device,
  /// or the words typed last where a device held them, [typed] before now, as
  /// a chat's draft's does. Returns the draft stored, which each glance is
  /// told, or the one that stands.
  ///
  /// Throws [AgentException]: `invalid` for a project with no repository on
  /// GitHub; `notFound` for a picture the server keeps no more.
  Future<ChatDraft> setDraft(
    int projectId,
    int number,
    String text, {
    required bool note,
    String? repository,
    List<DraftImage>? images,
    List<MessageChip>? chips,
    String? extra,
    DraftTyped? typed,
  }) async {
    final key = await _glances.keyOf(
      projectId,
      number,
      repository: repository,
    );
    _decisions.images?.checkHeld([...?images?.map((image) => image.id)]);
    return _setDraft(
      key,
      text,
      note: note,
      images: images,
      chips: chips,
      extra: extra,
      typed: typed,
    );
  }

  /// [setDraft] of issue [key]'s box, its words written now, or [at]; or, with
  /// [went], what empties it of the draft of that number, a newer one staying;
  /// or, with [undo], what [undone] puts back in it, what it holds staying.
  Future<ChatDraft> _setDraft(
    _IssueKey key,
    String text, {
    required bool note,
    DateTime? at,
    List<DraftImage>? images,
    List<MessageChip>? chips,
    String? extra,
    DraftTyped? typed,
    int? went,
    ({String id, _AlsoWrites? also})? undo,
  }) async {
    await of(key);
    IssueYours boxed(IssueYours row, ChatDraft draft) => row.copyWith(
      draft: draft.text.isEmpty ? null : draft.text,
      draftAt: at ?? draft.at,
      draftVersion: draft.version,
      draftNote: note && (draft.text.isNotEmpty || draft.images!.isNotEmpty),
      draftImages: draft.images!.isEmpty ? null : draft.images,
      draftChips: draft.chips!.isEmpty ? null : draft.chips,
      draftExtra: draft.extra,
      draftWrite: draft.write,
    );
    return _drafts.write(
      key,
      typed: typed,
      held: () => draftOf(key),
      change: (held, _, _) =>
          went != null && held.version != went ||
              undo != null && _holdsAny(_rows[key])
          ? null
          : BoxHeld.over(
              held,
              text,
              images: images,
              chips: chips,
              extra: extra,
            ),
      unkept: went != null
          ? (draft) {
              _rows[key] = boxed(_rows[key]!, draft);
              _glances._tell(key);
            }
          : null,
      store: (draft) async {
        await _write(
          key,
          (row) => switch (undo) {
            (:final id, also: _) => _taken(boxed(row, draft), id),
            null => boxed(row, draft),
          },
          also: undo?.also,
          (t) => [
            if (undo != null) t.undone,
            t.draft,
            t.draftAt,
            t.draftVersion,
            t.draftNote,
            t.draftImages,
            t.draftChips,
            t.draftExtra,
            t.draftWrite,
          ],
        );
        _glances._tell(key);
        await waits(key);
      },
    );
  }

  /// The draft of issue [key]'s box numbered [draft] went: its words go, on
  /// every device, whatever the disk takes ([_went]). Any written since stay.
  Future<void> cleared(_IssueKey key, int draft) =>
      _setDraft(key, '', note: false, went: draft);

  /// [words], your reply to issue [key], went to GitHub, or out of its box
  /// ([_IssueGlances.replyFromBox]): the same words left in the box go with
  /// it. Any others stay, as you didn't post them, and so do words for your
  /// agent.
  Future<void> posted(_IssueKey key, String words) async {
    final row = await of(key);
    if (row == null || row.draftNote) return;
    // As GitHub gets both: the box keeps a file picked in it by where it is.
    final said = _decisions._gitHubWordsOf(key.projectId);
    if (await said(row.draft?.trim() ?? '') != await said(words)) return;
    await cleared(key, row.draftVersion);
  }

  /// Your reply to issue [key], [words], went to GitHub at [at], and is at
  /// [url] there, as its [comment], each null where it gave none: kept for your
  /// agent, which reads it in a note's thread there (S979; [_NoteReads]), as a
  /// review's thread keeps what you posted from it.
  Future<void> replied(
    _IssueKey key, {
    required DateTime at,
    required String? url,
    required int? comment,
    required String words,
  }) => _write(
    key,
    (row) => row.copyWith(
      repliedAt: at,
      repliedUrl: url,
      repliedWords: words,
      repliedComment: comment,
    ),
    (t) => [t.repliedAt, t.repliedUrl, t.repliedWords, t.repliedComment],
  );

  // ---- What you haven't posted (S709; [_Unposted]).

  /// The issues with words on their box's Reply side.
  Future<List<_IssueKey>> repliesTyped() async => [
    for (final row in await _decisions.withSession(
      (session) => IssueYours.db.find(
        session,
        where: (t) => t.draft.notEquals(null) & t.draftNote.equals(false),
      ),
    ))
      (
        projectId: row.projectId,
        repository: row.repository,
        number: row.number,
      ),
  ];

  /// The words on issue [key]'s box's Reply side, as a reply takes them, when
  /// they were written, the number of their [draft], when the reply they're
  /// your edit of was, as what the app keeps beside them says it
  /// ([editsBeside]), and whether [pictures] stand among them; null for none,
  /// or words for your agent.
  Future<_ReplyTyped?> replyTyped(_IssueKey key) async {
    final row = await of(key);
    final words = row?.draft?.trim() ?? '';
    return row == null || row.draftNote || words.isEmpty
        ? null
        : (
            words: words,
            at: row.draftAt!,
            draft: row.draftVersion,
            edits: switch (row.draftExtra) {
              final extra? => switch (jsonDecode(extra)) {
                {editsBeside: final String at} => DateTime.tryParse(at),
                _ => null,
              },
              null => null,
            },
            pictures: row.draftImages?.isNotEmpty ?? false,
          );
  }

  /// Whether issue [key]'s box holds anything of yours, on either side.
  Future<bool> holds(_IssueKey key) async => _holdsAny(await of(key));

  static bool _holdsAny(IssueYours? row) =>
      row?.draft != null || row?.draftImages != null;

  /// Whether Undo [id] of a Delete on issue [key] was taken already.
  Future<bool> isUndone(_IssueKey key, String id) async =>
      (await of(key))?.undone?.contains(id) ?? false;

  /// Takes Undo [id] of a Delete on issue [key], in one write with all it
  /// brings back, so that it's taken whole, and once: what was in its [box],
  /// on its Reply side, its words with their pictures and chips in their
  /// places, written when they were, and still your edit of the reply it was;
  /// and what [also] writes. Where the box holds something again, as written
  /// on another device by the time it's this write's turn, that stays.
  Future<void> undone(
    _IssueKey key,
    String id, {
    required ChatDraft? box,
    required _AlsoWrites? also,
  }) async {
    if (box != null) {
      await _setDraft(
        key,
        box.text,
        note: false,
        at: box.at,
        images: box.images,
        chips: box.chips,
        extra: box.extra,
        undo: (id: id, also: also),
      );
      if (await isUndone(key, id)) return;
    }
    await _write(key, also: also, (row) => _taken(row, id), (t) => [t.undone]);
  }

  static IssueYours _taken(IssueYours row, String undo) => row.copyWith(
    undone: [
      ...{...?row.undone, undo},
    ],
  );

  /// Issue [key]'s row with its title and state, for what waits there, as
  /// what read it from GitHub last gave them. Each read since a row has a
  /// title keeps them there itself ([known], [issuesRead]), so nothing else
  /// says them again. A row with none, made since the issue was read, takes
  /// them here: from its glance, or from the server's copy of its
  /// repository's issues when that was read since. One that copy lacks
  /// closed.
  Future<IssueYours?> subjectOf(_IssueKey key) async {
    final row = await of(key);
    if (row?.title != null) return row;
    final copy = await _reviews._issueLists._copyOf(key.repository);
    final copied = _reviews._issueLists.copiedOf(key.repository, key.number);
    final glance = _glances._read[key];
    final last = switch ((glance, copy.read.readAt)) {
      (final glance?, null) => glance.issue,
      (final glance?, final copyAt?) when glance.at.isAfter(copyAt) =>
        glance.issue,
      (final glance?, _) =>
        copied?.issue ?? {...glance.issue, 'state': 'closed'},
      (null, _) => copied?.issue,
    };
    if (last != null) {
      await _know(key, last);
    } else if (copy.read.readAt != null && row?.closed != true) {
      await _write(
        key,
        (row) => row.copyWith(closed: true),
        (t) => [t.closed],
      );
    }
    return _rows[key];
  }

  /// Something of yours waits on issue [key], or waited until now: what's
  /// known of the issue is kept with it, and its row is read again. A PR's
  /// review knows the PR.
  Future<void> waits(_IssueKey key) async {
    if (!_reviews._unposted._isPull(key)) await subjectOf(key);
    _reviews._unposted.issueMoved(key);
  }

  /// Issue [key] was read from GitHub as [issue]: its title, its author and
  /// its state are kept with what's yours in it, when anything is, or a
  /// reply [waits] there.
  Future<void> known(
    _IssueKey key,
    Map<String, Object?> issue, {
    bool waits = false,
  }) async {
    if (await of(key) == null && !waits) return;
    if (await _know(key, issue)) _reviews._unposted.issueMoved(key);
  }

  /// Keeps issue [key]'s title, author and state as [issue] has them.
  /// Whether any moved.
  Future<bool> _know(_IssueKey key, Map<String, Object?> issue) async {
    final title = issue['title'] as String? ?? '';
    final author = _IssueGlances._loginOf(issue) ?? 'ghost';
    final avatarUrl = switch (issue['user']) {
      {'avatar_url': final String url} => url,
      _ => '',
    };
    final closed = issue['state'] == 'closed';
    final held = await of(key);
    if (held != null &&
        held.title == title &&
        held.author == author &&
        held.avatarUrl == avatarUrl &&
        held.closed == closed) {
      return false;
    }
    await _write(
      key,
      (row) => row.copyWith(
        title: title,
        author: author,
        avatarUrl: avatarUrl,
        closed: closed,
      ),
      (t) => [t.title, t.author, t.avatarUrl, t.closed],
    );
    return true;
  }

  /// GitHub gave [read] of [repository]'s issues, by their numbers, and
  /// [closed] of them as closed; with [whole], [read] holds every open one,
  /// so any it lacks closed, but a PR, which is in none of them. What's kept of
  /// each with something of yours moves with it.
  void issuesRead(
    String repository, {
    required Map<int, Map<String, Object?>> read,
    Set<int> closed = const {},
    bool whole = false,
  }) {
    if (read.isEmpty && closed.isEmpty && !whole) return;
    final name = repository.toLowerCase();
    unawaited(
      _reads
          .run(name, () async {
            final rows = await _decisions.withSession(
              (session) => IssueYours.db.find(
                session,
                where: (t) => whole
                    ? t.repository.equals(name)
                    : t.repository.equals(name) &
                          t.number.inSet({...read.keys, ...closed}),
              ),
            );
            for (final row in rows) {
              final key = (
                projectId: row.projectId,
                repository: name,
                number: row.number,
              );
              if (read[row.number] case final issue?) {
                await known(key, issue);
              } else if ((await of(key))?.closed != true &&
                  !_reviews._unposted._isPull(key)) {
                await _write(
                  key,
                  (row) => row.copyWith(closed: true),
                  (t) => [t.closed],
                );
                _reviews._unposted.issueMoved(key);
              }
            }
          })
          .catchError((Object error) {
            _decisions._log(
              '$repository: its issues\' titles and states not kept: $error',
            );
          }),
    );
  }

  /// You've read project [projectId]'s issue [number] up to [upTo], its
  /// post's id or a comment's: kept for every device, whose glances are
  /// told. It moves on only, by where the words stand in the issue: one
  /// before what you've seen, or that the issue doesn't have, changes
  /// nothing. Where what you'd seen is gone from GitHub, one written no
  /// later stands before it.
  ///
  /// Throws [AgentException] as [_IssueGlances.held] does.
  Future<void> seen(
    int projectId,
    int number,
    int upTo, {
    String? repository,
  }) async {
    final key = await _glances.keyOf(
      projectId,
      number,
      repository: repository,
    );
    final read = await _glances.held(key);
    final said = [read.issue, ...read.comments];
    final to = said.indexWhere((each) => each['id'] == upTo);
    if (to < 0) return;
    final at = _IssueGlances._commentOf(said[to]).at;
    await _seen.run(key, () async {
      final held = await of(key);
      final from = said.indexWhere((each) => each['id'] == held?.seenUpTo);
      final before = switch ((from, held?.seenAt)) {
        (>= 0, _) => to <= from,
        (_, final seenAt?) => !at.isAfter(seenAt),
        _ => false,
      };
      if (held?.seenUpTo != null && before) return;
      await _write(
        key,
        (row) => row.copyWith(seenUpTo: upTo, seenAt: at),
        (t) => [t.seenUpTo, t.seenAt],
      );
      _glances._tell(key);
    });
  }

  /// Writes [change]'s [columns] on issue [key]'s row, made as it's first
  /// written, and holds it; with what [also] writes, both or neither.
  Future<void> _write(
    _IssueKey key,
    IssueYours Function(IssueYours row) change,
    List<Column> Function(IssueYoursTable t) columns, {
    _AlsoWrites? also,
  }) async {
    Future<IssueYours> written(Session session, [Transaction? tx]) async {
      final held =
          _rows[key] ??
          (await IssueYours.db.insert(
            session,
            [
              IssueYours(
                projectId: key.projectId,
                repository: key.repository,
                number: key.number,
                draftVersion: 0,
              ),
            ],
            ignoreConflicts: true,
            transaction: tx,
          )).firstOrNull ??
          (await IssueYours.db.findFirstRow(
            session,
            where: (t) =>
                t.projectId.equals(key.projectId) &
                t.repository.equals(key.repository) &
                t.number.equals(key.number),
            transaction: tx,
          ))!;
      await also?.call(session, tx);
      return IssueYours.db.updateRow(
        session,
        change(held),
        columns: columns,
        transaction: tx,
      );
    }

    final row = await _decisions.withSession(
      (session) => also == null
          ? written(session)
          : session.db.transaction((tx) => written(session, tx)),
    );
    // Only what was written: the other's write may have changed the row
    // meanwhile.
    _rows[key] = change(_rows[key] ?? row);
  }

  /// Done once each write under way ended.
  Future<void> close() async {
    await _reads.idle;
    await _seen.idle;
    await _drafts.idle;
  }
}
