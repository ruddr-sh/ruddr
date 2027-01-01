import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/background_opened.dart' show CallRun, SubagentsNow;
import '../model/background_run.dart';
import '../model/chat.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/control.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/still_list.dart';
import '../widgets/tip.dart';
import '../widgets/under_sheet.dart';
import '../widgets/wheel_glide.dart' show GlideScrollView;
import '../widgets/whole_line.dart';
import '../widgets/whole_pixels.dart' show PixelBorder;
import 'chat_draws.dart';
import 'command_run.dart';
import 'context_donut.dart' show usedTokensLabel;
import 'decisions_state.dart';
import 'live_line.dart' show Elapsed, LiveWords;
import 'message_text.dart' show MessageLine;
import 'on_its_way.dart' show ViewReading, useOnItsWay;
import 'team.dart' show sinceWhen;
import 'time.dart';
import 'trail.dart';

// What runs under a chat's agent beside its turn (A765; design page 150): its
// subagents and the commands it left running, as lines at its thread's foot
// ([BackgroundLines]), and all of them in a list a click on those opens, in the
// side panel on the desktop ([BackgroundShows]) and in a sheet from the foot on
// the phone ([BackgroundSheet]), which draw the same rows.

/// How many commands run under an agent.
String commandsRunningLabel(int count) =>
    count == 1 ? '1 command running' : '$count commands running';

/// How many subagents of an agent work.
String subagentsAtWorkLabel(int count) =>
    count == 1 ? '1 subagent at work' : '$count subagents at work';

/// How many subagents have no line of their own at a chat's foot.
String moreSubagentsLabel(int count) =>
    count == 1 ? '1 more subagent' : '$count more subagents';

/// What the step that [started] a subagent says in its call's place: how many
/// work, as the lines under it say what each does (chat.md, *What runs under its
/// agent*, 2). Null, for the call's own words, where one alone does and none of
/// [lines], those that stand under the step, is its; and for any other step.
String? startedLabel(
  StartedSubagent? started, {
  Set<String> lines = const {},
}) => switch (started) {
  (:final id, :final atWork) when atWork > 1 || lines.contains(id) =>
    subagentsAtWorkLabel(atWork),
  _ => null,
};

/// What an agent left running, [left], in the words its row in Chats, its step
/// in its team and its thread's foot share (held/p1 A): one by its own, more by
/// their count, its subagents first.
String leftRunningWords(LeftRunning left) =>
    left.words ??
    [
      if (left.subagents > 0) subagentsAtWorkLabel(left.subagents),
      if (left.commands > 0) commandsRunningLabel(left.commands),
    ].join(' · ');

/// What follows the words of one command left running alone: since when it
/// runs, [since], at [now]; nothing where that isn't known.
String leftSinceLabel(DateTime? since, DateTime? now, Hours hours) =>
    switch ((since, now)) {
      (final since?, final now?) => ' · since ${sinceWhen(since, now, hours)}',
      _ => '',
    };

/// Where chat [ChatId]'s subagents are now, and how the newest that ended did,
/// while a view that shows them stands: none while the server has told none.
final subagentsNowProvider = StreamProvider.autoDispose
    .family<SubagentsNow, ChatId>((ref, chat) {
      final ended = ref.watch(subagentsEndedProvider(chat).notifier);
      return ref.watch(backendProvider).watchSubagents(chat).map((now) {
        ended._told(now.ended);
        return now;
      });
    }, retry: (_, _) => null);

/// How each subagent's run of chat [ChatId]'s ended, by the call that started it,
/// as [subagentsNowProvider] was told it: kept while the window is, as the server
/// tells the newest alone, and the call isn't told again (A766).
final subagentsEndedProvider =
    NotifierProvider.family<SubagentsEnded, Map<String, CallRun>, ChatId>(
      SubagentsEnded.new,
    );

class SubagentsEnded extends Notifier<Map<String, CallRun>> {
  SubagentsEnded(this.chat);

  final ChatId chat;

  @override
  Map<String, CallRun> build() => const {};

  void _told(Map<String, CallRun> ended) {
    if (ended.entries.any((each) => state[each.key] != each.value)) {
      state = Map.unmodifiable({...state, ...ended});
    }
  }
}

/// How the run ended that call [callId] of [chat]'s started, watched for while it
/// hasn't; null until it has.
CallRun? endedRunOf(WidgetRef ref, ChatId chat, String callId) {
  final ended = ref.watch(
    subagentsEndedProvider(chat).select((ended) => ended[callId]),
  );
  // Open while the line stands, for its end to come.
  if (ended == null) ref.watch(subagentsNowProvider(chat).select((_) => null));
  return ended;
}

/// Where [subagent] of [chat]'s is now, as [subagentsNowProvider] has it.
SubagentAt? _whereNow(WidgetRef ref, ChatId chat, Subagent subagent) =>
    ref.watch(
      subagentsNowProvider(chat).select((now) => now.value?.at[subagent.id]),
    );

/// How many [tokens] a subagent used, and its [time], as its line says them:
/// `36.6k · 15 s`, and one alone where its agent doesn't tell the other.
String usedAndTimeLabel(int? tokens, String? time) =>
    [if (tokens != null) usedTokensLabel(tokens), ?time].join(' · ');

