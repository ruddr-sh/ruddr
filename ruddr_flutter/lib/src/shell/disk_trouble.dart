import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/disk_words.dart';

import '../model/machine.dart';
import '../model/pairing.dart' show AppPairing;
import '../model/thread.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import 'machine_state.dart' show machineProvider;
import 'out_of_reach.dart';
import 'pairing_state.dart' show appPairingProvider;
import 'time.dart';
import 'window_frame.dart' show windowFrameProvider;

// The words of a disk that takes no writes, is full or soon is (A536;
// loading.md, *A disk that takes no writes*), where the app says it. What
// leads each, and why a send came back, are the server's own
// (disk_words.dart).

/// What's wrong with the disk, where the phone's own screens say it: Home's
/// foot, and, while nothing is kept, the head of every screen over it
/// ([DiskLine]). On a desktop the window's start line says it, as it does a
/// server out of reach ([phoneUnreachedProvider]). What the phone can't
/// read now, out of reach or unpaired, it doesn't say.
final phoneDiskTroubleProvider = Provider<DiskTrouble?>((ref) {
  if (ref.watch(windowFrameProvider) != null ||
      ref.watch(serverReachProvider.select((reach) => reach.lost)) ||
      ref.watch(appPairingProvider) == AppPairing.held) {
    return null;
  }
  return ref.watch(
    machineProvider.select((machine) => machine.value?.diskTrouble),
  );
});

/// What's wrong with the disk, as the foot leads with it: "Your PC's disk
/// takes no writes", "Your PC's disk is full", or "C: has 9 GB left".
String diskTroubleWords(DiskTrouble trouble) =>
    diskHeading(trouble.kind, drive: trouble.drive, left: trouble.left);

/// What the foot says after [diskTroubleWords] at [now]: since when and
/// what it means for what you send, or, nearly full, what comes once it's
/// full.
String diskTroubleDetail(DiskTrouble trouble, DateTime now, Hours hours) {
  final means = switch (trouble.kind) {
    DiskTroubleKind.refuses => 'nothing you send is kept',
    DiskTroubleKind.full => 'Ruddr continues once it has room',
    DiskTroubleKind.low when trouble.growsHere =>
      "WSL's disk grows on it, and your agents stop once it's full",
    DiskTroubleKind.low => "your agents stop once it's full",
  };
  return switch (trouble.since) {
    final since? when trouble.keepsNothing =>
      'since ${sinceTimeLabel(since, now, hours)} · $means',
    _ => means,
  };
}

/// When [diskTroubleDetail] of [trouble] next changes after [now], as the
/// day it began on goes by; null once it doesn't.
DateTime? diskTroubleChanges(DiskTrouble trouble, DateTime now) =>
    switch (trouble.since) {
      final since? when trouble.keepsNothing => sinceTimeLabelChanges(
        since,
        now,
      ),
      _ => null,
    };

/// What an outage's line says in its chat at [now]: from when to when the
/// disk took no writes, by the hours alone within one day; or, while it
/// lasts, the server's own words of what it cost.
String diskOutageLabel(DiskOutage outage, DateTime now, Hours hours) {
  const took = "Your PC's disk took no writes";
  final DiskOutage(:since, :until, :words) = outage;
  if (since == null || until == null) return words ?? took;
  final (from, to) = sameDay(since, until)
      ? (hourLabel(since, hours), hourLabel(until, hours))
      : (sinceTimeLabel(since, now, hours), sinceTimeLabel(until, now, hours));
  return '$took from $from to $to';
}

/// What the head of a phone's screen says under its title while the disk
/// keeps nothing (design page 128's `.hd.out em`): what's wrong, then since
/// when, with nothing to tap, as the server looks again by itself. Once it
/// keeps again, it says what it said last, as it fades out.
class DiskLine extends HookConsumerWidget {
  const DiskLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final now = ref.watch(phoneDiskTroubleProvider);
    final last = useRef(now);
    if (now?.keepsNothing ?? false) last.value = now;
    final trouble = last.value;
    final time = useTime(
      ref.watch(clockProvider),
      (now) => trouble == null ? null : diskTroubleChanges(trouble, now),
    );
    if (trouble == null) return const SizedBox.shrink();
    return PhoneHeadWords(
      words: diskTroubleWords(trouble),
      detail: switch (trouble.since) {
        final since? => 'since ${sinceTimeLabel(since, time, hours)}',
        null => null,
      },
    );
  }
}

/// What stands under an agent's words that the server holds in memory
/// alone, while the disk can't keep them (design page 128's `.mem`).
class FromMemoryLine extends StatelessWidget {
  const FromMemoryLine({super.key});

  static const words = "Shown from memory: the disk couldn't keep it";

  @override
  Widget build(BuildContext context) {
    final ink = Palette.of(context).ink3;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 5, 2, 0),
      child: Row(
        spacing: 6,
        children: [
          Glyph(Glyphs.disk, size: 13, color: ink),
          Expanded(
            child: Text(
              words,
              style: TextStyle(
                fontSize: FontSizes.xs,
                height: 1.35,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
