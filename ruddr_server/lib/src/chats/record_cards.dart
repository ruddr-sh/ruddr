import 'dart:convert';

import '../generated/protocol.dart';

/// What a card reads of a decision or a page before it's opened (S527;
/// chat-open/p2 A; L457), as a stream that names cards sends each record:
/// its row, its questions, and what its card counts. Its thread's words,
/// its options' and its commits come with its own read as it opens
/// (`decisions.get`, `pages.get`). A record's standing stays whole for an
/// app that names no cards (startup.md, *The wire only grows*).
abstract final class RecordCards {
  /// [whole] as its card reads it: its row; its latest version's question,
  /// each option's id, title and mark, a check's context and code lines,
  /// and its captures' names, its options' words blank, its captures' sizes
  /// and its commits left out; and each entry of its thread as
  /// [decisionEntry] has it.
  static ChatDecision decision(ChatDecision whole) => ChatDecision(
    decision: whole.decision,
    version: version(whole.version, kind: whole.decision.kind),
    thread: [for (final entry in whole.thread) decisionEntry(entry)],
  );

  /// [whole], a decision of [kind]'s latest version, as its card reads it
  /// ([decision]).
  static DecisionVersion version(
    DecisionVersion whole, {
    required DecisionKind kind,
  }) => whole.copyWith(
    blocks: [
      for (final (index, block) in whole.blocks.indexed)
        // Its question, `q`, and a check's context, `ctx`, as they are.
        index == 0 || (index == 1 && kind == DecisionKind.check)
            ? block
            : block.copyWith(text: ''),
    ],
    captureSizes: null,
    commits: null,
  );

  /// [whole], one of a decision's thread's entries, as its card reads it:
  /// its kind, its id, its time and what it points at, none of its words.
  static DecisionEntry decisionEntry(DecisionEntry whole) => whole.copyWith(
    element: null,
    words: null,
    text: null,
    chips: null,
    images: null,
  );

  /// [whole] as its card reads it: its row, its questions, a review's card,
  /// and each entry of its thread as [pageEntry] has it; neither its
  /// version nor its notes unread, which its pane reads as it opens.
  static ChatPageState page(ChatPageState whole) => ChatPageState(
    page: whole.page,
    version: null,
    thread: [for (final entry in whole.thread) pageEntry(entry)],
    unread: const [],
    questions: whole.questions,
    review: whole.review,
  );

  /// [whole], one of a page's thread's entries, as its card reads it, as
  /// [decisionEntry] has a decision's; but one with no words and no picture,
  /// as the note Resolve begins in a thread of GitHub's (S304), says so, its
  /// text blank: it never goes to an agent, so its card counts it among no
  /// notes to send.
  static PageEntry pageEntry(PageEntry whole) => whole.copyWith(
    element: null,
    words: null,
    text: switch (whole) {
      PageEntry(text: '', images: null || []) => '',
      _ => null,
    },
    chips: null,
    images: null,
    changes: null,
  );
}

/// What one card-taking stream told of each record it holds (S527;
/// chat-open/p2 A), to tell it what moved since rather than the record
/// again: a record told for the first time, or again, comes as its card
/// whole ([RecordCards]); one it holds, as what moved of it.
final class CardsTold {
  final _decisions = <int, _DecisionTold>{};
  final _pages = <int, _PageTold>{};

  /// [whole] as the stream tells it: as its card, for one it holds not, or
  /// [again]; else as what moved of it since, null when nothing did.
  ({ChatDecision? card, ChatDecisionMove? move}) decision(
    ChatDecision whole, {
    bool again = false,
  }) {
    final id = whole.decision.id!;
    final told = _decisions[id];
    final now = _DecisionTold.of(whole);
    _decisions[id] = now;
    if (told == null || again || now.entries < told.entries) {
      return (card: RecordCards.decision(whole), move: null);
    }
    final row = now.row == told.row ? null : whole.decision;
    final version =
        now.version == told.version && _same(now.captures, told.captures)
        ? null
        : RecordCards.version(whole.version, kind: whole.decision.kind);
    final entries = [
      for (final entry in whole.thread.skip(told.entries))
        RecordCards.decisionEntry(entry),
    ];
    if (row == null && version == null && entries.isEmpty) {
      return (card: null, move: null);
    }
    return (
      card: null,
      move: ChatDecisionMove(
        decisionId: id,
        decision: row,
        version: version,
        entries: entries.isEmpty ? null : entries,
      ),
    );
  }

  /// [whole] as the stream tells it, as [decision] tells a decision.
  ({ChatPageState? card, ChatPageMove? move}) page(
    ChatPageState whole, {
    bool again = false,
  }) {
    final id = whole.page.id!;
    final told = _pages[id];
    final now = _PageTold.of(whole);
    _pages[id] = now;
    if (told == null || again || now.entries < told.entries) {
      return (card: RecordCards.page(whole), move: null);
    }
    final row = now.row == told.row ? null : whole.page;
    final entries = [
      for (final entry in whole.thread.skip(told.entries))
        RecordCards.pageEntry(entry),
    ];
    final questions = _same(now.questions, told.questions)
        ? null
        : whole.questions;
    final review = now.review == told.review ? null : whole.review;
    if (row == null && entries.isEmpty && questions == null && review == null) {
      return (card: null, move: null);
    }
    return (
      card: null,
      move: ChatPageMove(
        pageId: id,
        page: row,
        entries: entries.isEmpty ? null : entries,
        questions: questions,
        review: review,
      ),
    );
  }

  /// Lets go of decision [id]: the stream holds it no more.
  void forgetDecision(int id) => _decisions.remove(id);

  /// Lets go of page [id]: the stream holds it no more.
  void forgetPage(int id) => _pages.remove(id);

  /// Keeps those of [decisions] and those [pages] says it holds alone.
  void keep(Set<int> decisions, bool Function(int pageId) pages) {
    _decisions.removeWhere((id, _) => !decisions.contains(id));
    _pages.removeWhere((id, _) => !pages(id));
  }

  static bool _same<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var at = 0; at < a.length; at++) {
      if (a[at] != b[at]) return false;
    }
    return true;
  }
}

/// What a stream told of a decision: its row, as its JSON, its latest
/// version's number and captures, and how many of its thread's entries.
final class _DecisionTold {
  _DecisionTold.of(ChatDecision whole)
    : row = jsonEncode(whole.decision),
      version = whole.version.version,
      captures = whole.version.captures,
      entries = whole.thread.length;

  final String row;
  final int version;
  final List<String> captures;
  final int entries;
}

/// What a stream told of a page: its row, as its JSON, how many of its
/// thread's entries, its questions and a review's card, as its JSON.
final class _PageTold {
  _PageTold.of(ChatPageState whole)
    : row = jsonEncode(whole.page),
      entries = whole.thread.length,
      questions = whole.questions,
      review = whole.review == null ? null : jsonEncode(whole.review);

  final String row;
  final int entries;
  final List<int> questions;
  final String? review;
}