/// How many [tokens] a subagent used so far and how long it has run [since],
/// which counts on alone ([usedAndTimeLabel]).
class UsedAndTime extends StatelessWidget {
  const UsedAndTime({super.key, required this.tokens, required this.since});

  final int? tokens;
  final DateTime? since;

  @override
  Widget build(BuildContext context) => switch (since) {
    final since? => StillUnderSheet(
      child: Elapsed(since, says: (time) => usedAndTimeLabel(tokens, time)),
    ),
    null => Text(
      usedAndTimeLabel(tokens, null),
      maxLines: 1,
      style: Elapsed.styleOf(context),
    ),
  };
}

/// What a place at a chat's foot shows ([FootPlaces]).
sealed class PlaceShows {
  const PlaceShows();
}

/// What the agent does now.
final class ShowsStep extends PlaceShows {
  const ShowsStep();
}

/// A subagent's line.
final class ShowsSubagent extends PlaceShows {
  const ShowsSubagent(this.subagent);

  final Subagent subagent;
}

/// How many subagents have no line of their own.
final class ShowsMore extends PlaceShows {
  const ShowsMore(this.count);

  final int count;
}

/// What the agent left running, in one line.
final class ShowsLeft extends PlaceShows {
  const ShowsLeft(this.left);

  final LeftRunning left;
}

/// Nothing, as what it was for ended.
final class ShowsNothing extends PlaceShows {
  const ShowsNothing();
}

/// The places at a chat's foot, and what each shows: the step's, null while it
/// has none; a subagent's each, by a key of its own; how many more there are,
/// and the commands', null for none.
typedef FootShows = ({
  PlaceShows? step,
  List<(String, PlaceShows)> subagents,
  PlaceShows? more,
  PlaceShows? commands,
});

extension SubagentsShown on FootShows {
  /// The subagents that have a line there, by their ids, whichever place it's in.
  Set<String> get lines => {
    for (final place in [
      step,
      for (final (_, shows) in subagents) shows,
      more,
      commands,
    ])
      if (place case ShowsSubagent(:final subagent)) subagent.id,
  };
}

/// Which lines stand at a chat's foot for what its agent does now and what runs
/// beside its turn (design page 150, `#rest` and `#work`): the step's; one for
/// each subagent, the oldest four, and one for how many more; and one for the
/// commands it left running.
///
/// Each has a place there. While you read further up the places stay, so that
/// nothing you read moves, and what each says is what runs now (A185; chat.md,
/// *Its next step*, 7):
///
/// - **A place holds one thing while that's still there,** whether the place was
///   made for it or it took it from what ended. The step's own alone is the
///   step's again as a turn starts.
/// - **What has no place takes the free ones, from the top:** a turn that
///   started, then the subagents, the oldest first, then the commands.
/// - **The last free one is for all that still waits,** which it says in one
///   line, one alone by its own; what comes later joins it. Where how many more
///   subagents there are stands, that counts them instead, and its place is free
///   once it counts none.
/// - **With no place left, what's new waits for you at the foot,** where each has
///   a line of its own, one that stood in another's place going there from it.
class FootPlaces {
  /// How many subagents have a line of their own.
  static const most = 4;

  // The places that no subagent names, and what they were made for.
  static const _step = '#step';
  static const _more = '#more';
  static const _commands = '#commands';

  /// What the last free place holds: all that has no other.
  static const _rest = '#rest';

  BackgroundRuns _kept = BackgroundRuns.none;

  /// The subagents' places, by their keys, from the top.
  List<String> _keys = const [];

  /// What each place holds: a subagent, by its id, or one of those above.
  Map<String, String> _holds = {};

  /// Which subagent's line each subagents' place draws, by its id, and which
  /// one alone the place for all that waits does.
  Map<String, String> _drawn = {};
  String? _alone;

  /// What they show, with [step] and the runs [kept] as they stood at the foot,
  /// where they're what is: [steps], whether the agent does something now, and
  /// [all] that runs beside its turn, but the command [polled], where a line
  /// says the step that names it.
  FootShows showing({
    required bool step,
    required BackgroundRuns kept,
    required bool steps,
    required BackgroundRuns all,
    required String? polled,
  }) {
    if (kept != _kept) _placeKept(kept);
    final comes = steps && !step;
    final stepEnded = step && !steps;
    var running = all;
    var filled = _filled(all, comes: comes, stepEnded: stepEnded);
    if (polled != null && (step ? steps : filled.holds.containsValue(_step))) {
      running = all.without(polled);
      filled = _filled(running, comes: comes, stepEnded: stepEnded);
    }
    final (:holds, :waits) = filled;

    PlaceShows at(String place) => switch (holds[place]) {
      null => const ShowsNothing(),
      _step => const ShowsStep(),
      _commands => ShowsLeft(
        BackgroundRuns(running.commands.toList()).inOneLine!,
      ),
      _more => switch (waits.subagents.length) {
        0 => const ShowsNothing(),
        final more => ShowsMore(more),
      },
      _rest => switch (waits.all) {
        [final Subagent only] => ShowsSubagent(only),
        _ => ShowsLeft(waits.inOneLine!),
      },
      final id => ShowsSubagent(running.named(id)! as Subagent),
    };

    final shows = (
      step: !step
          ? null
          : switch (at(_step)) {
              // Its own, which says nothing once its turn is over (A185).
              ShowsNothing() => const ShowsStep(),
              final taken => taken,
            },
      subagents: [for (final key in _keys) (key, at(key))],
      more: kept.subagents.length > most ? at(_more) : null,
      commands: kept.commands.isNotEmpty ? at(_commands) : null,
    );
    _holds = holds;
    _drawn = {
      for (final (key, shows) in shows.subagents)
        if (shows case ShowsSubagent(:final subagent)) key: subagent.id,
    };
    _alone = switch (waits.all) {
      [Subagent(:final id)] when holds.containsValue(_rest) => id,
      _ => null,
    };
    return shows;
  }

