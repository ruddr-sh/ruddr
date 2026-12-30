import 'dart:math';

import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/machine.dart';
import '../model/pairing.dart' show AppPairing;
import 'machine_state.dart' show machineProvider;
import 'out_of_reach.dart' show serverReachProvider;
import 'pairing_state.dart' show appPairingProvider;
import 'window_frame.dart' show windowFrameProvider;

// The words of a Linux that's nearly out of file watchers (S972), where the app
// says it: the window's start line, and Home's foot on the phone.

/// What the foot says of [watchers].
String fileWatchersWords(AccountWatchers watchers) =>
    'Your Linux is nearly out of file watchers: '
    '${watchers.held} of ${watchers.most}';

/// Why that matters.
const fileWatchersWhy =
    'With none left, your agents and their checks fail as they start.';

/// The command that gives your account more than [watchers], from then on: 1,024,
/// or twice as many as it may have now. Of the files that set it, the last by its
/// name has the last word as the computer starts (sysctl.d(5)): this one's comes
/// after `99-sysctl.conf`, which is /etc/sysctl.conf there.
String moreFileWatchers(AccountWatchers watchers) {
  const settings = '/etc/sysctl.d/99-z-ruddr.conf';
  final most = max(1024, watchers.most * 2);
  return 'echo fs.inotify.max_user_instances=$most | sudo tee $settings '
      '&& sudo sysctl -p $settings';
}

/// The machine's file watchers while they're nearly gone, where Home's foot on
/// the phone says it: on a computer the window's start line does. What the phone
/// can't read now, out of reach or unpaired, it doesn't say.
final phoneFileWatchersProvider = Provider<AccountWatchers?>((ref) {
  if (ref.watch(windowFrameProvider) != null ||
      ref.watch(serverReachProvider.select((reach) => reach.lost)) ||
      ref.watch(appPairingProvider) == AppPairing.held) {
    return null;
  }
  return ref.watch(
    machineProvider.select((machine) => machine.value?.fileWatchers),
  );
});
