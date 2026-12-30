import 'dart:async';

import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_client/message_words.dart' show messageWordsOf;

import '../generated/protocol.dart';
import '../reads_aside.dart' show ReadsOver;
import '../threads/thread_service.dart';
import '../transcripts/find_scan.dart';
import '../transcripts/kept_look.dart';
import '../transcripts/kept_words.dart';
import '../transcripts/said_words.dart';
import '../transcripts/team_calls.dart' show chatNumberOf;
import '../transcripts/transcript_service.dart';
import 'chat_images.dart';
import 'chat_list.dart';

/// What a chat's card or line is named by: a decision's question and its
/// code, `p4`; a page's title; a thread's topic and its code, `t3`.
typedef CardName = ({String name, String? code});

/// A chat a Find looks through, and when it was last written in.
typedef FindChat = ({int chatId, DateTime at});

/// The searches of what was said, in a chat (S758; design page 129, *Find in
/// a chat*) and in every one (S836; design page 133, *Find*). Both look
/// through the same words, by the same reader: a chat's kept words
/// ([KeptWords]), all at once, then what those don't have yet, read back out
/// of its transcripts ([FindScan]).
///
/// - **In a chat** ([find]): the newest first, with its decisions, pages and
///   threads, by their names, each in its place among them by its time.
/// - **In every chat** ([findSaid]): each once, the latest first, with the
///   newest that says them and how many do.
/// - **What was said in a side thread** is the thread's line in its chat, with
///   that message's words, as the chat's pages hold the line alone: once in
///   its chat's Find, by the newest.
///
/// Asked while the server starts, as the app may of the chats it kept, each
/// waits until what it looks through is read: none says that a chat isn't
/// there, or that nobody said the words, before the server knows.
///
/// One of each a device at a time: new words end the search before. Nothing of
/// a search is kept, nor its words written anywhere.
final class ChatFinds {
  ChatFinds({
    required this.transcripts,
    required this.nameOf,
    this.kept,
    this.threads,
    this.list,
    this.pace = const FindPace(),
    this.look = KeptLook.start,
    this.scan = FindScan.start,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final TranscriptService transcripts;

  /// The name of a decision's, a page's or a thread's [card], an item of its
  /// chat's; null for one gone.
  final CardName? Function(ChatItem card) nameOf;

  /// What was said in each chat, kept apart; without it, each is read out of
  /// its transcripts as it's asked.
  final KeptWords? kept;

  /// The chats' side threads; without them, a thread's lines are its chat's.
  final ThreadService? threads;

  /// The chats' list, whose chats [findSaid] looks through; none without it.
  final ChatList? list;

  /// How each search reads and tells.
  final FindPace pace;

  /// What looks through the kept words, and what reads the transcripts back:
  /// a search goes on both at once, whichever ends first.
  final KeptLookStart look;
  final FindScanStart scan;

  final void Function(String message) _log;

  /// How many a search of a chat finds before it stops.
  static const most = 500;

  /// How many bytes of a chat's transcripts its kept words may lack for its
  /// Find to tell all at once: they're read in well under a second.
  static const _little = 64 * 1024 * 1024;

  /// Each device's search of a chat, and of every one, by its app's id.
  final _searches = <int?, _Search>{};
  final _saids = <int?, _SaidSearch>{};

  /// What was said in chat [chatId] that holds every word of [typed], as
  /// [app] asks for it: its search before ends, with no last word.
  ///
  /// Throws [AgentException] `notFound` for a chat the server doesn't have.
  ///
  /// With [subagent], the id of a subagent of that chat's, it looks through that
  /// one's run alone (S976), which holds none of the chat's cards; `notFound`
  /// too for one whose transcript is gone.
  Stream<ChatFound> find(
    int chatId,
    String typed, {
    int? app,
    String? subagent,
  }) {
    late final _Search search;
    final told = StreamController<ChatFound>(
      onListen: () => unawaited(search.begin()),
      onCancel: () => search.end(),
    );
    search = _Search(
      this,
      chatId,
      typed,
      told,
      subagent: subagent,
      over: () {
        if (identical(_searches[app], search)) _searches.remove(app);
      },
    );
    _searches[app]?.end();
    _searches[app] = search;
    return told.stream;
  }

  /// Every chat where what holds every word of [typed] was said, as [app] asks
  /// for it: its search before ends, with no last word.
  Stream<ChatsFound> findSaid(String typed, {int? app}) {
    late final _SaidSearch search;
    final told = StreamController<ChatsFound>(
      onListen: () => unawaited(search.begin()),
      onCancel: () => search.end(),
    );
    search = _SaidSearch(
      this,
      typed,
      told,
      over: () {
        if (identical(_saids[app], search)) _saids.remove(app);
      },
    );
    _saids[app]?.end();
    _saids[app] = search;
    return told.stream;
  }

  /// Done once the server's start has read its chats, all that one's record
  /// holds besides its transcripts, its threads the last of it, and how far its
  /// words are kept.
  Future<void> _chatsRead() async {
    if (list?.agents case final agents? when !agents.isLoaded) {
      await agents.loaded;
    }
    await threads?.ready;
    await kept?.ready;
  }

  /// Ends every search, as the server stops.
  Future<void> close() async {
    for (final search in _searches.values.toList()) {
      search.end();
    }
    for (final search in _saids.values.toList()) {
      search.end();
    }
  }

  /// The decisions, pages, issues and threads among [recorded], a chat's
  /// lines, whose names hold [words], or whose code they are, typed alone, the
  /// newest first.
  List<ChatFoundItem> _cardsIn(List<ChatItem> recorded, FindWords words) {
    final found = <ChatFoundItem>[];
    for (final card in recorded) {
      final kind = switch (card.kind) {
        ChatItemKind.decisionCard => ChatFoundKind.decision,
        ChatItemKind.pageCard => ChatFoundKind.page,
        ChatItemKind.issueCard => ChatFoundKind.issue,
        ChatItemKind.threadLine => ChatFoundKind.thread,
        _ => null,
      };
      if (kind == null) continue;
      final named = nameOf(card);
      if (named == null) continue;
      final name = messageWordsOf(named.name);
      final byCode = words.parts.length == 1 && words.parts[0] == named.code;
      if (!byCode && !words.heldBy(name)) continue;
      found.add(
        _item(card.id, kind, card.at, excerptOf(name, words), code: named.code),
      );
    }
    return found..sort((a, b) => b.at.compareTo(a.at));
  }

  /// [said], found in chat [chatId], as its pages have it: the line of the
  /// side thread it was said in, with its words; else itself, a mail's with
  /// the agent it came from or went to. In a run of its subagent's, [ofRun],
  /// what that one was asked is from the chat's agent (S976).
  ChatFoundItem _itemOf(int chatId, SaidFound said, {bool ofRun = false}) {
    if (_threadOf(chatId, said) case final line?) {
      return _item(
        line.id,
        ChatFoundKind.thread,
        line.at,
        said.excerpt,
        code: nameOf(line)?.code,
      );
    }
    final mail = said.mail;
    if (mail == null) {
      return _item(said.itemId, said.kind, said.at, said.excerpt);
    }
    final ChatItem(:fromName, :toName, :fromTerminal, :fromChatId, :toChatId) =
        transcripts.mailDrawn(chatId, mail).item;
    final other = switch (fromChatId ?? toChatId ?? (ofRun ? chatId : null)) {
      final id? => transcripts.chatOf(id),
      null => null,
    };
    // One sent to a chat by its number is named as that chat is.
    final typed = said.kind == ChatFoundKind.mailIn
        ? fromName
        : chatNumberOf(toName) == null || other == null
        ? toName
        : null;
    return _item(
      said.itemId,
      said.kind,
      said.at,
      said.excerpt,
      by:
          typed ??
          (other == null ? null : list?.shownNameOf(other.id!)) ??
          other?.memberName ??
          other?.name ??
          fromTerminal,
      bySeed: other?.avatarSeed,
    );
  }

  /// The line of the side thread of chat [chatId]'s that [said] was said in,
  /// by where its own line stands among the threads' (S94); null for the
  /// chat's own, as another agent's message in a thread's turn stays, and the
  /// one a thread started from.
  ChatItem? _threadOf(int chatId, SaidFound said) {
    final threads = this.threads;
    if (threads == null) return null;
    if (said.thread case final thread?) return threads.lineOf(thread);
    final place = said.place;
    if (place == null || said.kind == ChatFoundKind.mailIn) return null;
    for (final span in threads.spansOf(chatId)) {
      if (span.kind != ThreadSpanKind.from &&
          span.start <= place.offset &&
          place.offset < (span.end ?? place.offset + 1) &&
          _nameAt(span.path) == _nameAt(place.path)) {
        return threads.lineOf(span.threadId);
      }
    }
    return null;
  }

  /// A transcript's name, which is its session's wherever its folder went.
  static String _nameAt(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  /// [found], a line kept of a chat whose words name [sources], as a scan of
  /// its transcripts finds it.
  static SaidFound _foundOf(
    ({KeptSaid said, Excerpt excerpt}) found,
    List<KeptSource> sources,
  ) {
    final (:said, :excerpt) = found;
    return SaidFound(
      itemId: said.itemId,
      kind: said.kind,
      at: said.at,
      excerpt: excerpt,
      place: switch (said.source) {
        final number? when number < sources.length => (
          path: sources[number].path,
          offset: said.offset,
        ),
        _ => null,
      },
      thread: said.thread,
      mail: said.mail,
    );
  }

  /// Reads [rest], what chat [chatId]'s kept words don't have, or all of it,
  /// back for the words [typed], telling [told] what it finds. Returns what
  /// stops it.
  void Function() _scan(
    String typed,
    ChatHolds rest, {
    required Map<String, ImageLine> images,
    required int most,
    required void Function(SaidTold told) told,
    required void Function(String error) failed,
    bool ofSubagent = false,
  }) => scan(
    FindAsk(
      words: typed,
      files: rest.files,
      folders: {
        for (final agent in {for (final file in rest.files) ?file.agent})
          agent: transcripts.foldersOf(agent),
      },
      recorded: rest.own,
      images: images,
      most: most,
      pace: pace,
      ofSubagent: ofSubagent,
    ),
    told: told,
    failed: failed,
  );

  /// Chat [chatId]'s images whose own names hold [words] ([FindAsk.images]).
  Future<Map<String, ImageLine>> _imagesOf(int chatId, FindWords words) async =>
      {
        if (transcripts.images case final images?)
          for (final MapEntry(key: id, value: line) in (await images.kept(
            chatId,
          )).entries)
            if (words.heldBy(ChatImages.nameOf(id))) id: line,
      };

  /// All that chat [chatId] holds of what was said, with its record's lines
  /// besides, its cards among them.
  Future<({ChatHolds holds, List<ChatItem> recorded})> _allOf(
    int chatId,
  ) async {
    final all = await transcripts.allOf(chatId);
    final holds = holdsOf(
      all,
      threads: await threads?.messagesOf(chatId) ?? const [],
    );
    return (
      // Without the threads, none tells which of its lines are theirs.
      holds: threads == null ? (files: all.files, own: holds.own) : holds,
      recorded: all.recorded,
    );
  }

  static int _sizeOf(ChatHolds rest) =>
      rest.files.fold(0, (size, file) => size + file.to! - file.from);

  static ChatFoundItem _item(
    String id,
    ChatFoundKind kind,
    DateTime at,
    Excerpt excerpt, {
    String? by,
    String? bySeed,
    String? code,
  }) => ChatFoundItem(
    itemId: id,
    kind: kind,
    at: at,
    by: by,
    bySeed: bySeed,
    code: code,
    text: excerpt.text,
    marks: [
      for (final (:start, :end) in excerpt.marks)
        ChatFoundMark(start: start, end: end),
    ],
  );
}

/// One search of [chatId] for the words [typed], which tells [_told] what
/// it finds.
final class _Search {
  _Search(
    this._finds,
    this.chatId,
    String typed,
    this._told, {
    required this.over,
    this.subagent,
  }) : _typed = typed,
       _words = FindWords.of(typed);

  final ChatFinds _finds;
  final int chatId;

  /// The subagent of the chat's whose run it looks through; null for the chat.
  final String? subagent;
  final String _typed;
  final FindWords _words;
  final StreamController<ChatFound> _told;

  /// Told once, as it ends.
  final void Function() over;

  var _ended = false;
  final _stops = <void Function()>[];

  /// The cards found that its reading hasn't come back to yet, the newest
  /// first, a thread found by what was said in it among them.
  var _cards = <ChatFoundItem>[];
  var _count = 0;

  /// The threads found by a message, the newest that holds the words.
  final _threads = <String>{};

  Future<void> begin() async {
    try {
      await _finds._chatsRead();
      if (_ended) return;
      final transcripts = _finds.transcripts;
      if (transcripts.chatOf(chatId) == null) {
        throw AgentException(
          kind: AgentErrorKind.notFound,
          message: 'no chat $chatId',
        );
      }
      if (_words.isEmpty) return _tell(const [], done: true);
      if (subagent case final id?) {
        final file = switch (await transcripts.subagentOf(chatId, id)) {
          final run? => await transcripts.subagentFile(run),
          null => null,
        };
        if (_ended) return;
        if (file == null) {
          throw AgentException(
            kind: AgentErrorKind.notFound,
            message: 'no subagent $id in chat $chatId',
          );
        }
        return _readBack((files: [file], own: const []), const {});
      }
      final kept = _finds.kept;
      final before = kept?.stateOf(chatId);
      final (:holds, :recorded) = await _finds._allOf(chatId);
      final images = await _finds._imagesOf(chatId, _words);
      if (_ended) return;
      _cards = _finds._cardsIn(recorded, _words);
      if (before == null) return _readBack(holds, images);
      final rest = KeptWords.restOf(holds, past: before);
      if (ChatFinds._sizeOf(rest) > ChatFinds._little) {
        return _readBack(holds, images);
      }
      await _gather(before, rest, images);
    } on AgentException catch (error) {
      _fail(error);
    } on Object catch (error) {
      _failed('${error.runtimeType}');
    }
  }

  /// Reads all of the chat back, telling what it finds as it goes.
  void _readBack(ChatHolds all, Map<String, ImageLine> images) => _stops.add(
    _finds._scan(
      _typed,
      all,
      images: images,
      most: ChatFinds.most,
      told: _take,
      failed: _failed,
      ofSubagent: subagent != null,
    ),
  );

  /// Tells at once all that the chat's words, kept as [kept] says, and [rest],
  /// what they don't have, hold.
  Future<void> _gather(
    KeptState kept,
    ChatHolds rest,
    Map<String, ImageLine> images,
  ) async {
    final found = <SaidFound>[];
    var count = 0;
    final looked = Completer<String?>();
    _stops.add(
      _finds.look(
        (
          words: _typed,
          chats: [
            (
              chatId: chatId,
              path: _finds.kept!.pathOf(chatId),
              size: kept.size,
            ),
          ],
          most: ChatFinds.most,
        ),
        told: (chats, _) {
          final chat = chats.firstOrNull;
          if (chat == null) return;
          count = chat.count;
          found
            ..clear()
            ..addAll([
              for (final said in chat.newest)
                ChatFinds._foundOf(said, kept.sources),
            ]);
        },
        over: looked.complete,
      ),
    );
    final since = <SaidFound>[];
    final read = Completer<String?>();
    if (rest.files.isEmpty && rest.own.isEmpty) {
      read.complete(null);
    } else {
      _stops.add(
        _finds._scan(
          _typed,
          rest,
          images: images,
          most: ChatFinds.most,
          told: (told) {
            since.addAll(told.found);
            if (told.done) read.complete(null);
          },
          failed: read.complete,
        ),
      );
    }
    final failed = await looked.future ?? await read.future;
    if (_ended) return;
    if (failed != null) return _failed(failed);
    // One a later line tells again is found once, as it was told last.
    final seen = <(String, ChatFoundKind)>{};
    final all = [
      for (final said in [...since, ...found])
        if (seen.add((said.itemId, said.kind))) said,
    ]..sort((a, b) => b.at.compareTo(a.at));
    _take(
      SaidTold(
        found: all,
        readBackTo: null,
        done: true,
        more: count > ChatFinds.most,
      ),
    );
  }

  /// Tells what its reading [said], with the cards it came back past, each
  /// before what is older. What was said in a thread is one of them, at the
  /// thread's own line, which is older than any of it.
  void _take(SaidTold said) {
    if (_ended) return;
    final items = <ChatFoundItem>[];
    void cards(bool Function(DateTime at) since) {
      while (_cards.isNotEmpty && since(_cards.first.at)) {
        items.add(_cards.removeAt(0));
      }
    }

    for (final found in said.found) {
      cards((at) => at.isAfter(found.at));
      final item = _finds._itemOf(chatId, found, ofRun: subagent != null);
      if (item.kind == ChatFoundKind.thread) {
        _takeThread(item);
      } else {
        items.add(item);
      }
    }
    if (said.done && !said.more) {
      cards((_) => true);
    } else if (said.readBackTo case final to?) {
      cards((at) => !at.isBefore(to));
    }
    final room = ChatFinds.most - _count;
    final full = items.length >= room;
    // As many as it tells, and the chat, or a card, not looked through.
    final more = said.more || items.length > room || (full && !said.done);
    _tell(
      full ? items.sublist(0, room) : items,
      readBackTo: said.readBackTo,
      done: said.done || full,
      more: more,
    );
  }

  /// Puts [thread], found by a message, among the cards, by its newest alone,
  /// in place of the one its name found.
  void _takeThread(ChatFoundItem thread) {
    if (!_threads.add(thread.itemId)) return;
    _cards
      ..removeWhere((card) => card.itemId == thread.itemId)
      ..add(thread)
      ..sort((a, b) => b.at.compareTo(a.at));
  }

  void _tell(
    List<ChatFoundItem> items, {
    DateTime? readBackTo,
    bool done = false,
    bool more = false,
  }) {
    _count += items.length;
    _told.add(
      ChatFound(items: items, readBackTo: readBackTo, done: done, more: more),
    );
    if (done) end();
  }

  void _failed(String why) => _fail(
    AgentException(
      kind: AgentErrorKind.failed,
      message: "part of this chat couldn't be read",
    ),
    why,
  );

  void _fail(AgentException error, [String? why]) {
    if (_ended) return;
    if (why != null) _finds._log('${error.message}: $why');
    _told.addError(error);
    end();
  }

  /// Ends it: its reading stops between two windows, and it tells nothing
  /// more.
  void end() {
    if (_ended) return;
    _ended = true;
    for (final stop in _stops) {
      stop();
    }
    over();
    unawaited(_told.close());
  }
}

/// One search of every chat for the words [typed], which tells [_told] each
/// chat they were said in (S836).
///
/// It looks through the kept words of all of them, the latest chat first, and
/// meanwhile through what each chat has that those don't, what came in the last
/// seconds. A chat is told once, whole, as it's through both, whichever ends
/// first, and through those before it, so that the latest comes first wherever
/// it said the words. One that has much left holds up no other: while the words
/// are kept for the first time, a chat of gigabytes is read last, and told as
/// it's read.
final class _SaidSearch {
  _SaidSearch(this._finds, this._typed, this._told, {required this.over})
    : _words = FindWords.of(_typed);

  final ChatFinds _finds;
  final String _typed;
  final FindWords _words;
  final StreamController<ChatsFound> _told;
  final void Function() over;

  /// How many chats it reads back at once, of those with little left.
  static const _atOnce = 4;

  var _ended = false;
  final _stops = <void Function()>{};

  /// Every chat, the latest first, and how many of those it's through the kept
  /// words of.
  var _chats = const <FindChat>[];
  var _lookedTo = 0;

  /// What it found in each chat, by its id, the newest and how many: in its
  /// kept words, and in what they don't have.
  final _kept = <int, ({SaidFound newest, int count})>{};
  final _since = <int, ({SaidFound newest, int count})>{};

  /// The chats whose rest it reads before it tells them, or those after; and
  /// those with much of it, which it reads after the others.
  final _reading = <int>{};
  final _late = <int>{};

  /// The chats it's through, those it found nothing in too; and those with some
  /// of theirs not kept that it isn't through yet, the latest first.
  final _through = <int>{};
  var _left = <FindChat>[];
  var _isThroughKept = false;

  Future<void> begin() async {
    try {
      if (_ended) return;
      if (_finds.list case final list? when !_words.isEmpty) {
        await list.ready;
        // The server stops before it has listed them.
        if (!list.isReady) return end();
        await _finds.kept?.ready;
        if (_ended) return;
        _chats = [
          for (final row in list.rows)
            (chatId: row.chatId, at: ChatList.activityOf(row)),
        ];
      }
      if (_chats.isEmpty) return _tell(const [], done: true);
      final kept = _finds.kept;
      // How far each is kept as it begins: what's kept meanwhile is read all
      // the same, and once.
      final states = <int, KeptState>{
        for (final (:chatId, at: _) in _chats) chatId: ?kept?.stateOf(chatId),
      };
      _left = [
        for (final chat in _chats)
          if (kept?.isBehind(chat.chatId) ?? true) chat,
      ];
      _reading.addAll([for (final (:chatId, at: _) in _left) chatId]);
      final (_, much) = await (_look(states), _readLittle(states)).wait;
      for (final (chat, rest) in much) {
        if (_ended) return;
        await _readBack(chat, rest);
      }
      _tell(const [], done: true);
    } on Object catch (error) {
      if (_ended) return;
      _finds._log(
        "could not look through what was said: '${error.runtimeType}'",
      );
      _told.addError(
        AgentException(
          kind: AgentErrorKind.failed,
          message: "what was said couldn't be looked through",
        ),
      );
      end();
    }
  }

  /// Looks through the words kept of each chat, as far as [states] say.
  Future<void> _look(Map<int, KeptState> states) async {
    final kept = _finds.kept;
    final looked = [
      for (final (index, (:chatId, at: _)) in _chats.indexed)
        if (states[chatId]?.size case final size? when size > 0)
          (index: index, chatId: chatId, size: size),
    ];
    if (kept != null && looked.isNotEmpty) {
      final over = Completer<String?>();
      _stops.add(
        _finds.look(
          (
            words: _typed,
            chats: [
              for (final (index: _, :chatId, :size) in looked)
                (chatId: chatId, path: kept.pathOf(chatId), size: size),
            ],
            most: 1,
          ),
          told: (found, through) {
            for (final (:chatId, :count, :newest) in found) {
              if (newest.firstOrNull case final said?) {
                _kept[chatId] = (
                  newest: ChatFinds._foundOf(said, states[chatId]!.sources),
                  count: count,
                );
              }
            }
            if (through < looked.length) _lookedTo = looked[through].index;
            _tellFound();
          },
          over: over.complete,
        ),
      );
      if (await over.future case final failed?) throw StateError(failed);
    }
    _lookedTo = _chats.length;
    _isThroughKept = true;
    _tellFound();
  }

  /// Reads back what each chat has that its kept words, as far as [states]
  /// say, don't, the latest first, some at once; those with much of it are
  /// left, the latest first.
  Future<List<(FindChat, ChatHolds)>> _readLittle(
    Map<int, KeptState> states,
  ) async {
    final much = <FindChat, ChatHolds>{};
    final behind = [..._left];
    final next = behind.iterator;
    Future<void> read() async {
      while (!_ended && next.moveNext()) {
        final chat = next.current;
        final rest = await _restOf(chat.chatId, states[chat.chatId]);
        if (_ended) return;
        if (rest != null && ChatFinds._sizeOf(rest) > ChatFinds._little) {
          much[chat] = rest;
          _late.add(chat.chatId);
          _reading.remove(chat.chatId);
          _tellFound();
        } else {
          await _readBack(chat, rest);
        }
      }
    }

    await Future.wait([for (var n = 0; n < _atOnce; n++) read()]);
    return [
      for (final chat in behind)
        if (much[chat] case final rest?) (chat, rest),
    ];
  }

  /// What chat [chatId] holds that its words, kept as [kept] says, don't;
  /// null for nothing, or a chat that can't be read, which fails no other.
  Future<ChatHolds?> _restOf(int chatId, KeptState? kept) async {
    try {
      final (:holds, recorded: _) = await _finds._allOf(chatId);
      final rest = kept == null ? holds : KeptWords.restOf(holds, past: kept);
      return rest.files.isEmpty && rest.own.isEmpty ? null : rest;
    } on Object catch (error) {
      if (error is! ReadsOver) {
        _finds._log(
          'could not look through chat $chatId: ${error.runtimeType}',
        );
      }
      return null;
    }
  }

  /// Reads [rest] back, what [chat]'s kept words don't have, null for nothing.
  Future<void> _readBack(FindChat chat, ChatHolds? rest) async {
    final chatId = chat.chatId;
    if (rest != null) {
      final images = await _finds._imagesOf(chatId, _words);
      if (_ended) return;
      final read = Completer<String?>();
      final stop = _finds._scan(
        _typed,
        rest,
        images: images,
        most: 1 << 53,
        told: (told) {
          for (final said in told.found) {
            final before = _since[chatId];
            _since[chatId] = (
              newest: _newer(before?.newest, said),
              count: (before?.count ?? 0) + 1,
            );
          }
          if (told.done) read.complete(null);
        },
        failed: read.complete,
      );
      _stops.add(stop);
      if (await read.future case final failed?) {
        _finds._log('could not look through chat $chatId: $failed');
      }
      _stops.remove(stop);
      if (_ended) return;
    }
    _reading.remove(chatId);
    _late.remove(chatId);
    _tellFound();
  }

  static SaidFound _newer(SaidFound? one, SaidFound other) =>
      one == null || other.at.isAfter(one.at) ? other : one;

  /// Tells the chats it's through and found something in, each once, the latest
  /// first, up to the first it isn't through: none passes that one, unless it's
  /// one of those with much left.
  void _tellFound() {
    var ready = <int>[];
    void tell() {
      if (ready.isNotEmpty) _tell(ready);
      ready = [];
    }

    for (final (index, chat) in _chats.indexed) {
      final chatId = chat.chatId;
      if (_ended || index >= _lookedTo || _reading.contains(chatId)) break;
      if (_late.contains(chatId) || !_through.add(chatId)) continue;
      // How far it has looked goes with the last chat it's through.
      final wasLeft = _left.contains(chat);
      if (wasLeft) {
        tell();
        _left.remove(chat);
      }
      if (_kept.containsKey(chatId) || _since.containsKey(chatId)) {
        ready.add(chatId);
      }
      if (wasLeft) tell();
    }
    tell();
  }

  /// Tells what it found in [chatIds], but one deleted since.
  void _tell(List<int> chatIds, {bool done = false}) {
    if (_ended) return;
    _told.add(
      ChatsFound(
        chats: [
          for (final chatId in chatIds)
            if (_finds.transcripts.chatOf(chatId) != null) _saidIn(chatId),
        ],
        lookedBackTo: _isThroughKept ? _left.firstOrNull?.at : null,
        done: done,
      ),
    );
    if (done) end();
  }

  ChatSaid _saidIn(int chatId) {
    final (kept, since) = (_kept[chatId], _since[chatId]);
    final newest = since == null
        ? kept!.newest
        : _newer(kept?.newest, since.newest);
    return ChatSaid(
      chatId: chatId,
      newest: _finds._itemOf(chatId, newest),
      at: newest.at,
      said: newest.kind,
      count: (kept?.count ?? 0) + (since?.count ?? 0),
    );
  }

  /// Ends it: what it reads stops between two pieces, and it tells nothing
  /// more.
  void end() {
    if (_ended) return;
    _ended = true;
    for (final stop in _stops) {
      stop();
    }
    over();
    unawaited(_told.close());
  }
}
