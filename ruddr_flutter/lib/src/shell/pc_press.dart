import 'dart:async' show TimeoutException;

import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show Backend, backendProvider;
import '../backend/server_api.dart' show isUnreached;
import '../widgets/reported.dart';
import 'machine_state.dart' show machineCalledProvider;
import 'menu_toast.dart' show menuToastProvider;
import 'on_its_way.dart' show whyOf;
import 'out_of_reach.dart' show serverReachProvider;

/// That [pc], by the name the app gives it, can't be reached, wherever what
/// you press says so: a phone's Unpair, a question's yes ([PcPress.why]), or
/// the app's one toast.
String pcUnreached(String pc) => "$pc can't be reached";

/// What you press that the PC does then or not at all, as Pause all or a
/// subscription's plan: nothing keeps it to send once the PC is back, so with
/// the PC out of reach it does nothing, and says so (loading.md, *Out of
/// reach*; A570), on the desktop and on the phone alike. A question stays, and
/// says it itself; anything else, the toast does. One the server refuses says
/// so too, in the server's words, as a chat's menu does (A685): what you
/// pressed goes by [PcPress.goes], which has both.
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

  /// The words for [error], what you pressed failed with: the server's own
  /// for one it refused, or that it's older than the app or didn't answer in
  /// time ([whyOf]), else that the PC can't be reached ([whyFailed]).
  String? wordsOf(Object error) => _heardOf(error) ?? whyFailed(error);

  /// What a server that's there says of [error] ([whyOf]): none where it only
  /// didn't answer and the app knows by now that its PC is out of reach, which
  /// says more.
  String? _heardOf(Object error) =>
      error is TimeoutException && why != null ? null : whyOf(error);

  /// Gives [call], what you pressed, to the PC, [doing]: nothing with the PC
  /// out of reach, which the toast says ([reaches]), and one that fails says
  /// why there, under what it was pressed on, [of], none for a chat that's
  /// gone ([failed]). Whether the server took it: what the press changed here
  /// goes back where it didn't.
  Future<bool> goes(
    Future<void> Function(Backend backend) call,
    String doing, {
    required String? of,
  }) async {
    if (!reaches()) return false;
    try {
      await call(_ref.read(backendProvider));
      return true;
    } catch (error, stack) {
      failed(error, stack, doing, of: of);
      return false;
    }
  }

  /// Whether what you press can be done now; else the toast says why it
  /// can't.
  bool reaches() {
    final why = this.why;
    says(why);
    return why == null;
  }

  /// What you pressed, [doing], failed with [error]: it's reported, and the
  /// toast says why: the server's words under [of], what it was pressed on, as
  /// a chat's name or the button's own words, or alone with none; and that the
  /// PC can't be reached, alone.
  void failed(Object error, StackTrace stack, String doing, {String? of}) {
    saysWhy(error, of: of);
    reportError(error, stack, doing);
  }

  /// Says why in the toast, as [failed] does, of an [error] that's reported
  /// already.
  void saysWhy(Object error, {String? of}) {
    if (!_ref.mounted) return;
    final heard = _heardOf(error);
    says(heard ?? whyFailed(error), of: heard == null ? null : of);
  }

  /// Says [why] what you pressed didn't go in the app's toast, under [of] when
  /// given; nothing for none.
  void says(String? why, {String? of}) {
    if (why == null) return;
    final toast = _ref.read(menuToastProvider.notifier);
    of == null ? toast.show(why) : toast.show(of, line: why);
  }
}
