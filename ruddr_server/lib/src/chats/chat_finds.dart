import 'dart:async';

import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_client/message_words.dart' show messageWordsOf;

import '../generated/protocol.dart';
import '../transcripts/file_tail.dart';
import '../transcripts/find_scan.dart';
import '../transcripts/pager.dart' show TranscriptFile;
import '../transcripts/team_calls.dart' show chatNumberOf;
import '../transcripts/transcript_service.dart';
import 'chat_images.dart';

/// What a chat's card or line is named by: a decision's question and its
/// code, `p4`; a page's title; a thread's topic and its code, `t3`.
typedef CardName = ({String name, String? code});

/// The searches of what was said in a chat (S758; design page 129, *Find in
/// a chat*): the newest first, as its transcripts are read back
/// ([FindScan]), with the chat's decisions, pages and threads, by their
/// names, each in its place among them by its time. What was said in one of
/// its threads isn't looked through: no page of the chat's holds it, so none
/// of it would open there. One a device at a time: new words end the search
/// before. Nothing of a search is kept, nor its words written anywhere.
final class ChatFinds {
  ChatFinds({
    required this.transcripts,
    required this.nameOf,
    this.pace = const FindPace(),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final TranscriptService transcripts;

  /// The name of a decision's, a page's or a thread's [card], an item of its
  /// chat's; null for one gone.
  final CardName? Function(ChatItem card) nameOf;

  /// How each search reads and tells.
  final FindPace pace;

  final void Function(String message) _log;

  /// How many a search finds before it stops.
  static const most = 500;

  /// Each device's search, by its app's id.
  final _searches = <int?, _Search>{};

  /// What was said in chat [chatId] that holds every word of [typed], as
  /// [app] asks for it: its search before ends, with no last word.
  ///
  /// Throws [AgentException] `notFound` for a chat the server doesn't have.
  Stream<ChatFound> find(int chatId, String typed, {int? app}) {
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
      over: () {
        if (identical(_searches[app], search)) _searches.remove(app);
      },
    );
    _searches[app]?.end();
    _searches[app] = search;
    return told.stream;
  }

  /// Ends every search, as the server stops.
  Future<void> close() async {
    for (final search in _searches.values.toList()) {
      search.end();
    }
  }

  /// The decisions, pages and threads of chat [chatId]'s whose names hold
  /// [words], or whose code they are, typed alone, and your messages that
  /// hold them and went in with no line of its transcripts, which its record
  /// draws (S752), the newest first.
  Future<List<ChatFoundItem>> _cardsIn(int chatId, FindWords words) async {
    final found = <ChatFoundItem>[];
    for (final card in await transcripts.recordedLines?.call(chatId) ?? []) {
      if (card.kind == ChatItemKind.userText) {
        final said = messageWordsOf(FindScan.withoutImages(card.text ?? ''));
        if (words.heldBy(said)) {
          found.add(
            _item(
              card.id,
              ChatFoundKind.yours,
              card.at,
              excerptOf(said, words),
            ),
          );
        }
        continue;
      }
      final kind = switch (card.kind) {
        ChatItemKind.decisionCard => ChatFoundKind.decision,
        ChatItemKind.pageCard => ChatFoundKind.page,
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

  /// [said], found in chat [chatId]'s transcripts, a mail's with the agent
  /// it came from or went to.
  ChatFoundItem _itemOf(int chatId, SaidFound said) {
    final mail = said.mail;
    if (mail == null) {
      return _item(said.itemId, said.kind, said.at, said.excerpt);
    }
    final ChatItem(:fromName, :toName, :fromTerminal, :fromChatId, :toChatId) =
        transcripts.mailDrawn(chatId, mail).item;
    final other = switch (fromChatId ?? toChatId) {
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
      by: typed ?? other?.memberName ?? other?.name ?? fromTerminal,
      bySeed: other?.avatarSeed,
    );
  }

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
  }) : _typed = typed,
       _words = FindWords.of(typed);

  final ChatFinds _finds;
  final int chatId;
  final String _typed;
  final FindWords _words;
  final StreamController<ChatFound> _told;

  /// Told once, as it ends.
  final void Function() over;

  var _ended = false;
  void Function()? _stop;

  /// The cards found that its reading hasn't come back to yet, the newest
  /// first.
  var _cards = <ChatFoundItem>[];
  var _count = 0;

  Future<void> begin() async {
    try {
      if (_ended) return;
      final transcripts = _finds.transcripts;
      if (transcripts.chatOf(chatId) == null) {
        throw AgentException(
          kind: AgentErrorKind.notFound,
          message: 'no chat $chatId',
        );
      }
      if (_words.isEmpty) return _tell(const [], done: true);
      final (cards, files, images) = await (
        _finds._cardsIn(chatId, _words),
        _filesOf(transcripts),
        _imagesOf(transcripts.images),
      ).wait;
      if (_ended) return;
      _cards = cards;
      _stop = FindScan.start(
        FindAsk(
          words: _typed,
          files: files,
          images: images,
          most: ChatFinds.most,
          pace: _finds.pace,
        ),
        told: _take,
        failed: (error) => _fail(
          AgentException(
            kind: AgentErrorKind.failed,
            message: "chat $chatId couldn't be read through",
          ),
          error,
        ),
      );
    } on AgentException catch (error) {
      _fail(error);
    } on Object catch (error) {
      _fail(
        AgentException(
          kind: AgentErrorKind.failed,
          message: "chat $chatId couldn't be read through",
        ),
        '${error.runtimeType}',
      );
    }
  }

  /// The chat's transcripts as its pages read them, oldest first, each to
  /// where its whole lines end now: a line being written isn't there yet.
  Future<List<TranscriptFile>> _filesOf(TranscriptService transcripts) async {
    final rows = await transcripts.transcriptsOf(chatId);
    return [
      for (final file in transcripts.partFiles(chatId, rows))
        if (file.to ?? await FileTail.wholeToOf(file.path) case final to?
            when to > file.from)
          TranscriptFile(
            key: file.key,
            path: file.path,
            from: file.from,
            to: to,
            leftOut: file.leftOut,
            agent: file.agent,
          ),
    ];
  }

  /// The chat's images whose own names hold the words ([FindAsk.images]).
  Future<Map<String, String?>> _imagesOf(ChatImages? images) async => {
    if (images != null)
      for (final MapEntry(key: id, value: line) in (await images.kept(
        chatId,
      )).entries)
        if (_words.heldBy(ChatImages.nameOf(id))) id: line,
  };

  /// Tells what its reading [said], with the cards it came back past, each
  /// before what is older.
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
      items.add(_finds._itemOf(chatId, found));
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
    _stop?.call();
    over();
    unawaited(_told.close());
  }
}
