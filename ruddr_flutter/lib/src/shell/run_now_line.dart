import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/background_opened.dart';
import '../model/chat.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/glyph.dart';
import '../widgets/line_box.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import 'chat_draws.dart';
import 'in_background.dart' show UsedAndTime, usedAndTimeLabel;
import 'live_line.dart' show Elapsed, LiveWords;
import 'thread_state.dart';
import 'time.dart';

/// How what an agent ran beside its turn ended, [end], as one line says it at
/// [now]: `Done at 15:01`, `Failed at 15:01 · why`, `Stopped at 15:01` or `Cut by
/// a restart at 15:01`; without when, where that isn't told.
String runEndLabel(RunEnd end, DateTime now, Hours hours) {
  final what = runEndingLabel(end);
  return [
    end.at == null ? what : whenLabelOf(what, end.at!, now, hours),
    ?end.why,
  ].join(' · ');
}

/// How [end] ended it, in a word or two.
String runEndingLabel(RunEnd end) => switch (end.how) {
  RunEnding.done => 'Done',
  RunEnding.failed => 'Failed',
  RunEnding.stopped => 'Stopped',
  RunEnding.restart => 'Cut by a restart',
  RunEnding.ended => 'Ended',
};

/// What stands for what a subagent was asked, its agent, [named] so, keeping it
/// encrypted.
String encryptedLabel(String named) =>
    '$named encrypts what it asks a subagent';

/// What stands for a subagent's run that can't be read, [record], its chat's
/// agent [named] so; null for one that can.
String? runUnreadLabel(RunRecord record, {required String named}) =>
    switch (record) {
      RunRecord.unread => "Ruddr can't read a $named subagent's run yet",
      RunRecord.gone => "Its run isn't kept any more",
      RunRecord.live || RunRecord.atItsEnd => null,
    };

/// The last line of a subagent's run, [run] of [chat]'s, as the live line is of a
/// chat's (A766; design page 150's `#open-sub` and `#open-done`): what it's at,
/// with its tokens and its time, which count on; and once it ended, how, with
/// both as they stood, in red where it failed. Over it, what stands for a run
/// that can't be read. A click on it opens the run of steps folded into it, as on
/// a chat's.
class RunNowLine extends HookConsumerWidget {
  const RunNowLine({
    super.key,
    required this.chat,
    required this.run,
    this.leaving = false,
    this.onTap,
  });

  final ChatId chat;
  final String run;

  /// Whether it folds away, saying what it said.
  final bool leaving;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final told = useAsItStood(
      ref.watch(viewedThread(chat, run).select((thread) => thread.run)),
      leaving: leaving,
    );
    final of = useDrawn(
      ref,
      drawnOf(chat, (chat) => (kind: chat.kind, folder: chat.folder)),
    );
    if (told == null || of == null) return const SizedBox.shrink();
    final SubagentRun(:subagent, :at, :end, :took) = told;
    final unread = runUnreadLabel(
      told.record,
      named: ref.watch(agentProvider(of.kind)).name,
    );
    final style = TextStyle(
      fontSize: FontSizes.s,
      color: end?.how == RunEnding.failed ? palette.negative : palette.ink2,
    );
    final line = LineBox(
      fontSize: FontSizes.s,
      child: Row(
        children: [
          SizedBox(
            width: 16,
            child: Center(
              child: Glyph(Glyphs.team, size: 14, color: palette.ink4),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: end == null
                ? LiveWords.of(
                    at.step,
                    chat: chat,
                    folder: of.folder,
                    style: style,
                  )
                : _Ended(end: end, style: style),
          ),
          const SizedBox(width: 12),
          if (end == null)
            UsedAndTime(tokens: at.tokens, since: subagent.since)
          else
            Text(
              usedAndTimeLabel(at.tokens, took == null ? null : tookOf(took)),
              maxLines: 1,
              style: Elapsed.styleOf(context),
            ),
        ],
      ),
    );
    final tap = onTap;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (unread != null)
          Padding(
            padding: EdgeInsets.only(bottom: Sizes.of(context).threadGap),
            child: Text(
              unread,
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
            ),
          ),
        if (tap == null)
          line
        else
          TouchTarget(
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: tap,
                child: line,
              ),
            ),
          ),
      ],
    );
  }
}

/// How long what ended [took], as it counted while it ran: `15 s`, `2:10`.
String tookOf(Duration took) {
  final start = DateTime.fromMillisecondsSinceEpoch(0);
  return elapsedLabel(start, start.add(took));
}

/// How a run ended ([runEndLabel]), cut short where it has too little room, whole
/// in its tip.
class _Ended extends HookConsumerWidget {
  const _Ended({required this.end, required this.style});

  final RunEnd end;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = useTime(
      ref.watch(clockProvider),
      (now) => end.at == null ? null : stampLabelChanges(end.at!, now),
    );
    final said = runEndLabel(end, now, Hours.of(context));
    final words = LiveWords.said(said, style: style);
    return end.why == null
        ? words
        : Tip(
            tip: said,
            onPhone: true,
            excludeFromSemantics: true,
            child: words,
          );
  }
}
