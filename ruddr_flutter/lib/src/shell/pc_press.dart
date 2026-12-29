import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/server_api.dart' show isUnreached;
import 'machine_state.dart' show machineCalledProvider;
import 'menu_toast.dart' show menuToastProvider;
import 'out_of_reach.dart' show serverReachProvider;

/// That [pc], by the name the app gives it, can't be reached, wherever what
/// you press says so: a phone's Unpair, a question's yes ([PcPress.why]), or
/// the app's one toast.
String pcUnreached(String pc) => "$pc can't be reached";

/// What you press that the PC does then or not at all, as Pause all or a
/// subscription's plan: nothing keeps it to send once the PC is back, so with
/// the PC out of reach it does nothing, and says so (loading.md, *Out of
/// reach*; A570), on the desktop and on the phone alike. A question stays, and
/// says it itself; anything else, the toast does.
final pcPressProvider = Provider<PcPress>(PcPress.new);

class PcPress {
  PcPress(this._ref);

  final Ref _ref;

  String get _unreached => pcUnreached(_ref.read(machineCalledProvider));

  /// Why what you press can't be done now; none while the PC is reached.
  String? get why => _ref.read(serverReachProvider).lost ? _unreached : null;

  /// Why what you pressed didn't go, by the [error] it failed with, for the
  /// question that asked it: a connection lost says so itself, whatever
  /// [serverReachProvider] says yet, which waits for a stream to fail twice.
  /// None for a failure of another kind while the PC is reached.
  String? whyFailed(Object error) => isUnreached(error) ? _unreached : why;

  /// Whether what you press can be done now; else the toast says why it
  /// can't.
  bool reaches() {
    final why = this.why;
    says(why);
    return why == null;
  }

  /// What you pressed, [doing], failed with [error]: it's reported, and where
  /// the PC can't be reached, the toast says so ([whyFailed]).
  void failed(Object error, StackTrace stack, String doing) {
    if (_ref.mounted) says(whyFailed(error));
    report(error, stack, doing);
  }

  /// Reports [error], what you pressed failed with, [doing], and says nothing
  /// of it: what asked it does.
  void report(Object error, StackTrace stack, String doing) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription(doing),
        ),
      );

  /// Says [why] what you pressed didn't go in the app's toast; nothing for
  /// none.
  void says(String? why) {
    if (why != null) _ref.read(menuToastProvider.notifier).show(why);
  }
}
