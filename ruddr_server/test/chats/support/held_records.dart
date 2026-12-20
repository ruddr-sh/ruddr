import 'dart:async';

/// The chats' models' streams' reads of decisions and pages that wait while
/// a gate is shut (S527), as a test holds them through ChatModels'
/// `recordPace` ([pace]): each record [holds] takes waits for [open], the
/// others go on. The services hold every record, so a read reads none of
/// its files: this stands for what one still waits for, the writes given
/// before it, the commits read as the server starts, or a review's first
/// read.
final class HeldRecords {
  HeldRecords(this.holds);

  /// Whether a read of the record waits: a page's with [page], else a
  /// decision's, by its id.
  final bool Function({required bool page, required int id}) holds;

  final _reached = Completer<void>();
  final _gate = Completer<void>();

  /// How many reads waited at the gate while it was shut.
  var waited = 0;

  /// Completes once a read waits.
  Future<void> get reached => _reached.future;

  /// What a read of the record waits for: the gate, while it's shut and
  /// [holds] takes the record; nothing else.
  Future<void>? pace({required bool page, required int id}) {
    if (_gate.isCompleted || !holds(page: page, id: id)) return null;
    waited++;
    if (!_reached.isCompleted) _reached.complete();
    return _gate.future;
  }

  /// Lets every read go on, those waiting and those to come.
  void open() {
    if (!_gate.isCompleted) _gate.complete();
  }
}
