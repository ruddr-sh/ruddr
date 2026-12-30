/// Who has the data folder's disk (S863): a backup, which reads its files whole,
/// or a land, which has the PC, or what the server tidies there at rest, a step
/// at a time, as an old patch packed or an old review's folder removed.
///
/// - **A backup or a land** ([undisturbed]) begins once the steps under way
///   ended, and none begins until it's done. The two may run at once.
/// - **A step** ([tidy]) never waits for either: it isn't taken, and a later
///   look does it.
final class DiskTurns {
  var _undisturbed = 0;
  final _steps = <Future<void>>{};

  /// Runs [work] with no step beside it: at once with none under way.
  Future<T> undisturbed<T>(Future<T> Function() work) async {
    _undisturbed++;
    try {
      while (_steps.isNotEmpty) {
        await Future.wait([..._steps]);
      }
      return await work();
    } finally {
      _undisturbed--;
    }
  }

  /// Runs [step], unless a backup or a land is under way or waits to begin:
  /// whether it did.
  Future<bool> tidy(Future<void> Function() step) async {
    if (_undisturbed > 0) return false;
    final run = step();
    final ended = run.then<void>((_) {}, onError: (Object _) {});
    _steps.add(ended);
    try {
      await run;
      return true;
    } finally {
      _steps.remove(ended);
    }
  }
}
