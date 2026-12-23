import 'dart:async';

import 'package:ruddr_client/standing.dart';

import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../terminals/chat_terminals.dart';
import 'kept_reads.dart';

/// The numbers a project's views show in the rail (S621; shell.md, *A
/// Projects view*): its pages and its decisions that wait on you, the rows
/// of its work that do, and whether one of its terminals printed. Each is
/// what its view's list counts, by the same rule (standing.dart), counted
/// from what the server holds: the rows and the threads of its decisions
/// and pages (S527), its work's rows (S159) and hc's terminals. A watch
/// counts them once, then moves each as what it counts moves, so no device
/// reads a list to show one.
final class RailNumbers {
  RailNumbers({
    required this.decisions,
    required this.terminals,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// The decisions, with their pages and the reviews, whose work it
  /// counts.
  final DecisionService decisions;

  final ChatTerminals terminals;

  final void Function(String message) _log;

  /// Project [projectId]'s numbers, as `projects.watchNumbers` streams
  /// them: all of them, then all of them again each time one changes. Its
  /// pages' and its decisions' are in the first; its work's and its
  /// terminals' too, unless what counts them isn't known yet, and then they
  /// come once it is, or stay null where it can't be read, logged. A project
  /// whose work was never read has none until its rows come, so its work
  /// says 0 first, as its list shows none.
  Stream<ProjectNumbersEvent> watch(int projectId) =>
      _Count(this, projectId).stream;
}

/// One watch's count of a project's numbers ([RailNumbers.watch]), while
/// it's listened to: what of the project waits on you, by its id or key.
final class _Count {
  _Count(this._numbers, this._projectId);

  final RailNumbers _numbers;
  final int _projectId;

  late final _told = StreamController<ProjectNumbersEvent>(
    onListen: _start,
    onCancel: _stop,
  );

  Stream<ProjectNumbersEvent> get stream => _told.stream;

  /// The pages, the decisions and the rows of its work that wait on you.
  final _pages = <int>{};
  final _waiting = <int>{};
  Set<String>? _work;

  /// Whether one of its terminals printed since you last looked at it.
  bool? _printed;

  final _follows = <StreamSubscription<Object?>>[];

  /// Each page's counts, one after another, so that the last to end is of
  /// the page as it last moved.
  late final _reads = KeptReads<int, void>(_countPage);

  /// Whether its pages and its decisions were counted, and the numbers as
  /// last told.
  var _counted = false;
  (int, int, int?, bool?)? _last;

  DecisionService get _decisions => _numbers.decisions;

  Future<void> _start() async {
    // Followed before they're counted, so that none moves unseen.
    _follows
      ..add(_decisions.moved.listen(_decisionMoved))
      ..add(_decisions.pages.moved.listen(_pageMoved))
      ..add(
        _decisions.reviews
            .work(_projectId)
            .listen(
              _workTold,
              onError: (Object error) => _failed('work', error),
            ),
      )
      ..add(
        _numbers.terminals
            .watchProject(_projectId)
            .listen(
              _terminalsTold,
              onError: (Object error) => _failed('terminals', error),
            ),
      );
    try {
      (await _decisions.ofProject(_projectId)).forEach(_countDecision);
      await Future.wait([
        for (final id in await _decisions.pages.ofProject(_projectId))
          _reads.next(id),
      ]);
    } on Object catch (error, stack) {
      if (_told.isClosed) return;
      _told.addError(error, stack);
      await _told.close();
      return;
    }
    _counted = true;
    _tell();
  }

  Future<void> _stop() async {
    for (final follow in _follows) {
      await follow.cancel();
    }
    _follows.clear();
  }

  /// A decision moved: it's counted again, and with it the page it's asked
  /// on, both told at once.
  void _decisionMoved(int decisionId) {
    final row = _decisions.rowOf(decisionId);
    if (row == null || row.projectId != _projectId) return;
    _countDecision(row);
    final asks = _decisions.pages.pageAsking(row);
    if (asks == null) return _tell();
    unawaited(_reads.next(asks).then((_) => _tell()));
  }

  void _countDecision(Decision row) =>
      DecisionService.turnOf(row) == DecisionTurn.you
      ? _waiting.add(row.id!)
      : _waiting.remove(row.id);

  void _pageMoved(int pageId) {
    if (_decisions.pages.rowOf(pageId)?.projectId != _projectId) return;
    unawaited(_reads.next(pageId).then((_) => _tell()));
  }

  /// Counts page [pageId] by where it stands now. One that can't be read
  /// stays as it was, logged.
  Future<void> _countPage(int pageId) async {
    try {
      final stands = await _decisions.pages.standsOf(pageId);
      if (stands?.standing == Standing.waiting) {
        _pages.add(pageId);
      } else {
        _pages.remove(pageId);
      }
    } on Object catch (error) {
      _failed('page $pageId', error);
    }
  }

  void _workTold(WorkEvent event) {
    final work = _work ??= {};
    switch (event.kind) {
      case WorkEventKind.snapshot:
        work.clear();
        event.rows?.forEach(_countWork);
      case WorkEventKind.changed:
        if (event.row case final row?) _countWork(row);
      case WorkEventKind.removed:
        work.remove(event.key);
      case WorkEventKind.read || WorkEventKind.unknown:
        return;
    }
    _tell();
  }

  void _countWork(WorkRow row) =>
      workWaitsOnYou(
        waitingOnYou: row.group == ReviewGroup.waitingOnYou,
        asksYou: row.waits != null,
      )
      ? _work!.add(row.key)
      : _work!.remove(row.key);

  void _terminalsTold(TerminalsEvent event) {
    _printed = event.terminals?.any((each) => each.unseen ?? false) ?? false;
    _tell();
  }

  void _failed(String what, Object error) =>
      _numbers._log('could not count project $_projectId\'s $what: $error');

  /// Tells the numbers as they are now, once its pages and its decisions
  /// were counted, unless they stand as last told.
  void _tell() {
    if (!_counted || _told.isClosed) return;
    final now = (_pages.length, _waiting.length, _work?.length, _printed);
    if (now == _last) return;
    _told.add(
      ProjectNumbersEvent(
        kind: _last == null
            ? ProjectNumbersEventKind.snapshot
            : ProjectNumbersEventKind.changed,
        numbers: ProjectNumbers(
          pages: now.$1,
          decisions: now.$2,
          work: now.$3,
          printed: now.$4,
        ),
      ),
    );
    _last = now;
  }
}
