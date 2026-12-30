/// A page as the server holds it, for what's sent of it before it's opened
/// (S1007).
library;

import 'dart:convert';

import '../chats/record_cards.dart';
import '../generated/protocol.dart';
import 'thread_rules.dart';

/// A page as a chat's model and its project's kept list hold it (S154, S173):
/// its row, its thread's lines as they're held (S527), the questions asked on
/// it, and a review's card, all as one read of them found it. It's sent as its
/// card reads it ([card]), or [whole] to an app that names no cards.
///
/// Its card holds its row, its questions, and of its thread what a list or a
/// card reads alone: when its latest version came, and each thread that counts
/// ([threads]). A team's review holds thousands of findings, each resolved,
/// and no card reads one.
final class HeldPage {
  HeldPage({
    required this.page,
    required this.lines,
    required this.questions,
    required this.counted,
    required this.review,
    required this._entryOf,
    required this._whole,
  });

  final Page page;

  /// Its thread, as [HeldThreads] holds it: no one changes it, and each write
  /// of it gives the page another.
  final List<Map<String, Object?>> lines;

  /// The decisions asked on it, by id, in the order they were opened.
  final List<int> questions;

  /// Those of [questions] its card and its lists count
  /// ([DecisionService.isCounted]), which come with it: a settled one is read
  /// as it's opened.
  final List<int> counted;

  /// A review's card; null for any other page, and for one git can't read
  /// now.
  final ChatReview? review;

  /// One of [lines], as the app gets it.
  final PageEntry Function(Map<String, Object?> line) _entryOf;

  final ChatPageState? Function() _whole;

  /// It with its thread whole, its latest version and the notes with a reply
  /// you haven't read, for an app that names no cards (startup.md, *The wire
  /// only grows*). Null where one of its lines can't be told, on its card or
  /// not: that app goes without this page alone.
  late final ChatPageState? whole = _whole();

  /// It as its card reads it ([RecordCards.pageEntry]), made once: each stream
  /// that begins is sent this one.
  late final ChatPageState card = ChatPageState(
    page: page,
    version: null,
    thread: [
      for (final (index, line) in lines.indexed)
        if (_onCard(index, line)) RecordCards.pageEntry(_entryOf(line)),
    ],
    unread: const [],
    questions: questions,
    review: review,
  );

  /// It as a stream that takes cards or not is sent it: [card], or [whole].
  ChatPageState? sent({required bool cards}) => cards ? card : whole;

  /// Whether a read that found it as [page], with these [lines], [questions],
  /// [counted] and [review], found it as it is: its card stands as it was made.
  bool isStill(
    Page page,
    List<Map<String, Object?>> lines, {
    required List<int> questions,
    required List<int> counted,
    required ChatReview? review,
  }) =>
      identical(page, this.page) &&
      identical(lines, this.lines) &&
      _sameIds(questions, this.questions) &&
      _sameIds(counted, this.counted) &&
      (identical(review, this.review) || jsonEncode(review) == _review);

  /// The questions that come with it, to a stream that takes cards or not.
  List<int> questionsFor({required bool cards}) => cards ? counted : questions;

  /// Its threads its card holds, by the notes that start them: those with
  /// words of yours its agent wasn't given, which wait to be sent, or may once
  /// its row says so; and, but for a review, whose card counts no more, those
  /// open. Each is there whole, what closed it too, so that a word of yours
  /// taken back leaves it as it stands here.
  late final Set<String> threads = {
    if (page.kind != PageKind.review) ..._read.open,
    for (final MapEntry(key: note, value: number) in _read.yours.entries)
      if (number > page.watchedUpTo) note,
  };

  late final _PageRead _read = _PageRead.of(lines);
  late final String _row = jsonEncode(page);
  late final String _review = jsonEncode(review);

  /// Whether [line], the [index]th of [lines], is on its card.
  bool _onCard(int index, Map<String, Object?> line) =>
      index == _read.version ||
      !_read.gone.contains(line['id']) && _isIn(threads, line);