  /// What each place holds as [running] runs, and what of it waits with none of
  /// its own: what the count or the last free place says, or nothing does. The
  /// agent's step [comes] for a place while it has none of its own, which is as
  /// free as another once its turn ended, [stepEnded].
  ({Map<String, String> holds, BackgroundRuns waits}) _filled(
    BackgroundRuns running, {
    required bool comes,
    required bool stepEnded,
  }) {
    final places = [
      if (stepEnded) _step,
      ..._keys,
      if (_kept.subagents.length > most) _more,
      if (_kept.commands.isNotEmpty) _commands,
    ];
    final holds = <String, String>{};
    for (final place in places) {
      final held = _holds[place];
      final lives = switch (held) {
        null => false,
        _step => comes,
        _commands => running.commands.isNotEmpty,
        // Known once the rest is placed.
        _more || _rest => true,
        _ => running.named(held) != null,
      };
      if (lives) holds[place] = held!;
    }

    final placed = holds.values.toSet();
    final forAll = holds.entries
        .where((each) => each.value == _more || each.value == _rest)
        .firstOrNull;
    // The one whose line the place for all draws alone goes on there.
    final stays = forAll?.value == _rest ? _alone : null;
    final waits = [
      if (comes && !placed.contains(_step)) _step,
      for (final each in running.subagents)
        if (!placed.contains(each.id) && each.id != stays) each.id,
      if (running.commands.isNotEmpty && !placed.contains(_commands)) _commands,
      if (stays != null && running.named(stays) != null) stays,
    ];
    final free = [
      for (final place in places)
        if (!holds.containsKey(place)) place,
    ];
    for (final place in free) {
      final next = waits.firstOrNull;
      if (next == null) break;
      if (next != _step) {
        if (forAll?.value == _rest && waits.length == 1) break;
        if (forAll == null && place == free.last) {
          holds[place] = _rest;
          break;
        }
      }
      holds[place] = next;
      waits.removeAt(0);
    }
    // The place for all has nothing to say: it's as free as another.
    if (forAll case MapEntry(key: final place, :final value)) {
      final says = value == _more
          ? waits.any((each) => each != _step && each != _commands)
          : waits.any((each) => each != _step);
      if (!says) {
        switch (waits.firstOrNull) {
          case null when value == _rest:
            holds.remove(place);
          case null:
            break;
          case _step:
            holds[place] = _step;
            waits.removeAt(0);
          case _:
            holds[place] = _rest;
        }
      }
    }
    return (
      holds: holds,
      waits: BackgroundRuns([
        for (final each in running.subagents)
          if (waits.contains(each.id)) each,
        if (waits.contains(_commands)) ...running.commands,
      ]),
    );
  }

  /// Places what stands at the foot, [kept], anew, each subagent where its line
  /// stood.
  void _placeKept(BackgroundRuns kept) {
    final keys = <String>[];
    final drawn = <String, String>{};
    for (final each in kept.subagents.take(most)) {
      var key = _keys.where((key) => _drawn[key] == each.id).firstOrNull;
      if (key == null) {
        key = each.id;
        // One of its name stands there still, which another took.
        while (_keys.contains(key) || keys.contains(key)) {
          key = '$key again';
        }
      }
      keys.add(key!);
      drawn[key] = each.id;
    }
    _kept = kept;
    _keys = keys;
    _drawn = drawn;
    _holds = {
      ...drawn,
      if (kept.subagents.length > most) _more: _more,
      if (kept.commands.isNotEmpty) _commands: _commands,
    };
  }
}

/// The lines at [chat]'s foot of what its agent runs beside its turn, as
/// [shows] has them ([FootPlaces]). They are the thread's last lines, what the
/// agent does now, [now], coming in over them as its turn starts ([under]). The
/// commands keep one place, at rest and at work, the last line, at the foot's
/// start, with no face, as a face means that a turn runs; the subagents stand in
/// under the step, whose they are, while there's one (held/p1 A, held/p2 A).
///
/// Each comes and goes as what it's for does: it opens in at its place, and
/// folds away (motion.md). A click on a subagent's opens its run (A766), and on
/// another the list of them all, where its server lists them ([opens];
/// [BackgroundRuns.listed]).
class BackgroundLines extends ConsumerWidget {
  const BackgroundLines({
    super.key,
    required this.chat,
    required this.shows,
    required this.folder,
    required this.opens,
    required this.under,
    required this.now,
  });

  final ChatId chat;
  final FootShows shows;

  /// The folder its agent works in, which a file's place is told from.
  final String? folder;
  final bool opens;
  final bool under;

