part of 'decision_service.dart';

/// A note's thread on a page or a review whose agent answered words of
/// yours there, and you haven't read that answer (S356;
/// [PageService._answeredIn]): its note, when that answer came, and the
/// path its note keeps.
typedef _Answer = ({String note, DateTime at, String? path});

/// The threads where each chat's agent answered words of yours, and you
/// haven't read its answer (S356; threads.md, *A reply to your note says
/// where it is*): a note's on a page or a review its chat holds, undropped,
/// and a decision's whose agent its chat's is ([DecisionService._heardIn]).
/// Each goes by the read that takes its dot: a note's (pages.read), its
/// thread's read again as it moves; a decision's (decisions.seen), its row's
/// [Decision.replyUnseen]. Each chat's are worked out again as a page's
/// thread or row moves, or a decision's does, and told when they changed.
final class _Answers {
  _Answers(this._decisions);

  final DecisionService _decisions;

  /// Each page's notes answered ([PageService._answeredIn]), by its row's
  /// id, as its thread was last read; none for a page with none.
  final _pages = <int, List<_Answer>>{};

  /// Each decision's latest reply, by its row's id: your note or answer it
  /// went to, and when it came.
  final _replies = <int, ({String to, DateTime at})>{};

  /// Each chat's threads, by its id, as last told; none for a chat with
  /// none.
  final _told = <int, List<AnsweredThread>>{};

  final _moves = TellsInOrder<int>();

  /// Each chat whose threads moved, by id, as they move.
  Stream<int> get moves => _moves.stream;

  /// Chat [chatId]'s threads, the newest answer first.
  List<AnsweredThread> of(int chatId) => _told[chatId] ?? const [];

  /// Takes [thread], page [row]'s whole as it stands now.
  void pageRead(Page row, List<Map<String, Object?>> thread) {
    final answers = PageService._answeredIn(thread, row);
    if (answers.isEmpty) {
      _pages.remove(row.id);
    } else {
      _pages[row.id!] = answers;
    }
  }

  /// Takes [thread], decision [decisionId]'s whole as it stands now.
  void decisionRead(int decisionId, List<Map<String, Object?>> thread) {
    final reply = thread.lastWhere(
      (entry) => entry['kind'] == 'reply',
      orElse: () => const <String, Object?>{},
    );
    if (reply case {'replyTo': final String to, 'at': final String at}) {
      _replies[decisionId] = (to: to, at: DateTime.parse(at));
    } else {
      _replies.remove(decisionId);
    }
  }

  /// Takes [reply], decision [decisionId]'s latest, just kept.
  void replied(int decisionId, DecisionEntry reply) =>
      _replies[decisionId] = (to: reply.replyTo!, at: reply.at);

  /// Works out each chat's threads again, from the pages' and the
  /// decisions' rows as they stand, and tells each chat whose changed;
  /// nothing until the rows kept were read, whose start tells them all.
  void moved() {
    if (!_decisions._isRead || _moves.isClosed) return;
    final now = <int, List<AnsweredThread>>{};
    for (final MapEntry(key: pageId, value: answers) in _pages.entries) {
      final row = _decisions.pages._rows[pageId];
      final chatId = row?.holder;
      // A review no chat holds (S567) answers in no chat's threads.
      if (row == null || chatId == null || row.droppedAt != null) continue;
      final review = row.kind == PageKind.review;
      for (final answer in answers) {
        (now[chatId] ??= []).add(
          AnsweredThread(
            kind: review ? AnsweredThreadKind.review : AnsweredThreadKind.page,
            title: review
                ? switch (answer.path) {
                    final path? when fileLinesOf(path) != null => path,
                    _ => row.topic,
                  }
                : switch (row.issue) {
                    // Its number, as the app calls it (A755).
                    final issue? => '#$issue',
                    null => row.title ?? row.topic,
                  },
            at: answer.at,
            pageId: pageId,
            note: answer.note,
          ),
        );
      }
    }
    for (final MapEntry(key: decisionId, value: reply) in _replies.entries) {
      final row = _decisions._rows[decisionId];
      if (row == null || !row.replyUnseen) continue;
      (now[_decisions._heardIn(row)] ??= []).add(
        AnsweredThread(
          kind: AnsweredThreadKind.decision,
          title: DecisionService._idOf(row),
          at: reply.at,
          decisionId: decisionId,
          note: reply.to,
        ),
      );
    }
    for (final threads in now.values) {
      threads.sort(_newestFirst);
    }
    for (final chatId in {..._told.keys, ...now.keys}) {
      final threads = now[chatId] ?? const <AnsweredThread>[];
      if (_same(threads, of(chatId))) continue;
      if (threads.isEmpty) {
        _told.remove(chatId);
      } else {
        _told[chatId] = threads;
      }
      _moves.add(chatId);
    }
  }

  Future<void> close() => _moves.close();

  /// The newest answer first; of two at once, a page's or a review's
  /// before a decision's, each by its row's id, then by its note's.
  static int _newestFirst(AnsweredThread a, AnsweredThread b) {
    final at = b.at.compareTo(a.at);
    if (at != 0) return at;
    if ((a.pageId != null) != (b.pageId != null)) {
      return a.pageId != null ? -1 : 1;
    }
    final row = (a.pageId ?? a.decisionId!).compareTo(
      b.pageId ?? b.decisionId!,
    );
    if (row != 0) return row;
    return entryNumberOf(
      a.note,
    ).compareTo(entryNumberOf(b.note));
  }

  static bool _same(List<AnsweredThread> a, List<AnsweredThread> b) =>
      jsonEncode([for (final thread in a) thread.toJson()]) ==
      jsonEncode([for (final thread in b) thread.toJson()]);
}