  /// Whether [line] is in one of [threads].
  static bool _isIn(Set<String> threads, Map<String, Object?> line) =>
      switch (line) {
        {
          'kind': 'note' || 'agentNote' || 'finding',
          'id': final String note,
        } ||
        {
          'kind':
              'write' ||
              'reply' ||
              'draft' ||
              'discard' ||
              'posted' ||
              'resolve' ||
              'reopen',
          'note': final String note,
        } => threads.contains(note),
        {'kind': 'version', 'answers': final List<Object?> answers} =>
          answers.any(threads.contains),
        _ => false,
      };

  /// What a stream that told [told], this page as it stood before, tells of it
  /// now: what moved of its card since (S527), null when nothing its card reads
  /// did. It's the card again for one not told yet, and for one where a thread
  /// told before then counts again, as your words in a settled one make it.
  ({ChatPageState? card, ChatPageMove? move}) since(HeldPage? told) {
    if (identical(told, this)) return (card: null, move: null);
    if (told == null ||
        lines.length < told.lines.length ||
        _countsAgain(told)) {
      return (card: card, move: null);
    }
    final shown = {...told.threads, ...threads};
    final entries = [
      for (final line in lines.skip(told.lines.length))
        if (_moves(shown, line)) RecordCards.pageEntry(_entryOf(line)),
    ];
    final row = _row == told._row ? null : page;
    final asked = _sameIds(questions, told.questions) ? null : questions;
    final reviewed = _review == told._review ? null : review;
    if (row == null && entries.isEmpty && asked == null && reviewed == null) {
      return (card: null, move: null);
    }
    return (
      card: null,
      move: ChatPageMove(
        pageId: page.id!,
        page: row,
        entries: entries.isEmpty ? null : entries,
        questions: asked,
        review: reviewed,
      ),
    );
  }

  /// Whether one of [threads] began before [told] was, whose card didn't hold
  /// it.
  bool _countsAgain(HeldPage told) {
    final came = threads.difference(told.threads);
    return came.isNotEmpty &&
        told.lines.any((line) => came.contains(line['id']));
  }

  /// Whether [line], new since the card was told, changes what a card that
  /// holds [shown] reads: a version, one in those threads, or your delete or
  /// edit of words there.
  bool _moves(Set<String> shown, Map<String, Object?> line) => switch (line) {
    {'kind': 'version'} => true,
    {'kind': 'delete', 'deletes': final String id} ||
    {'kind': 'edit', 'edits': final String id} => lines.any(
      (each) => each['id'] == id && _isIn(shown, each),
    ),
    _ => _isIn(shown, line),
  };

  static bool _sameIds(List<int> a, List<int> b) =>
      a.length == b.length && a.indexed.every((each) => each.$2 == b[each.$1]);
}

/// What the lines of a page's thread say to its card, whatever its row says:
/// read once for each write of the thread, however many streams ask, and kept
/// with the lines it's of.
final class _PageRead {
  _PageRead._(this.lines)
    : gone = deletedIn(lines),
      open = {
        for (final MapEntry(key: note, value: stands) in standsIn(
          lines,
        ).entries)
          if (stands.open) note,
      },
      version = lines.lastIndexWhere((line) => line['kind'] == 'version') {
    for (final line in lines) {
      if (gone.contains(line['id'])) continue;
      if (line
          case {'kind': 'note', 'id': final String note} ||
              {'kind': 'write', 'note': final String note}) {
        yours[note] = entryNumberOf(line['id']);
      }
    }
  }

  factory _PageRead.of(List<Map<String, Object?>> lines) =>
      _kept[lines] ??= _PageRead._(lines);

  static final _kept = Expando<_PageRead>('what a page\'s lines say');

  final List<Map<String, Object?>> lines;

  /// The ids of yours you deleted.
  final Set<String> gone;

  /// The threads open, by the notes that start them.
  final Set<String> open;

  /// Where its latest version's line is; -1 for none.
  final int version;

  /// The number of the latest of yours in each thread that holds any.
  final yours = <String, int>{};
}