  /// What its agent does now, in the place of what ended while you read further
  /// up ([ShowsStep]).
  final Widget now;

  /// How far in the subagents stand under the agent's step, where its words
  /// start, and how far under it they all do.
  static const _in = 24.0;
  static const _over = 3.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (step: _, :subagents, :more, :commands) = shows;
    final Motion(:medium) = Motion.of(context);
    Widget line(PlaceShows shows) => switch (shows) {
      ShowsStep() => _Place(child: now),
      ShowsNothing() => const _Place(child: null),
      ShowsMore(:final count) => _Line(
        on: _listShows(ref, chat),
        onTap: opens ? _opens(ref, chat) : null,
        child: Text(moreSubagentsLabel(count)),
      ),
      ShowsSubagent() || ShowsLeft() => RunLine(
        chat: chat,
        shows: shows,
        folder: folder,
        opens: opens,
      ),
    };
    // The subagents' lines are the step's, and stand in under it.
    Widget stepsOwn(Key key, PlaceShows shows) => AnimatedPadding(
      key: key,
      duration: medium,
      curve: Motion.curve,
      padding: EdgeInsets.only(left: under ? _in : 0),
      child: line(shows),
    );
    final any = subagents.isNotEmpty || commands != null;
    return AnimatedPadding(
      duration: medium,
      curve: Motion.curve,
      padding: EdgeInsets.only(top: under && any ? _over : 0),
      child: GlideColumn(
        children: [
          for (final (key, shows) in subagents) stepsOwn(ValueKey(key), shows),
          if (more != null) stepsOwn(const ValueKey(#more), more),
          if (commands != null)
            KeyedSubtree(key: const ValueKey(#commands), child: line(commands)),
        ],
      ),
    );
  }
}

/// The line of what runs under [chat]'s agent that a place at its foot [shows]:
/// a subagent's, or what it left running, in one line; nothing for any other.
class RunLine extends ConsumerWidget {
  const RunLine({
    super.key,
    required this.chat,
    required this.shows,
    required this.folder,
    required this.opens,
  });

  final ChatId chat;
  final PlaceShows shows;

  /// The folder its agent works in, which a file's place is told from.
  final String? folder;
  final bool opens;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (shows) {
    ShowsSubagent(:final subagent) => _SubagentLine(
      key: ValueKey(subagent.id),
      chat: chat,
      subagent: subagent,
      on: _runShows(ref, chat, subagent.id),
      onTap: opens ? _opensRun(ref, chat, subagent.id) : null,
    ),
    ShowsLeft(:final left) => LeftLine(
      chat: chat,
      left: left,
      folder: folder,
      opens: opens,
    ),
    ShowsStep() || ShowsMore() || ShowsNothing() => const SizedBox.shrink(),
  };
}

/// Opens the list of what runs under [chat]'s agent, on the [command] of that id,
/// unfolded, where its line names one alone (A810), or closes it.
VoidCallback _opens(WidgetRef ref, ChatId chat, {String? command}) =>
    () => ref
        .read(sidePanelProvider.notifier)
        .backgroundDoor(chat, command: command);

/// Whether that list shows.
bool _listShows(WidgetRef ref, ChatId chat) => ref.watch(
  sidePanelProvider.select((panel) => panel.backgroundShown == chat),
);

/// Opens the run of [chat]'s subagent [id], or closes it, as the list's line does
/// the list (A766).
VoidCallback _opensRun(WidgetRef ref, ChatId chat, String id) => () {
  final panel = ref.read(sidePanelProvider);
  final opened = ref.read(sidePanelProvider.notifier);
  _shows(panel, chat, id) ? opened.close() : opened.openRun(chat, id);
};

/// Whether that run shows.
bool _runShows(WidgetRef ref, ChatId chat, String id) =>
    ref.watch(sidePanelProvider.select((panel) => _shows(panel, chat, id)));

bool _shows(SidePanel panel, ChatId chat, String id) =>
    panel.runShown == (PlaceKind.subagent, (chat: chat, id: id));

/// The place of a line whose run ended while you read further up, at its
/// height until you're back at the foot, which [child] takes, if anything.
class _Place extends StatelessWidget {
  const _Place({required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _Line.tallOf(context),
    child: child == null ? null : Center(child: child),
  );
}

/// A line at a chat's foot for what runs under its agent (page 150's `.uln`):
/// [glyph], [child], and at its end [time]. What it says whole is its [tip], as
/// it's cut short where the line has too little room. Its ground rises under the
/// pointer and the keyboard, past its sides, and stands while what it opens
/// shows, [on].
class _Line extends StatelessWidget {
  const _Line({
    this.glyph,
    this.tip,
    this.on = false,
    required this.onTap,
    required this.child,
    this.time,
  });

  final GlyphData? glyph;
  final String? tip;
  final bool on;
  final VoidCallback? onTap;
  final Widget child;
  final Widget? time;

  /// How tall it is, on the desktop and for a thumb.
  static double tallOf(BuildContext context) => TextSize.box(
    context,
    FormFactor.of(context) == FormFactor.phone ? 30 : 24,
  );

  /// How far its ground reaches past its sides.
  static const _past = 6.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final glyph = this.glyph;
    final time = this.time;
    final line = Control(
      says: ControlSays.words,
      opaque: true,
      on: on,
      onTap: onTap,
      builder: (context, look, face) => DefaultTextStyle.merge(
        style: TextStyle(
          fontSize: FontSizes.s,
          color: Color.lerp(palette.ink3, palette.ink2, look.lit),
        ),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -_past,
              right: -_past,
              top: 0,
              bottom: 0,
              child: DecoratedBox(
                decoration: ControlDecoration(
                  color: palette.hover.withValues(
                    alpha: palette.hover.a * look.lit,
                  ),
                ),
              ),
            ),
            face!,
          ],
        ),
      ),
      child: SizedBox(
        height: tallOf(context),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              child: glyph == null
                  ? null
                  : Center(child: Glyph(glyph, size: 14, color: palette.ink4)),
            ),
            const SizedBox(width: 8),
            Expanded(child: child),
            if (time != null) ...[const SizedBox(width: 12), time],
          ],
        ),
      ),
    );
    return switch (tip) {
      final tip? => Tip(tip: tip, excludeFromSemantics: true, child: line),
      null => line,
    };
  }
}

