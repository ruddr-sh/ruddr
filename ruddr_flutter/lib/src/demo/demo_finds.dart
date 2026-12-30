import 'dart:async';

import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_client/message_words.dart' show messageWordsOf;

import '../backend/fake_backend.dart';
import '../model/chat.dart';
import '../model/chat_find.dart';
import '../model/decision.dart';
import '../model/named_file.dart';
import '../model/project.dart';
import '../model/thread.dart';
import '../model/time_order.dart';

/// What the demo finds of its own world (A651; phone.md, *A demo*), what you
/// wrote and its agents answered since it opened with it: the words of a
/// chat, and of every chat at once (navigation.md, *Find in a chat*, *Find*),
/// its side threads' among them, the decisions (decisions.md), and the files a
/// chat's words name. Each by the server's own rule, which the app's fake
/// leaves to a test to say.
mixin DemoFinds on FakeBackend {
  /// What [chat] holds of [words], the newest first, in one answer that is
  /// its last.
  @override
  Stream<ChatFound> findInChat(ChatId chat, String words) => Stream.value(
    ChatFound(items: _foundIn(chat, FindWords.of(words)), done: true),
  );

  /// The chats where [words] were said, the latest first, in one answer that
  /// is its last: what you, their agents and those that write to them said,
  /// never a card's name, which its own list finds.
  @override
  Stream<MessagesFound> findInMessages(String words) {
    final wanted = FindWords.of(words);
    final latest = [...chats]
      ..sort((a, b) => laterFirst(a.latestAt, b.latestAt));
    return Stream.value(
      MessagesFound(
        chats: [for (final chat in latest) ?_saidOf(chat.id, wanted)],
        done: true,
      ),
    );
  }

  /// [chat]'s newest message that says [words], a side thread's as any, and
  /// how many do; null for none.
  MessagesIn? _saidOf(ChatId chat, FindWords words) {
    final said = [
      for (final item in itemsOf(chat))
        if (item is ThreadLine)
          ..._saidInThread(chat, item, words)
        else if (_foundOf(chat, item, words) case final found?
            when _saidBySomeone(found.kind))
          (found: found, at: found.at, by: found.kind),
    ];
    if (said.isEmpty) return null;
    final newest = said.reduce((a, b) => b.at.isBefore(a.at) ? a : b);
    return MessagesIn(
      chat: chat,
      newest: newest.found,
      at: newest.at,
      by: newest.by,
      count: said.length,
    );
  }

  /// What was said in the side thread of [line], in [chat], that says [words],
  /// the oldest first: each as the thread's line in the chat, with the
  /// message's words, its own time and whose it is. Not the message the thread
  /// started from, which is the chat's own.
  List<({FoundItem found, DateTime at, FoundKind by})> _saidInThread(
    ChatId chat,
    ThreadLine line,
    FindWords words,
  ) {
    final own = {for (final item in itemsOf(chat)) item.id};
    final code = _saidIn(chat, line)?.code;
    return [
      for (final item in threadItemsOf(line.thread))
        if (!own.contains(item.id))
          if (_foundOf(chat, item, words) case final said?
              when _saidBySomeone(said.kind))
            (
              found: FoundItem(
                itemId: line.id,
                kind: FoundKind.thread,
                at: line.at,
                text: said.text,
                name: code?.toUpperCase(),
              ),
              at: said.at,
              by: said.kind,
            ),
    ];
  }

  static bool _saidBySomeone(FoundKind kind) => switch (kind) {
    FoundKind.yours ||
    FoundKind.agent ||
    FoundKind.mailIn ||
    FoundKind.mailOut => true,
    _ => false,
  };

  /// What [chat] holds of [words], the newest first, a side thread once: by the
  /// newest said in it that holds them, else by its name.
  List<FoundItem> _foundIn(ChatId chat, FindWords words) => [
    for (final item in itemsOf(chat).reversed)
      ?switch (item) {
            ThreadLine() => _saidInThread(chat, item, words).lastOrNull?.found,
            _ => null,
          } ??
          _foundOf(chat, item, words),
  ];

  /// [item], of [chat] or a side thread of its, as a Find of [words] says it;
  /// null where it doesn't hold them.
  FoundItem? _foundOf(ChatId chat, ThreadItem item, FindWords words) {
    final said = _saidIn(chat, item);
    if (said == null) return null;
    final (:kind, :text, :name, :code) = said;
    if (!words.heldBy(text) && (code == null || !_isCode(words, code))) {
      return null;
    }
    return FoundItem(
      itemId: item.id,
      kind: kind,
      at: item.at,
      text: excerptOf(text, words).text,
      name: name ?? code?.toUpperCase(),
      seed: switch (item) {
        FromAgent(chat: final other?) ||
        TeamCall(toChat: final other?) => _rowOf(other)?.seed,
        _ => null,
      },
    );
  }

  /// Whether [words] are [code] typed alone, as `p1` finds a decision.
  static bool _isCode(FindWords words, String code) =>
      words.parts.length == 1 && words.parts.single == code;

  /// What a Find reads of [item] in [chat]: its words, whose they are, and
  /// for a card, its name and its code; null for what holds none.
  ({FoundKind kind, String text, String? name, String? code})? _saidIn(
    ChatId chat,
    ThreadItem item,
  ) {
    ({FoundKind kind, String text, String? name, String? code}) said(
      FoundKind kind,
      String text, {
      String? name,
      String? code,
    }) => (kind: kind, text: messageWordsOf(text), name: name, code: code);
    return switch (item) {
      YourMessage(:final lineText) => said(FoundKind.yours, lineText),
      AgentMessage(:final text) => said(FoundKind.agent, text),
      FromAgent(:final text, :final name) => said(
        FoundKind.mailIn,
        text,
        name: name,
      ),
      TeamCall(kind: TeamCallKind.started || TeamCallKind.sent) => said(
        FoundKind.mailOut,
        item.text,
        name: item.toName,
      ),
      DecisionCard(:final decision) => switch (decisions
          .where((each) => each.id == decision)
          .firstOrNull) {
        final row? => said(
          FoundKind.decision,
          row.question,
          code: row.code.toLowerCase(),
        ),
        null => null,
      },
      PageCard(:final page) => switch (agentPages
          .where((each) => each.id == page)
          .firstOrNull
          ?.title) {
        final title? => said(FoundKind.page, title),
        null => null,
      },
      IssueCard(:final title, :final number) => said(
        FoundKind.issue,
        title,
        code: '#$number',
      ),
      ThreadLine(:final thread) => switch (threadsOf(
        chat,
      ).where((each) => each.id == thread).firstOrNull) {
        final row? => said(FoundKind.thread, row.topic, code: row.code),
        null => null,
      },
      _ => null,
    };
  }

  /// The decisions of [project], or of every project, that hold [text], in
  /// [chat] alone when given, the newest first: by their code or topic, else
  /// by the first line that holds it, of their question, their context, their
  /// options, your notes and answers, or their agents' replies.
  @override
  Future<List<DecisionMatch>> findDecisions(
    String text, {
    required ProjectId? project,
    ChatId? chat,
  }) async {
    final wanted = text.trim().toLowerCase();
    if (wanted.isEmpty) return const [];
    final topic = wanted.replaceAll(RegExp(r'\s+'), '-');
    final byName = <DecisionMatch>[];
    final byWords = <DecisionMatch>[];
    final rows = [
      for (final row in decisions)
        if (chat == null
            ? project == null || row.project == project
            : row.chat == chat)
          row,
    ]..sort((a, b) => b.openedAt!.compareTo(a.openedAt!));
    for (final row in rows) {
      final code = row.code.toLowerCase();
      if (code == wanted ||
          '${row.topic}/$code' == wanted ||
          row.topic == topic) {
        byName.add(DecisionMatch(decision: row.id, where: MatchedIn.code));
      } else if (_matchIn(row, wanted) case final match?) {
        byWords.add(match);
      }
    }
    return [...byName, ...byWords];
  }

  DecisionMatch? _matchIn(Decision row, String wanted) {
    final view = decisionViewOf(row.id);
    if (view == null) return null;
    for (final block in view.blocks) {
      final line =
          _lineHolding(block.title, wanted) ?? _lineHolding(block.text, wanted);
      if (line == null) continue;
      return switch (block.id) {
        'q' => DecisionMatch(
          decision: row.id,
          where: MatchedIn.question,
          line: line,
        ),
        'ctx' => DecisionMatch(
          decision: row.id,
          where: MatchedIn.context,
          line: line,
        ),
        final option => DecisionMatch(
          decision: row.id,
          where: MatchedIn.option,
          option: option,
          line: line,
        ),
      };
    }
    for (final entry in view.thread) {
      final where = switch (entry.kind) {
        DecisionEntryKind.note => MatchedIn.note,
        DecisionEntryKind.answer => MatchedIn.answer,
        DecisionEntryKind.reply => MatchedIn.reply,
        _ => null,
      };
      if (where == null) continue;
      if (_lineHolding(entry.text, wanted) case final line?) {
        return DecisionMatch(decision: row.id, where: where, line: line);
      }
    }
    return null;
  }

  /// The first line of [text] that holds [wanted], in small letters, its
  /// case aside; null for none.
  static String? _lineHolding(String? text, String wanted) {
    for (final line in (text ?? '').split('\n')) {
      if (line.toLowerCase().contains(wanted)) return line.trim();
    }
    return null;
  }

  /// The files of [chat]'s project that the words of [texts] name, by their
  /// path there, or by the whole of it.
  @override
  Future<List<Map<String, NamedFile>>?> filesNamed(
    ChatId chat,
    List<TextNaming> texts,
  ) async {
    final row = _rowOf(chat);
    final (project, folder) = (row?.projectId, row?.folder);
    if (project == null || folder == null) return [for (final _ in texts) {}];
    NamedFile? named(String words) {
      final path = words.startsWith('$folder/')
          ? words.substring(folder.length + 1)
          : words;
      return fileAt(folder, path) != null
          ? NamedFile([(project: project, worktree: folder, path: path)])
          : null;
    }

    return [
      for (final text in texts)
        {for (final words in text.words) words: ?named(words)},
    ];
  }

  Chat? _rowOf(ChatId chat) =>
      chats.where((each) => each.id == chat).firstOrNull;
}
