import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/count_label.dart';
import '../widgets/buttons.dart' show ButtonLook;
import '../widgets/glyph.dart';
import '../widgets/hold_button.dart';
import 'interrupted.dart';
import 'pause_all.dart';
import 'time.dart';

/// A line of what Pause all says: its [words], whether they say that the
/// agents are [paused], which takes the pause's mark before them, and what a
/// press on them [opens], with the tip that says it on the desktop; null
/// where a press does nothing.
typedef PauseAllLine = ({
  String words,
  bool paused,
  ({String tip, VoidCallback open})? opens,
});

/// What Pause all says where it stands, the status bar's end and Home's foot
/// on the phone alike, each drawing it its own way (A673): how many agents
/// are [interrupted], and the next try ([interruptedWords]), a press on which
/// opens its panel at them (S146; agents.md, *One place for all of them*);
/// and its own [line] ([pauseAllWords]), a press on which shows its sheet
/// again, its steps as it pauses, its agents coming back as it resumes
/// (return/p1 A), and once paused too, where the server stops each agent at
/// its step, as the sheet stays then (A489). Each null while there's nothing
/// to say.
typedef PauseAllSays = ({PauseAllLine? interrupted, PauseAllLine? line});

/// [PauseAllSays] now, read again as its words change with the time, what a
/// press opens by [pulls].
PauseAllSays usePauseAllSays(WidgetRef ref, PauseAllPulls pulls) {
  final all = ref.watch(pauseAllProvider);
  final interrupted = ref.watch(interruptedProvider);
  final stays = ref.watch(
    pauseAllToldProvider.select((told) => told.value != null),
  );
  final paused = all.step == PauseAllStep.paused;
  final pausedAt = all.pausedAt;
  final hours = Hours.of(ref.context);
  final now = useTime(
    ref.watch(clockProvider),
    (now) => paused && pausedAt != null
        ? stampLabelChanges(pausedAt, now)
        : interruptedWordsChange(interrupted, now),
  );
  final tip = switch (all.step) {
    PauseAllStep.pausing => 'Show what Pause all waits for',
    PauseAllStep.resuming => 'Show the agents that are resuming',
    PauseAllStep.paused when stays => 'Show the paused agents',
    _ => null,
  };
  return (
    interrupted: switch (interruptedWords(interrupted, now, hours)) {
      final words? => (
        words: words,
        paused: false,
        opens: (tip: 'Show the interrupted agents', open: pulls.interrupted),
      ),
      null => null,
    },
    line: switch (pauseAllWords(all, now, hours)) {
      final words? => (
        words: words,
        paused: paused,
        opens: tip == null ? null : (tip: tip, open: pulls.sheet),
      ),
      null => null,
    },
  );
}

/// Pause all's handbrake, or Resume all's: held for a second, by the same
/// words wherever it stands, on the desktop and on the phone (A673). One let
/// go early says how, "Hold to pause", or asks first where its server can.
/// Its place gives it its size, and whether it [counts] the agents it takes
/// after its words: all it pauses, members and resting ones too, and those of
/// them working, as "· 8 agents (3 working)" (L137), or those it holds.
class PauseHold extends ConsumerWidget {
  /// Pause all, which [onHeld] pulls and [onTap] asks first of; null on a
  /// server that waits for each turn's end ([PauseAllPulls.ask]).
  const PauseHold.pause({
    super.key,
    required this.onHeld,
    required this.onTap,
    this.small = false,
    this.large = false,
    this.counts = false,
  }) : resumes = false,
       tall = false;

  /// Resume all, once it has paused.
  const PauseHold.resume({
    super.key,
    required this.onHeld,
    this.small = false,
    this.tall = false,
    this.large = false,
    this.counts = false,
  }) : resumes = true,
       onTap = null;

  final bool resumes;
  final VoidCallback onHeld;
  final VoidCallback? onTap;

  /// Its size, as [HoldButton] has them.
  final bool small;
  final bool tall;
  final bool large;

  final bool counts;

  @override
  Widget build(BuildContext context, WidgetRef ref) => HoldButton(
    label: resumes ? 'Resume all' : 'Pause all',
    hint: resumes ? 'Hold to resume' : 'Hold to pause',
    tip: resumes
        ? 'Hold for a second to resume every agent'
        : 'Hold for a second to pause every agent',
    glyph: resumes ? null : Glyphs.pause,
    look: resumes ? ButtonLook.ink : ButtonLook.plain,
    detail: !counts
        ? null
        : resumes
        ? _held(ref)
        : _taken(ref),
    small: small,
    tall: tall,
    large: large,
    onHeld: onHeld,
    onTap: onTap,
  );

  static String _held(WidgetRef ref) =>
      '· ${countLabel(ref.watch(pauseAllProvider).held.length, 'agent')}';

  static String _taken(WidgetRef ref) {
    final takes = ref.watch(pauseTakesProvider);
    // One pausing counts out of work from its first pausing row, its turn
    // going on (S379).
    final working = takes.where((chat) => chat.atWork && !chat.pausing).length;
    return [
      '· ${countLabel(takes.length, 'agent')}',
      if (working > 0) '($working working)',
    ].join(' ');
  }
}