/// [subagent]'s line at [chat]'s foot: its kind, its task, and its tokens and
/// its time at the line's end, which stay whole as its task is cut short.
class _SubagentLine extends ConsumerWidget {
  const _SubagentLine({
    super.key,
    required this.chat,
    required this.subagent,
    required this.on,
    required this.onTap,
  });

  final ChatId chat;
  final Subagent subagent;

  /// Whether its run shows, opened.
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final Subagent(:type, :words) = subagent;
    return _Line(
      glyph: Glyphs.team,
      tip: words,
      on: on,
      onTap: onTap,
      time: UsedAndTime(
        tokens: _whereNow(ref, chat, subagent)?.tokens,
        since: subagent.since,
      ),
      child: LayoutBuilder(
        builder: (context, room) => Row(
          children: [
            if (type != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: room.maxWidth),
                child: Text(
                  type,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: palette.ink2,
                  ),
                ),
              ),
            if (words != null || type == null)
              Flexible(
                child: Padding(
                  padding: EdgeInsets.only(left: type == null ? 0 : 8),
                  child: LiveWords.written(
                    words ?? subagentsAtWorkLabel(1),
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink2,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The line at [chat]'s foot of what its agent left running, [left], the
/// commands under its subagents' lines: one by its own words, code or not as its
/// call's adapter marks them (S426), and since when it runs; more by how many
/// they are. A click opens the list of them, where it [opens].
class LeftLine extends HookConsumerWidget {
  const LeftLine({
    super.key,
    required this.chat,
    required this.left,
    required this.folder,
    required this.opens,
  });

  final ChatId chat;
  final LeftRunning left;

  /// The folder its agent works in, which a file's place is told from.
  final String? folder;
  final bool opens;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final (:commands, subagents: _, :command, :words, :code, :since) = left;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => since == null ? null : stampLabelChanges(since, now),
    );
    return _Line(
      glyph: commands == 0 ? Glyphs.team : Glyphs.terminal,
      tip: words,
      on: _listShows(ref, chat),
      onTap: opens ? _opens(ref, chat, command: command) : null,
      child: switch (words) {
        // A subagent's task is words.
        final words? => LiveWords.called(
          words,
          code: commands == 0 ? false : code,
          folder: folder,
          after: leftSinceLabel(since, now, hours),
        ),
        null => WholeLine(child: Text(leftRunningWords(left))),
      },
    );
  }
}

/// What the list a click opens holds: a chat's subagents and its commands, the
/// oldest first; those of the commands that [ended] unfolded, which stay; those that
/// stand [unfolded], by their ids, the last at the end; and the one of them the list
/// comes for now ([BackgroundHeld.brings]), told once.
typedef _Listed = ({
  List<Subagent> subagents,
  List<BackgroundCommand> commands,
  Set<String> ended,
  List<String> unfolded,
  String? brings,
});

/// What [chat]'s agent runs beside its turn, for the list a click opens, as
/// [owner]'s panel or the phone's sheet over it holds it: null until the window
/// has the chat. One command alone comes unfolded, as the foot that opened the
/// list names it (A810), and one that ends unfolded stays until you leave the list.
/// The panel lets the list go with the last of it ([SidePanels.dropBackground]),
/// which then leaves as it stood.
_Listed? _useListed(WidgetRef ref, ChatId chat, Object? owner) {
  final context = useContext();
  final told = ref.watch(drawnOf(chat, (chat) => (runs: chat.background)));
  final held = ref.watch(
    sidePanelsProvider.select((panels) => panels[owner]?.background),
  );
  final last = useRef<_Listed?>(null);
  final ended = useRef(<String>{});
  final _Listed? listed;
  if (told == null) {
    listed = null;
  } else {
    final running = told.runs?.commands.toList() ?? const [];
    final unfolded = held?.of != chat
        // It leaves, as it stood.
        ? last.value?.unfolded ?? const <String>[]
        : held!.unfolded ?? [if (running.length == 1) running.single.id];
    // One ends as it says so itself, or as the chat's list lets it go, whichever
    // comes first.
    for (final id in unfolded) {
      final run = commandRunProvider((chat: chat, id: id));
      if (ref.watch(run.select((read) => read.value?.end != null)) ||
          !running.any((each) => each.id == id)) {
        ended.value.add(id);
      }
    }
    listed = last.value = (
      subagents: told.runs?.subagents.toList() ?? const [],
      commands: _commandsNow(
        running,
        last: last.value?.commands ?? const [],
        ended: ended.value,
      ),
      ended: {...ended.value},
      unfolded: unfolded,
      brings: held?.of != chat
          ? null
          : held!.brings ??
                (held.unfolded == null ? unfolded.firstOrNull : null),
    );
  }
  final none =
      listed != null && listed.subagents.isEmpty && listed.commands.isEmpty;
  final settles =
      listed != null &&
      held?.of == chat &&
      (held?.unfolded == null || held?.brings != null);
  useEffect(() {
    if (!none && !settles) return null;
    // After the frame that read it, as a panel can't change while the window
    // builds.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      final panels = ref.read(sidePanelsProvider.notifier);
      none
          ? panels.dropBackground(owner, chat)
          : panels.settleCommands(owner, chat, last.value!.unfolded);
    });
    return null;
  }, [none, settles]);
  return useAsItStood(listed, leaving: none);
}

/// The commands [running] now, with those of the [last] listed that [ended] and run
/// no more, each after the one it stood after.
List<BackgroundCommand> _commandsNow(
  List<BackgroundCommand> running, {
  required List<BackgroundCommand> last,
  required Set<String> ended,
}) {
  final commands = [...running];
  var after = 0;
  for (final command in last) {
    final at = commands.indexWhere((each) => each.id == command.id);
    if (at >= 0) {
      after = at + 1;
    } else if (ended.contains(command.id)) {
      commands.insert(after++, command);
    }
  }
  return commands;
}

/// What In the background shows in the side panel: the list of what chat
/// [chat]'s agent runs beside its turn ([_List]; design page 150's `#open`).
class BackgroundShows extends HookConsumerWidget {
  const BackgroundShows({super.key, required this.chat, required this.owner});

  final ChatId chat;

  /// What the panel that holds it belongs to ([panelOwnerProvider]).
  final Object? owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (_useListed(ref, chat, owner)) {
        final listed? => _List(
          chat: chat,
          owner: owner,
          listed: listed,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        ),
        null => const SizedBox.shrink(),
      };
}

/// The same list as the phone's sheet from the foot (design page 150's
/// `#phone`), under its name, risen by a tap on a line at the thread's foot. It
/// goes back down, [onClose], as the side panel's state stops showing it, or the
/// last of it ends, as it stood ([useAsItStood]).
class BackgroundSheet extends HookConsumerWidget {
  const BackgroundSheet({super.key, required this.chat, required this.onClose});

  final ChatId chat;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(
      sidePanelProvider.select((panel) => panel.backgroundShown == chat),
      (_, shows) {
        if (!shows) onClose();
      },
    );
    final owner = ref.watch(panelOwnerProvider);
    final listed = _useListed(ref, chat, owner);
    return SheetPanel(
      width: double.infinity,
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle(title: Text(PanelKind.background.label)),
          if (listed != null)
            Flexible(
              child: _List(chat: chat, owner: owner, listed: listed),
            ),
        ],
      ),
    );
  }
}

/// What [chat]'s agent runs, [listed] (design page 150's `.hld`), as it scrolls:
/// its subagents first, the oldest first, then its commands, the newest first, each
/// group under its name, in a card in the side panel and on the sheet's own ground
/// on the phone. There, commands alone need no name.
///
/// A click unfolds a command under its row, which stays where it is, and another
/// folds it (A810); what of it doesn't fit comes into sight as it unfolds, its row
/// never leaving it ([StillList]).
class _List extends HookConsumerWidget {
  const _List({
    required this.chat,
    required this.owner,
    required this.listed,
    this.padding = EdgeInsets.zero,
  });

  final ChatId chat;

  /// What the panel that holds it belongs to ([panelOwnerProvider]).
  final Object? owner;
  final _Listed listed;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sheet = Popover.inSheet(context);
    final (:subagents, commands: _, :ended, :unfolded, :brings) = listed;
    final commands = listed.commands.reversed.toList();
    // The one you're in: the one you unfolded last, until you fold it, and first the
    // one the list came for, from the frame after that shows it, as its view has a
    // height to bring it into by then. None once that's folded, whichever others
    // stand unfolded: a fold keeps its row where it is, and brings none of them.
    final inIt = useState<String?>(null);
    useEffect(() {
      if (brings == null) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) inIt.value = brings;
      });
      return null;
    }, [brings]);
    final open = unfolded.contains(inIt.value) ? inIt.value : null;
    void turn(String id) {
      if (!unfolded.contains(id)) {
        inIt.value = id;
      } else if (inIt.value == id) {
        inIt.value = null;
      }
      ref.read(sidePanelsProvider.notifier).turnCommand(owner, chat, id);
    }

    final rows = GlideColumn(
      gap: 12,
      children: [
        if (subagents.isNotEmpty)
          _Group(
            key: const ValueKey(#subagents),
            name: 'Subagents',
            children: [
              for (final (index, subagent) in subagents.indexed)
                StillItem(
                  key: ValueKey(subagent.id),
                  id: subagent.id,
                  child: _SubagentRow(
                    chat: chat,
                    subagent: subagent,
                    first: index == 0,
                  ),
                ),
            ],
          ),
        if (commands.isNotEmpty)
          _Group(
            key: const ValueKey(#commands),
            name: sheet && subagents.isEmpty ? null : 'Commands',
            children: [
              for (final (index, command) in commands.indexed)
                StillItem(
                  key: ValueKey(command.id),
                  id: command.id,
                  child: _CommandRow(
                    chat: chat,
                    command: command,
                    first: index == 0,
                    ended: ended.contains(command.id),
                    unfolded: unfolded.contains(command.id),
                    onTap: () => turn(command.id),
                  ),
                ),
            ],
          ),
      ],
    );
    return GlideScrollView(
      padding: padding,
      child: StillList(
        open: open,
        whole: unfolded.toSet(),
        // It comes into sight as what it shows does.
        reads:
            open != null &&
            ref.watch(
              commandRunProvider((
                chat: chat,
                id: open,
              )).select((read) => !read.hasValue && !read.hasError),
            ),
        cards: {
          for (final subagent in subagents) subagent.id,
          for (final command in commands) command.id,
        },
        of: ValueKey(chat),
        padding: padding,
        child: rows,
      ),
    );
  }
}

/// A group of the list's rows, [children], under its [name].
class _Group extends StatelessWidget {
  const _Group({super.key, required this.name, required this.children});

  final String? name;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final rows = GlideColumn(children: children);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (name case final name?)
          Padding(
            padding: sheet
                ? const EdgeInsets.only(bottom: 2)
                : const EdgeInsets.fromLTRB(13, 0, 13, 7),
            child: Semantics(
              header: true,
              child: Text(
                name,
                style: TextStyle(
                  fontSize: sheet ? 13 : 12,
                  fontWeight: FontWeight.w500,
                  color: palette.ink3,
                ),
              ),
            ),
          ),
        if (sheet)
          rows
        else
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.page,
              borderRadius: BorderRadius.circular(Radii.card),
              border: Border.all(color: palette.line2),
            ),
            // Its rows' grounds keep inside its corners.
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Radii.card - 1),
              child: rows,
            ),
          ),
      ],
    );
  }
}

/// A row of the list on two lines (design page 150's `.hr`): its [glyph], its
/// [name], its [time] at that line's end, and [under] it what else it says. A
/// click or a tap anywhere on it, or Enter, does [onTap] (A766), its ground rising
/// under the pointer, the keyboard and a press; [unfolded] says whether what it
/// holds shows, null for one that opens elsewhere.
class _Row extends StatelessWidget {
  const _Row({
    required this.onTap,
    this.unfolded,
    required this.first,
    required this.glyph,
    required this.name,
    this.nameSize,
    this.tip,
    this.time,
    required this.under,
  });

  final VoidCallback onTap;
  final bool? unfolded;

  /// Whether it's its group's first, with no line over it.
  final bool first;
  final GlyphData glyph;
  final Widget name;

  /// The size of its name's type, which its code's is smaller than.
  final double? nameSize;

  /// What it says whole, as it's cut short where it has too little room.
  final String? tip;
  final Widget? time;
  final Widget under;

  /// The type of what it says under its name.
  static TextStyle underStyle(BuildContext context) => TextStyle(
    fontSize: Popover.inSheet(context) ? 13 : 12,
    color: Palette.of(context).ink3,
  );

  /// The type of its name, which a word of a lighter weight may lead.
  static TextStyle nameStyle(BuildContext context) => TextStyle(
    fontSize: Popover.inSheet(context) ? SheetSizes.words : FontSizes.s,
    fontWeight: FontWeight.w500,
    color: Palette.of(context).ink,
  );

  /// The room between its two lines.
  static const _between = 2.0;

  /// How far in its name stands from its glyph's edge.
  static double inset(BuildContext context) => Popover.inSheet(context)
      ? SheetSizes.glyph + SheetSizes.glyphGap
      : 14 + 11;

  /// The room at its sides.
  static double sides(BuildContext context) =>
      Popover.inSheet(context) ? 0 : 13;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final time = this.time;
    final glyphSize = sheet ? SheetSizes.glyph : 14.0;
    final tall =
        TextSize.line(context, nameSize ?? nameStyle(context).fontSize!) +
        _between +
        TextSize.line(context, underStyle(context).fontSize!);
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // By its first two lines, however many its name unfolds to, and no
        // taller than they are.
        SizedBox(
          width: glyphSize,
          height: 0,
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: tall,
            maxHeight: tall,
            child: Center(
              child: Glyph(
                glyph,
                size: glyphSize,
                color: sheet ? palette.ink2 : palette.ink3,
              ),
            ),
          ),
        ),
        SizedBox(width: sheet ? SheetSizes.glyphGap : 11),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: _between,
            children: [
              Row(
                children: [
                  Expanded(child: name),
                  if (time != null) ...[const SizedBox(width: 11), time],
                ],
              ),
              under,
            ],
          ),
        ),
      ],
    );
    // Heard as one, by all it says.
    return MergeSemantics(
      child: Control(
        says: ControlSays.words,
        expanded: unfolded,
        opaque: true,
        onTap: onTap,
        builder: (context, look, face) => Container(
          padding: sheet
              ? const EdgeInsets.symmetric(vertical: 8)
              : const EdgeInsets.fromLTRB(13, 8, 13, 9),
          decoration: BoxDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * look.lit),
            border: first || sheet
                ? null
                : PixelBorder.of(context, top: BorderSide(color: palette.line)),
          ),
          child: face,
        ),
        child: switch (tip) {
          final tip? => Tip(tip: tip, excludeFromSemantics: true, child: row),
          null => row,
        },
      ),
    );
  }
}

/// Since when a row's command or subagent runs, under its name; nothing where
/// that isn't known.
class _Since extends StatelessWidget {
  const _Since(this.since);

  final DateTime? since;

  @override
  Widget build(BuildContext context) => switch (since) {
    final since? => Stamp(
      since,
      says: (at, now, hours) => 'Since ${sinceTimeLabel(at, now, hours)}',
      style: _Row.underStyle(context),
      maxLines: 1,
    ),
    null => Text('', style: _Row.underStyle(context)),
  };
}

/// [subagent]'s row in the list: its kind and its task, over what it's at now,
/// or since when it runs where its agent doesn't tell that, with its tokens and
/// its time.
class _SubagentRow extends HookConsumerWidget {
  const _SubagentRow({
    required this.chat,
    required this.subagent,
    required this.first,
  });

  final ChatId chat;
  final Subagent subagent;
  final bool first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Subagent(:type, :words, :since) = subagent;
    final at = _whereNow(ref, chat, subagent);
    final folder = useDrawn(
      ref,
      drawnOf(chat, (chat) => (folder: chat.folder)),
    )?.folder;
    return _Row(
      onTap: () => ref
          .read(sidePanelProvider.notifier)
          .openRun(chat, subagent.id, from: PlaceHere.of(context, ref)),
      first: first,
      glyph: Glyphs.team,
      tip: words,
      name: MessageLine(
        words ?? (type == null ? subagentsAtWorkLabel(1) : ''),
        lead: type == null
            ? ''
            : words == null
            ? type
            : '$type ',
        leadStyle: TextStyle(
          fontWeight: FontWeight.w400,
          color: Palette.of(context).ink3,
        ),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: _Row.nameStyle(context),
      ),
      time: UsedAndTime(tokens: at?.tokens, since: since),
      under: switch (at?.step) {
        final step? => LiveWords.of(
          step,
          chat: chat,
          folder: folder,
          style: _Row.underStyle(context),
        ),
        null => _Since(since),
      },
    );
  }
}

/// What a command that nothing names yet is called.
const unnamedCommandLabel = 'A command with no name';

/// [command]'s row in the list: its agent's own words for it, or itself, over
/// since when it runs, or how it [ended]. [unfolded], its words stand whole, and
/// under them itself and what it printed ([CommandRunShows]; A810), once that's
/// read.
class _CommandRow extends HookConsumerWidget {
  const _CommandRow({
    required this.chat,
    required this.command,
    required this.first,
    required this.ended,
    required this.unfolded,
    required this.onTap,
  });

  final ChatId chat;
  final BackgroundCommand command;
  final bool first;
  final bool ended;
  final bool unfolded;
  final VoidCallback onTap;

  /// How large its code is of its words' size, as a run's line has them.
  static const _codeSize = 11.5 / FontSizes.s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final BackgroundCommand(:words, :since) = command;
    final code = command.code ?? false;
    final style = _Row.nameStyle(context);
    final run = (chat: chat, id: command.id);
    final read = unfolded || ended
        ? ref.watch(
            commandRunProvider(run).select(
              (read) => (
                stands: read.hasValue || read.hasError,
                end: read.value?.end,
              ),
            ),
          )
        : null;
    final long = useOnItsWay(
      unfolded && !read!.stands ? const ViewReading('') : null,
    );
    // Itself stands whole under its row, as code.
    final whole = unfolded && !code;
    // Its name glides on as its tip, which says it whole while it's cut, goes.
    final name = useMemoized(GlobalKey.new);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Row(
          onTap: onTap,
          unfolded: unfolded,
          first: first,
          glyph: Glyphs.terminal,
          tip: whole ? null : words,
          nameSize: code ? style.fontSize! * _codeSize : null,
          name: GlideSize(
            key: name,
            alignment: Alignment.topLeft,
            duration: Motion.of(context).medium,
            child: MessageLine(
              words ?? unnamedCommandLabel,
              written: code,
              maxLines: whole ? null : 1,
              softWrap: whole,
              overflow: whole ? null : TextOverflow.ellipsis,
              style: code
                  ? style.copyWith(
                      fontFamily: Fonts.code,
                      fontSize: style.fontSize! * _codeSize,
                    )
                  : style,
            ),
          ),
          under: switch (read?.end) {
            final end? => CommandEnded(end, style: _Row.underStyle(context)),
            null => _Since(since),
          },
        ),
        Fold(
          child: unfolded && (read!.stands || long != null)
              ? Padding(
                  padding: EdgeInsets.fromLTRB(
                    _Row.sides(context) + _Row.inset(context),
                    2,
                    _Row.sides(context),
                    13,
                  ),
                  child: CommandRunShows(run: run),
                )
              : null,
        ),
      ],
    );
  }
}
