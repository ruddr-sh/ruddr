import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/count_label.dart';
import '../model/pause_all.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/avatar.dart';
import '../widgets/buttons.dart';
import '../widgets/cross_fade.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/reported.dart';
import '../widgets/turning.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_line.dart';
import '../widgets/whole_pixels.dart';
import 'interrupted.dart';
import 'live_line.dart';
import 'needs_you.dart';
import 'chat_draws.dart';
import 'out_of_reach.dart' show SheetUnreached;
import 'chat_menu.dart' show chatActionsProvider;
import 'pause_steps.dart';
import 'pc_press.dart';
import 'project_view.dart';
import 'team.dart';
import 'time.dart';

// Pause all and Resume all (S95; shell.md, *A handbrake, not a button*;
// the shell page's pausewait, pausing and paused states): what the chats'
// rows say of it, the words the status bar and the phone's foot say it in,
// the sheet of its steps, what blocks it, and the line a chat it holds
// shows over its composer.

/// Where Pause all stands, as the chats' rows say it and your Resume all
/// on this device does.
enum PauseAllStep {
  /// It holds no chat: Pause all can be pulled.
  none,

  /// An agent it holds hasn't paused yet.
  pausing,

  /// Every agent it holds has paused: Resume all can be pulled.
  paused,

  /// You pulled Resume all, or its Cancel, here, and an agent it brings
  /// back isn't back yet ([cameBack]).
  resuming,
}

/// Pause all as it stands: its [step], the chats it [held], as the server
/// tells them ([PauseAllTold.holds]), or on one from before S771 as their rows
/// do ([Chat.inPauseAll]), and those its step [counted], with which of them
/// are [done].
@immutable
class PauseAll {
  const PauseAll({
    required this.step,
    required this.held,
    this.counted = const [],
    this.done = const {},
    this.named = true,
    this.restartedAt,
  });

  final PauseAllStep step;
  final List<Chat> held;

  /// The chats whose agents its step counts, members too, as they stand
  /// now: those it stops, or has stopped; while Resume all, its Cancel or a
  /// restart brings them back, those that come back, as the server tells
  /// them, or until it does, those it held as you pulled it; and none while
  /// it holds none.
  final List<Chat> counted;

  /// Which of [counted] are done: stopped, or back.
  final Set<ChatId> done;

  /// Whether the server named whom its step counts: not from your Resume all
  /// until it says whom it brings back, as those at rest aren't among them
  /// (S783), so that nothing says a number yet.
  final bool named;

  /// While a restart of the machine brings them back, when it restarted.
  final DateTime? restartedAt;

  /// How many chats hold its agents: those it holds, less the members
  /// whose coordinators it holds.
  int get chats => listedChats(held).length;

  /// When the last of its agents to pause paused; null before one did.
  DateTime? get pausedAt => held
      .map((chat) => chat.pausedAt)
      .nonNulls
      .fold(
        null,
        (DateTime? last, at) => last == null || at.isAfter(last) ? at : last,
      );

  /// The same while nothing of it moved: each of its chats draws as it did
  /// ([DrawnChats]), so that another agent's news tells no one of it.
  @override
  bool operator ==(Object other) =>
      other is PauseAll &&
      other.step == step &&
      other.named == named &&
      other.restartedAt == restartedAt &&
      setEquals(other.done, done) &&
      DrawnChats(other.held) == DrawnChats(held) &&
      DrawnChats(other.counted) == DrawnChats(counted);

  @override
  int get hashCode => Object.hash(
    step,
    named,
    restartedAt,
    Object.hashAllUnordered(done),
    DrawnChats(held),
    DrawnChats(counted),
  );
}

/// The chats whose agents Pause all takes, pulled now: whom the server names
/// ([PauseAllTold.takes]; A561), so that what asks counts whom it stops. One
/// from before S771 names none: there, each chat whose row has an agent that
/// isn't paused, one that has ended among them.
final pauseTakesProvider = Provider<List<Chat>>((ref) {
  final takes = ref.watch(
    pauseAllToldProvider.select((told) => told.value?.takes),
  );
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  return [
    for (final chat in chats)
      if (takes?.contains(chat.id) ?? (chat.agentId != null && !chat.paused))
        chat,
  ];
});

/// Whether [chat]'s agent, one Resume all brings back, is back: its
/// terminal joined, so that it is paused no more, nor resuming, nor still
/// pausing on its way back.
bool cameBack(Chat chat) => !chat.paused && !chat.resuming && !chat.pausing;

/// The agents of those Pause all [takes] that keep it from starting, as the
/// server tells them (S95): one with an Allow?, whoever it goes to, or
/// stopped at its own dialog.
List<Chat> pauseBlockers(List<Chat> takes) => [
  for (final chat in takes)
    if (chat.approvals.isNotEmpty || chat.stop == AgentStop.ownDialog) chat,
];

/// What blocks Pause all as Needs you lists it (the shell page, pausewait,
/// note 2): the Allow? of each agent it [takes], and its stop at its own
/// dialog, that reach you, in Needs you's order among [chats].
List<Need> pauseBlockingNeeds(List<Chat> chats, {required List<Chat> takes}) =>
    [
      for (final need in needsOf(chats))
        if (need.entries.isEmpty &&
            takes.any((chat) => chat.id == need.chat.id) &&
            (need.approval != null || need.chat.stop == AgentStop.ownDialog))
          need,
    ];

/// Whether Pause all waits for [chat]'s agent, its turn or its compaction
/// still running, so that its sheet shows what it waits for.
bool waitsOnTurn(Chat chat) =>
    chat.state == AgentState.working || chat.compactingSince != null;

/// What became of a pull of Pause all ([PauseAllAsks.pull]).
enum PauseAllPulled {
  /// The server took it: its pauses are under way.
  taken,

  /// The server refused it, as an agent is blocked on you: nothing paused.
  refused,

  /// It failed on its way, or its answer was lost: reported, the rows then
  /// saying what the server did.
  lost,
}

/// What became of a pull, and, for one that's lost, that the PC can't be
/// reached, where that's why ([PcPress.whyFailed]).
typedef PauseAllPull = ({PauseAllPulled pulled, String? why});

/// What the server tells of Pause all beside its chats' rows (S699, S700);
/// null from one that waits for each turn's end, whose sheet is as it was.
final pauseAllToldProvider = StreamProvider<PauseAllTold?>(
  (ref) => ref.watch(backendProvider).watchPauseAll(),
);

/// Whether the server stops each agent at its step as it pauses
/// (handbrake/p1 A), as one that tells of Pause all does; an older one waits
/// for its turn's end.
final stopsAtStepProvider = Provider<bool>(
  (ref) => ref.watch(pauseAllToldProvider.select((told) => told.value != null)),
);

/// Whether the agents it holds resume by themselves once the machine has
/// restarted (handbrake/p3 A), as the server tells it, or as you just
/// turned it here; null from a server with no such switch.
final resumesAfterRestartProvider =
    NotifierProvider<ResumesAfterRestartSwitch, bool?>(
      ResumesAfterRestartSwitch.new,
    );

class ResumesAfterRestartSwitch extends Notifier<bool?> {
  @override
  bool? build() => ref.watch(
    pauseAllToldProvider.select((told) => told.value?.resumesAfterRestart),
  );

  /// Turns it [on] or off for every app, at once here; back once the server
  /// didn't take it, which is reported. With the PC out of reach it stays as
  /// it is, and the toast says so ([PcPress]).
  void turn(bool on) {
    final press = ref.read(pcPressProvider);
    if (!press.reaches()) return;
    state = on;
    unawaited(
      ref
          .read(backendProvider)
          .setResumesAfterRestart(on)
          .then<void>(
            (_) {},
            onError: (Object error, StackTrace stack) {
              if (ref.mounted) ref.invalidateSelf();
              press.failed(
                error,
                stack,
                'while turning the resume after a restart',
              );
            },
          ),
    );
  }
}

/// What you asked of Pause all on this device, until its chats say the
/// rest: Pause now, and the chats Resume all brings back, as the server
/// answered them, [named], or until it does, those it held as you pulled it. A
/// server that tells whom it brings back ([PauseAllTold.returning]) says the
/// second itself from there.
typedef PauseAllAsked = ({
  bool hurried,
  ({List<ChatId> chats, bool named})? resuming,
});

final pauseAllAsksProvider = NotifierProvider<PauseAllAsks, PauseAllAsked>(
  PauseAllAsks.new,
);

class PauseAllAsks extends Notifier<PauseAllAsked> {
  @override
  PauseAllAsked build() {
    ref.listen(chatsProvider, (_, _) => _settle());
    ref.listen(pauseAllToldProvider, (_, told) {
      _settle();
      if (told.value?.returning.isEmpty ?? true) return;
      if (state.resuming == null) return;
      state = (hurried: state.hurried, resuming: null);
    });
    return (hurried: false, resuming: null);
  }

  /// What you asked of it that's done: Pause now once it holds no chat, as
  /// the server tells it, before the first row does, or one from before S771
  /// as the rows do; and Resume all once each chat it brings back is back.
  void _settle() {
    final chats = ref.read(chatsProvider).value ?? const <Chat>[];
    final holds = ref.read(pauseAllToldProvider).value?.holds;
    final hurried =
        state.hurried &&
        (holds?.isNotEmpty ?? chats.any((chat) => chat.inPauseAll));
    final resuming = switch (state.resuming) {
      final asked?
          when returningOf(asked.chats, chats).any((chat) => !cameBack(chat)) =>
        asked,
      _ => null,
    };
    if (hurried != state.hurried || resuming != state.resuming) {
      state = (hurried: hurried, resuming: resuming);
    }
  }

  /// Pulls Pause all, large contexts compacting before they stop with
  /// [compactFirst], and answers what became of it: taken, its pauses under
  /// way; refused, as an agent is blocked; or lost on its way, which is
  /// reported, the rows then saying what the server did, and what asked it
  /// saying why.
  Future<PauseAllPull> pull({bool compactFirst = false}) async {
    final press = ref.read(pcPressProvider);
    try {
      await ref.read(backendProvider).pauseAll(compactFirst: compactFirst);
      return (pulled: PauseAllPulled.taken, why: null);
    } on Refused {
      return (pulled: PauseAllPulled.refused, why: null);
    } catch (error, stack) {
      reportError(error, stack, 'while pulling Pause all');
      return (
        pulled: PauseAllPulled.lost,
        why: ref.mounted ? press.whyFailed(error) : null,
      );
    }
  }

  /// Pause now: each turn Pause all waits for is interrupted (the shell
  /// page, pausing, note 2). Refused, as an agent asks for you meanwhile,
  /// or failed, it's reported, and Pause now can be pressed again.
  void now() {
    final press = ref.read(pcPressProvider);
    if (!press.reaches()) return;
    state = (hurried: true, resuming: state.resuming);
    unawaited(
      ref
          .read(backendProvider)
          .pauseAll(now: true)
          .then<void>(
            (_) {},
            onError: (Object error, StackTrace stack) {
              if (ref.mounted) {
                state = (hurried: false, resuming: state.resuming);
              }
              press.failed(error, stack, 'while pausing all now');
            },
          ),
    );
  }

  /// Resume all, or Pause all's Cancel: every agent it stopped comes back,
  /// and what didn't stop yet runs on. [held], the chats it holds now, stand
  /// for those until the server says whom it brings back, with no number.
  /// Completes once it answered, or failed, which is reported: whether any
  /// is still to come back is then [pauseAllProvider]'s to say.
  Future<void> resumeAll(List<ChatId> held) async {
    final press = ref.read(pcPressProvider);
    state = (hurried: false, resuming: (chats: held, named: false));
    try {
      final back = await ref.read(backendProvider).resumeAll();
      if (!ref.mounted || state.resuming == null) return;
      state = (hurried: state.hurried, resuming: (chats: back, named: true));
      _settle();
    } catch (error, stack) {
      if (ref.mounted) state = (hurried: state.hurried, resuming: null);
      press.failed(error, stack, 'while resuming all');
    }
  }
}

/// The chats of [ids] in [chats] that come back, as [chatsOf] gives them, but
/// those let go of at rest ([Chat.asleep]), whom Resume all and a restart
/// don't start.
List<Chat> returningOf(List<ChatId> ids, List<Chat> chats) => [
  for (final chat in chatsOf(ids, chats))
    if (!chat.asleep) chat,
];

/// Pause all as it stands now ([PauseAll]).
final pauseAllProvider = NotifierProvider<PauseAllStands, PauseAll>(
  PauseAllStands.new,
);

/// Reads how Pause all stands: whom it holds and brings back as the server
/// tells them, and how each of them stands off the chats' rows (A561); on a
/// server from before S771, all of it off the rows. On one that stops each
/// agent at its step, what it counts only grows, whatever a row says for a
/// moment (the owner, 2026-12-24: "Instead of the number of agents paused only
/// increasing, it sometimes decreased"): an agent that stopped counts as
/// stopped until its pause ends, though you resume it by itself while the
/// others still stop, and one that's back counts as back until all are.
///
/// The rows and what the server tells beside them come each on its own, in
/// either order: there, a return goes on from the first of the two to say so
/// until both say it's over.
class PauseAllStands extends Notifier<PauseAll> {
  /// The agents that stopped in the pause that stands, and those back in the
  /// return that goes on.
  final _stopped = <ChatId>{};
  final _back = <ChatId>{};

  /// The agents the pause that stands holds, those it let go of on their way
  /// back too, until it holds none.
  var _held = const <ChatId>[];

  /// Whom the return that goes on brings back, and when the machine
  /// restarted, if that's what brings them; none while none goes on.
  var _returning = const <ChatId>[];
  DateTime? _restartedAt;

  /// When the last of its agents stops at the latest, as last told: another
  /// time is another pull, whose count starts anew, as after one this app
  /// slept through.
  DateTime? _stopsBy;

  /// Whether the pause that stands compacts first, as last told: that it now
  /// does is another pull too, which has no time of its own but Pause now's.
  var _compacts = false;

  @override
  PauseAll build() {
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final asked = ref.watch(pauseAllAsksProvider);
    final told = ref.watch(pauseAllToldProvider).value;
    final holds = told?.holds;
    final held = [
      for (final chat in chats)
        if (holds?.contains(chat.id) ?? chat.inPauseAll) chat,
    ];
    final heldIds = {for (final chat in held) chat.id};
    _readReturn(told, chats, heldIds);
    final returning = returningOf(
      _returning.isEmpty ? asked.resuming?.chats ?? const [] : _returning,
      chats,
    );
    if (told == null) {
      _stopped.clear();
      _back.clear();
    }
    _back.retainAll([for (final chat in returning) chat.id]);
    final back = {
      ..._back,
      for (final chat in returning)
        if (cameBack(chat)) chat.id,
    };
    if (back.length < returning.length) {
      _stopped.clear();
      if (told != null) _back.addAll(back);
      return PauseAll(
        step: PauseAllStep.resuming,
        held: held,
        counted: returning,
        done: back,
        named: _returning.isNotEmpty || (asked.resuming?.named ?? true),
        restartedAt: _restartedAt,
      );
    }
    if (held.isEmpty) {
      _stopped.clear();
      return PauseAll(step: PauseAllStep.none, held: held);
    }
    final compacts = told?.compactFirst ?? false;
    final by = told?.stopsBy;
    final pulledAnew = compacts ? !_compacts : by != null && by != _stopsBy;
    if (pulledAnew) _stopped.clear();
    _stopsBy = by ?? _stopsBy;
    _compacts = compacts;
    final stopped = {
      ..._stopped,
      for (final chat in held)
        if (chat.paused) chat.id,
    };
    if (told != null) _stopped.addAll(stopped);
    final pausing = held.any((chat) => !stopped.contains(chat.id));
    final counted = pausing
        ? [
            for (final chat in chats)
              if (heldIds.contains(chat.id) || stopped.contains(chat.id)) chat,
          ]
        : held;
    return PauseAll(
      step: pausing ? PauseAllStep.pausing : PauseAllStep.paused,
      held: held,
      counted: counted,
      done: {
        for (final chat in counted)
          if (stopped.contains(chat.id)) chat.id,
      },
    );
  }

  /// Reads whom a return brings back, as the server [told] it; or as
  /// [chats]' rows alone say it, before it's told and after: let go of and
  /// resuming, once Pause all holds none any more, [held] being whom it does.
  void _readReturn(PauseAllTold? told, List<Chat> chats, Set<ChatId> held) {
    final holds = held.isNotEmpty;
    bool onItsWay(Chat chat) => chat.resuming && !chat.inPauseAll;
    switch (told) {
      case null:
        _returning = const [];
      case PauseAllTold(:final returning) when returning.isNotEmpty:
        _returning = returning;
        _restartedAt = told.restartedAt;
      // Pulled again since, though one it brings back is still on its way.
      case PauseAllTold(holds: _?) when holds:
        _returning = const [];
      case PauseAllTold(:final stopsBy?) when holds && stopsBy != _stopsBy:
        _returning = const [];
      // One that compacts first says no time.
      case PauseAllTold(compactFirst: true) when holds:
        _returning = const [];
      case _ when returningOf(_returning, chats).any(onItsWay):
        break;
      case _ when !holds && returningOf(_held, chats).any(onItsWay):
        _returning = _held;
      case _:
        _returning = const [];
    }
    if (_returning.isEmpty) _restartedAt = null;
    _held = [
      for (final chat in chats)
        if (held.contains(chat.id) ||
            // Let go of, as the server tells it, or as its row does yet.
            _held.contains(chat.id) && (chat.inPauseAll || onItsWay(chat)))
          chat.id,
    ];
  }
}

/// [count] agents in [chats] chats, each in the singular for one.
String agentsInChats(int count, int chats) =>
    '${countLabel(count, 'agent')} in '
    '${countLabel(chats, 'chat')}';

/// What the status bar and the phone's foot say of [all] at [now] (the
/// shell page, pausing and paused): how many have stopped while it pauses;
/// when, and what, it paused; how many are back as it resumes, once the
/// server named whom it brings back ([PauseAll.named]); nothing while it
/// holds no chat.
String? pauseAllWords(PauseAll all, DateTime now, Hours hours) =>
    switch (all.step) {
      PauseAllStep.none => null,
      PauseAllStep.pausing =>
        'Pausing · ${all.done.length} of ${all.counted.length} stopped',
      PauseAllStep.paused => [
        whenLabelOf('Paused', all.pausedAt ?? now, now, hours),
        agentsInChats(all.held.length, all.chats),
      ].join(' · '),
      PauseAllStep.resuming when !all.named => 'Resuming',
      PauseAllStep.resuming =>
        'Resuming · ${all.done.length} of ${all.counted.length} back',
    };

/// What opens Pause all's sheets, for the control [PauseAllPopovers]
/// builds: [pause], once its hold pulls Pause all; [ask], as a click on it
/// asks first, null on a server that waits for each turn's end, where a
/// click does nothing (handbrake/p2 C); [resume], once Resume all's hold
/// does; [sheet], which shows its steps again, Pausing's or Resume
/// all's as it pauses or resumes, or, where its server stops each agent at
/// its step, all paused; and [interrupted], which opens its panel at the
/// agents interrupted (S146).
typedef PauseAllPulls = ({
  VoidCallback pause,
  VoidCallback? ask,
  VoidCallback resume,
  VoidCallback sheet,
  VoidCallback interrupted,
});

/// The parts of Pause all's panel ([PausingSheet]): its steps, from the
/// question a click on Pause all asks (handbrake/p2 C), as it pauses, and
/// as Resume all brings its agents back (return/p1 A), the
/// agents interrupted, which Ruddr resumes on its own (S146;
/// agents.md, *One place for all of them*), and those on an older Claude
/// Code or Codex, which move onto the one installed as they rest (S147,
/// A128; agents.md, *Onto a new Claude Code or Codex*).
enum PauseAllPart { asking, pausing, resuming, interrupted, olderVersion }

/// The chats whose agents run an older Claude Code or Codex than the one
/// installed, members too, as the Pause all panel lists them (S147, A128;
/// [Chat.onOlderVersion]).
/// Told again only as one of them draws otherwise ([DrawnChats]).
final olderVersionProvider = Provider<List<Chat>>(
  (ref) => ref
      .watch(
        chatsProvider.select(
          (chats) => DrawnChats([
            for (final chat in chats.value ?? const <Chat>[])
              if (chat.onOlderVersion) chat,
          ]),
        ),
      )
      .chats,
);

/// Where Pause all and Resume all are pulled, the status bar's end or the
/// phone's foot, as [builder] builds it with what pulls them, and what
/// they open over it, growing from it (motion.md, *Sheets, menus and
/// popovers*): while any agent is blocked, what blocks it ([PauseWaits]),
/// over its end, as it does too once the server refuses it so; otherwise,
/// once the server takes it, while any agent's turn runs, Pause all's sheet
/// of its steps ([PausingSheet]), over the window. With every agent at
/// rest, each pauses at once, and the bar says so with no sheet; with
/// nothing running, Pause all has nothing to pause, and nothing opens.
/// Resume all opens the same sheet at its agents coming back, once the
/// server answers with any still to come back (return/p1 A).
///
/// On a server that stops each agent at its step, the sheet opens however
/// each stands, as it stays once all have stopped (design page 119); and a
/// click on Pause all, or a tap on the phone, opens it too, asking first
/// (handbrake/p2 C), where what blocks it shows as for the hold.
class PauseAllPopovers extends HookConsumerWidget {
  const PauseAllPopovers({super.key, required this.builder});

  final Widget Function(BuildContext context, PauseAllPulls pulls) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sheetOpens = useState(0);
    // The part it opens at, and whether on your pull.
    final sheetAt = useState((part: PauseAllPart.pausing, pulled: false));
    final waitOpens = useState(0);
    final asks = ref.watch(stopsAtStepProvider);
    final press = ref.watch(pcPressProvider);
    void open(PauseAllPart part, {bool pulled = false}) {
      sheetAt.value = (part: part, pulled: pulled);
      sheetOpens.value++;
    }

    // The agents it takes; none while one is blocked, which then shows.
    List<Chat> takes() {
      final takes = ref.read(pauseTakesProvider);
      if (pauseBlockers(takes).isEmpty) return takes;
      waitOpens.value++;
      return const [];
    }

    // Pulls it: what blocks it shows once the server refuses it so.
    Future<PauseAllPull> pull({bool compactFirst = false}) async {
      final pull = await ref
          .read(pauseAllAsksProvider.notifier)
          .pull(compactFirst: compactFirst);
      if (context.mounted && pull.pulled == PauseAllPulled.refused) {
        waitOpens.value++;
      }
      return pull;
    }

    void pause() {
      if (!press.reaches()) return;
      final chats = takes();
      if (chats.isEmpty) return;
      final opens =
          ref.read(pauseAllToldProvider).value != null ||
          chats.any(waitsOnTurn);
      unawaited(
        pull().then((pull) {
          press.says(pull.why);
          if (!context.mounted || !opens) return;
          if (pull.pulled == PauseAllPulled.taken) {
            open(PauseAllPart.pausing, pulled: true);
          }
        }),
      );
    }

    void ask() {
      if (!press.reaches()) return;
      if (takes().isNotEmpty) open(PauseAllPart.asking);
    }

    void resume() {
      if (!press.reaches()) return;
      unawaited(
        ref
            .read(pauseAllAsksProvider.notifier)
            .resumeAll(_heldIds(ref.read(pauseAllProvider)))
            .then((_) {
              if (!context.mounted) return;
              if (ref.read(pauseAllProvider).step == PauseAllStep.resuming) {
                open(PauseAllPart.resuming);
              }
            }),
      );
    }

    void sheet() => open(
      ref.read(pauseAllProvider).step == PauseAllStep.resuming
          ? PauseAllPart.resuming
          : PauseAllPart.pausing,
    );

    ref.listen(pauseAllShownProvider, (_, _) {
      if (ref.read(pauseAllProvider).step != PauseAllStep.none) return sheet();
      if (ref.read(stopsAtStepProvider)) ask();
    });

    return Popover(
      sheetWidth: PausingSheet.width,
      openOn: sheetOpens.value,
      anchor: (context, _) => Popover(
        over: true,
        // Over the status bar, its waits rise from behind it (design page
        // 67, rule 1).
        rises: true,
        gap: 8,
        openOn: waitOpens.value,
        anchor: (context, _) => builder(context, (
          pause: pause,
          ask: asks ? ask : null,
          resume: resume,
          sheet: sheet,
          interrupted: () => open(PauseAllPart.interrupted),
        )),
        panel: (context, close) => PauseWaits(onClose: close),
      ),
      panel: (context, close) => PausingSheet(
        // Each opening its own, so that one asked for again as it goes away
        // stands as Pause all does then.
        key: ValueKey(sheetOpens.value),
        onClose: close,
        at: sheetAt.value.part,
        pulled: sheetAt.value.pulled,
        // Asked with an agent blocked since, it pulls nothing, and shows it.
        onPull: ({required compactFirst}) async => takes().isEmpty
            ? (pulled: PauseAllPulled.refused, why: null)
            : await pull(compactFirst: compactFirst),
      ),
    );
  }
}

/// Has Pause all's sheet open in the window, as a click on Pause all or on the
/// bar's words does, asked from outside it: by the menu of Ruddr's icon by the
/// clock (A546). It counts the asks.
final pauseAllShownProvider = NotifierProvider<PauseAllShown, int>(
  PauseAllShown.new,
);

class PauseAllShown extends Notifier<int> {
  @override
  int build() => 0;

  void show() => state++;
}

/// The chats [all] holds, by their ids.
List<ChatId> _heldIds(PauseAll all) => [for (final chat in all.held) chat.id];

/// Runs [change] once the frame is built, while [context] is: what floats
/// takes no change while the tree builds.
void _afterFrame(BuildContext context, VoidCallback change) =>
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) change();
    });

/// What Pause all opens, held or clicked, while an agent is blocked (the
/// shell page, pausewait): nothing has paused, and what blocks it, as Needs
/// you lists it, each row opening its item as it does there and folding this
/// away. Once nothing blocks, it folds away, and Pause all can be pulled
/// again.
class PauseWaits extends HookConsumerWidget {
  const PauseWaits({super.key, required this.onClose});

  final VoidCallback onClose;

  /// Its width, as the page draws it.
  static const width = 340.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final takes = ref.watch(pauseTakesProvider);
    final needs = pauseBlockingNeeds(chats, takes: takes);
    final blocked = math.max(1, pauseBlockers(takes).length);
    final listed = useRef(false);
    if (needs.isNotEmpty) listed.value = true;
    final cleared = listed.value && needs.isEmpty;
    useEffect(() {
      if (cleared) _afterFrame(context, onClose);
      return null;
    }, [cleared]);
    return PopPanel(
      width: width,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RouteTitle(
              child: Text(
                'Pause all waits on you',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            SheetUnreached(),
          ],
        ),
        Text(
          blocked == 1
              ? 'An agent is blocked on you. Answer it first; nothing has '
                    'paused.'
              : '$blocked agents are blocked on you. Answer them first; '
                    'nothing has paused.',
          style: TextStyle(
            fontSize: FontSizes.s,
            height: 1.45,
            color: palette.ink3,
          ),
        ),
        for (final need in needs)
          // Out past the panel's room by the row's own, as the page's
          // `.lrow` stands, so that its words line up with those above.
          LayoutBuilder(
            key: ValueKey(need.id),
            builder: (context, constraints) => OverflowBox(
              fit: OverflowBoxFit.deferToChild,
              minWidth: constraints.maxWidth + 16,
              maxWidth: constraints.maxWidth + 16,
              child: NeedRow(need: need, onOpen: onClose),
            ),
          ),
      ],
    );
  }
}

/// Pause all's panel (the shell page, pausing): over the window, in two
/// parts, the one it opened [at] first.
///
/// - **Pausing all,** while Pause all pauses: what it pauses, and how many
///   turns it waits for; then each chat as its coordinator's row, with its
///   members under it, a line between projects, each row with its step, in
///   the live line's words ([underwayLabel]), or Stopped once paused, and
///   how long its session has run; then Cancel, which resumes what already
///   stopped, and Pause now, which interrupts the turns it waits for and
///   then is spent.
/// - **Resuming all** (return/p1 A; design page 95, `#desk-a`), once
///   Resume all opened it, while an agent it brings back isn't back: what
///   it brings back, then each chat and its members, as Pausing all's rows
///   stand, each saying Coming back until its terminal joins, then ✓ Back,
///   and how long its session has run; then Close.
/// - **Interrupted** (S146; agents.md, *One place for all of them*), while
///   any agent is: how many, then the agents by cause, a line between
///   causes, a usage limit whose question Ruddr answered saying so beside
///   its cause ([answeredLimitNote]), each row with its next try, as the
///   chat's working line says it ([nextTryWords]); then Resume all now,
///   which tries them all at once.
/// - **On an older version** (A128; agents.md, *Onto a new Claude Code or
///   Codex*), while any agent is, after the part it opened at: how many,
///   then the agents by program, Claude Code first, each program with the
///   version installed beside it, a line between programs, each row with
///   the version its agent runs, and that it updates with its next message;
///   then Update all now, which moves them all at once. An older version is
///   nothing to watch, so it never opens the panel, nor keeps it open.
///
/// On a server that stops each agent at its step, [PauseSteps] stands in the
/// first two's place, from the question a click asks, or the pull, to the
/// last agent back, all paused in between, and those on an older version
/// aren't listed meanwhile: they come back on the one installed (design page
/// 119).
///
/// It goes back up once none of its first three parts has anything to
/// show: every agent stopped, as the bar says Paused, or every agent back,
/// as Pause all stands again, and none interrupted. Escape, Close or a
/// click beside it puts it away while the pause or the resume goes on, and
/// the bar's Pausing or Resuming, or its count of the interrupted, brings
/// it back.
class PausingSheet extends HookConsumerWidget {
  const PausingSheet({
    super.key,
    required this.onClose,
    required this.onPull,
    this.at = PauseAllPart.pausing,
    this.pulled = false,
  });

  final VoidCallback onClose;

  /// Pulls Pause all, as you answer what it asks.
  final Future<PauseAllPull> Function({required bool compactFirst}) onPull;

  /// The part it opened at, which stands first.
  final PauseAllPart at;

  /// Whether it opens on your pull, by a hold, which the server took and may
  /// not have told yet.
  final bool pulled;

  /// Its width on the desktop, its line around it.
  static const width = 600.0 + 2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final all = ref.watch(pauseAllProvider);
    final asked = ref.watch(pauseAllAsksProvider);
    final takes = ref.watch(pauseTakesProvider);
    final projects = ref.watch(projectsProvider).value ?? const <Project>[];
    final interrupted = ref.watch(interruptedProvider);
    final older = ref.watch(olderVersionProvider);
    // Each agent as its descriptor names it, in the registry's order (A147).
    final agents = ref.watch(agentsProvider).value ?? Agents.none;
    // What it pauses: what it holds, or until the rows say so, what it
    // takes.
    final rows = all.held.isNotEmpty ? all.held : takes;
    // Whether what it stands for stands: from the start, but as it asks, or
    // opens on your pull, once its pause is held. A return that still goes on
    // until then is one from before, and its end is no news to it (A572).
    final seen = useRef(!pulled && at != PauseAllPart.asking);
    if (all.held.isNotEmpty) seen.value = true;
    final paused = seen.value && all.step != PauseAllStep.pausing;
    final told = ref.watch(pauseAllToldProvider).value;
    // Its steps show while it pauses, once Pause all opened it, and while
    // it resumes, once Resume all did.
    final pausing = told == null && at == PauseAllPart.pausing && !paused;
    final resuming =
        told == null &&
        at == PauseAllPart.resuming &&
        all.step == PauseAllStep.resuming;
    // On a server that stops each agent at its step, one part shows all of
    // them, whichever it opened at, until no agent is held or on its way,
    // or all that can are back: one whose resume failed holds nothing open.
    final bringing = useRef(false);
    if (seen.value && (told?.returning.isNotEmpty ?? false)) {
      bringing.value = true;
    } else if (all.step == PauseAllStep.pausing) {
      // Pulled again meanwhile, on another device.
      bringing.value = false;
    }
    final returned =
        bringing.value &&
        (told?.returning.isEmpty ?? false) &&
        all.step != PauseAllStep.resuming;
    final opensAtSteps =
        told != null &&
        (at == PauseAllPart.asking ||
            at == PauseAllPart.pausing ||
            at == PauseAllPart.resuming);
    // It asks until you answer it, or until it's pulled on another device.
    final answered = useState(false);
    final asking = at == PauseAllPart.asking && !answered.value && !seen.value;
    final steps =
        opensAtSteps &&
        !returned &&
        (all.step != PauseAllStep.none || !seen.value) &&
        // Asking, once no agent is left to pause, there's nothing to ask.
        (!asking || takes.isNotEmpty);
    final cleared =
        !steps && !pausing && !resuming && (interrupted.isEmpty || asking);
    useEffect(() {
      if (cleared) _afterFrame(context, onClose);
      return null;
    }, [cleared]);
    TextStyle title() => TextStyle(
      fontSize: phone ? SheetSizes.title : FontSizes.l,
      fontWeight: FontWeight.w600,
      height: Fonts.height,
      color: palette.ink,
    );
    final intro = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    final press = ref.watch(pcPressProvider);
    PixelLine line() => PixelLine(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      color: palette.line,
    );
    // A group's head: what its rows share, and a note on it at its end, as
    // far over its first row as the rows stand apart.
    Widget head(String words, {String? note}) => Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 8, _rowGap),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              words,
              style: TextStyle(
                fontSize: FontSizes.s,
                fontWeight: FontWeight.w500,
                color: palette.ink2,
              ),
            ),
          ),
          if (note != null) ...[
            const SizedBox(width: 8),
            Text(
              note,
              // As its rows' ends say theirs.
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
            ),
          ],
        ],
      ),
    );

    // [rows] by project, each chat with its members under it, each row
    // saying what [says] has it say.
    List<Widget> tree(List<Chat> rows, PausingRowSays says) => [
      for (final (index, (_, chats)) in chatsByProject(
        rows,
        projects,
      ).indexed) ...[
        if (index > 0) line(),
        for (final (at, chat) in chats.indexed) ...[
          Padding(
            padding: EdgeInsets.only(top: at > 0 ? _rowGap : 0),
            child: PausingRow(chat: chat, says: says),
          ),
          for (final member in membersOf(chat, rows))
            PausingRow(chat: member, coordinator: chat, says: says),
        ],
      ],
    ];

    _Part pausingPart() {
      final turns = rows
          .where((chat) => chat.underway == Underway.turnEnding)
          .length;
      final words = [
        '${agentsInChats(rows.length, listedChats(rows).length)}.',
        if (turns == 1)
          '1 turn is still running, and its agent stops once it ends.'
        else if (turns > 1)
          '$turns turns are still running, and each agent stops once its '
              'turn ends.',
      ].join(' ');
      final cancel = Button(
        label: 'Cancel',
        tall: phone,
        small: false,
        onPressed: () {
          if (!press.reaches()) return;
          unawaited(
            ref
                .read(pauseAllAsksProvider.notifier)
                .resumeAll(_heldIds(ref.read(pauseAllProvider))),
          );
          onClose();
        },
      );
      final now = Button(
        label: 'Pause now',
        firstClickOnly: true,
        glyph: Glyphs.pause,
        look: ButtonLook.danger,
        tall: phone,
        onPressed: asked.hurried
            ? null
            : () => ref.read(pauseAllAsksProvider.notifier).now(),
      );
      return (
        title: 'Pausing all',
        intro: words,
        body: tree(rows, PausingRowSays.pause),
        foot: FootButtons(apart: true, children: [cancel, now]),
      );
    }

    _Part resumingPart() {
      final rows = all.counted;
      final close = Button(
        label: 'Close',
        tall: phone,
        small: false,
        onPressed: onClose,
      );
      return (
        title: 'Resuming all',
        intro:
            '${agentsInChats(rows.length, listedChats(rows).length)}, '
            'each coming back on its session.',
        body: tree(rows, PausingRowSays.back),
        foot: Align(alignment: Alignment.centerLeft, child: close),
      );
    }

    _Part interruptedPart() {
      final resume = Button(
        label: 'Resume all now',
        look: ButtonLook.ink,
        tall: phone,
        onPressed: () {
          if (!press.reaches()) return;
          unawaited(
            ref.read(backendProvider).resumeAllInterrupted().catchError((
              Object error,
              StackTrace stack,
            ) {
              press.failed(error, stack, 'while resuming the interrupted');
              return const <ChatId>[];
            }),
          );
        },
      );
      final count = agentsInChats(
        interrupted.length,
        listedChats(interrupted).length,
      );
      return (
        title: 'Interrupted',
        // Each that a usage limit holds resumes at its reset, or as it
        // moves (A165; the limits page's `#wait`).
        intro: interrupted.every((chat) => chat.limitWait != null)
            ? '$count. Each resumes automatically as its limit resets.'
            : '$count. Ruddr tries each again automatically.',
        body: [
          for (final (index, (cause, answered, chats)) in _byCause(
            interrupted,
            agents,
          ).indexed) ...[
            if (index > 0) line(),
            // Its limit's question, answered for you (S182).
            head(cause, note: answered ? answeredLimitNote : null),
            for (final (at, chat) in chats.indexed)
              Padding(
                padding: EdgeInsets.only(top: at > 0 ? _rowGap : 0),
                child: PausingRow(chat: chat, says: PausingRowSays.nextTry),
              ),
          ],
        ],
        // Only while some chat it lists would go on with it: a resume
        // would only meet a usage limit again (S219, A165; the limits
        // page's `#wait`, pin 4), or a model its plan leaves out (A348).
        foot: interrupted.every((chat) => chat.resumeAllPasses)
            ? null
            : FootButtons(children: [resume]),
      );
    }

    _Part olderVersionPart() {
      final update = Button(
        label: 'Update all now',
        look: ButtonLook.ink,
        tall: phone,
        onPressed: () {
          if (!press.reaches()) return;
          unawaited(
            ref.read(backendProvider).updateAll().catchError((
              Object error,
              StackTrace stack,
            ) {
              press.failed(error, stack, 'while updating the agents');
              return const <ChatId>[];
            }),
          );
        },
      );
      final count = agentsInChats(older.length, listedChats(older).length);
      return (
        title: 'On an older version',
        intro:
            '$count. Each moves to the version installed with its next '
            'message.',
        body: [
          for (final (index, (kind, newer, chats)) in _byVersion(
            older,
            agents,
          ).indexed) ...[
            if (index > 0) line(),
            head(agents.of(kind).program, note: '$newer installed'),
            for (final (at, chat) in chats.indexed)
              Padding(
                padding: EdgeInsets.only(top: at > 0 ? _rowGap : 0),
                child: PausingRow(chat: chat, says: PausingRowSays.version),
              ),
          ],
        ],
        foot: FootButtons(children: [update]),
      );
    }

    final shown = [
      if (pausing) PauseAllPart.pausing,
      if (resuming) PauseAllPart.resuming,
      // What it asks stands alone.
      if (interrupted.isNotEmpty && !asking) PauseAllPart.interrupted,
    ];
    // The part it opened at first; the agents on an older version last,
    // while it shows another.
    final parts = [
      ...shown.where((part) => part == at),
      ...shown.where((part) => part != at),
      // While its server stops each agent at its step, none of them is
      // listed: each comes back on the version installed.
      if (shown.isNotEmpty &&
          older.isNotEmpty &&
          !steps &&
          (told == null || all.step == PauseAllStep.none))
        PauseAllPart.olderVersion,
    ];
    const padding = EdgeInsets.fromLTRB(18, 16, 18, 16);
    Widget column(List<Widget> children) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    List<Widget> drawn({required bool first}) => [
      for (final (index, part) in parts.indexed)
        ...switch (part) {
          // Its steps draw it.
          PauseAllPart.asking || PauseAllPart.pausing => pausingPart(),
          PauseAllPart.resuming => resumingPart(),
          PauseAllPart.interrupted => interruptedPart(),
          PauseAllPart.olderVersion => olderVersionPart(),
        }.drawn(
          first: first && index == 0,
          titleStyle: title(),
          introStyle: intro,
          // Only the first part's rows take the sheet's scroll.
          scroll: first && index == 0 ? Popover.scrollOf(context) : null,
          phone: phone,
        ),
    ];
    // Its steps stay drawn as the sheet goes away with nothing else on it.
    if (told != null && (steps || opensAtSteps && cleared)) {
      const inset = PauseSteps.inset;
      return SheetPanel(
        width: width,
        // Its working faces' rings reach into its sides.
        padding: padding - inset,
        phoneSides: SheetSizes.side - inset.left,
        child: column([
          Flexible(
            child: PauseSteps(
              told: told,
              asking: asking,
              untold: !seen.value,
              going: !steps,
              onClose: onClose,
              onPull: ({required compactFirst}) async {
                if (answered.value) return null;
                // It stays, and says why, as every question does.
                if (press.why case final why?) return why;
                // It goes on to Pausing all in the frame you click.
                answered.value = true;
                final pull = await onPull(compactFirst: compactFirst);
                if (!context.mounted) return null;
                switch (pull.pulled) {
                  case PauseAllPulled.taken:
                    return null;
                  case PauseAllPulled.refused:
                    onClose();
                    return null;
                  case PauseAllPulled.lost:
                    // Asked again, unless the rows say it was pulled.
                    answered.value = false;
                    return pull.why;
                }
              },
              scroll: Popover.scrollOf(context),
            ),
          ),
          if (parts.isNotEmpty)
            Flexible(
              child: Padding(
                padding: inset,
                child: column(drawn(first: false)),
              ),
            ),
        ]),
      );
    }
    return SheetPanel(
      width: width,
      padding: padding,
      child: column(drawn(first: true)),
    );
  }
}

/// What the Interrupted part says beside a usage limit's cause once Ruddr
/// answered its question for its agents (S182; design page 29, pin 3).
const answeredLimitNote = 'answered: wait, then resume';

/// [chats], the interrupted, by cause, in its words with its agent's name
/// as [agents] give it, as "Claude is at capacity", or those a usage limit
/// holds by their limit and their wait ([limitHead]; A165), and whether
/// Ruddr answered their limit's question (S182), those it answered apart
/// from those it didn't, which a limit's wait never says, and a model its
/// plan leaves out by its model (A348): a lost connection first, then
/// capacity, a usage limit, the login, a model not in its plan and any
/// other, the answered after the others of their cause, and in each the
/// oldest chat first.
List<(String, bool, List<Chat>)> _byCause(List<Chat> chats, Agents agents) {
  final groups = <(InterruptionCause, String, bool), List<Chat>>{};
  for (final chat in chats) {
    final interruption = chat.interrupted!;
    final cause = interruption.cause;
    final key = switch (chat.limitWait) {
      // One limit and one wait, by its own head, with no answer's note
      // (A165; the limits page's `#wait`, pin 3).
      final wait? => (
        cause,
        limitHead(wait, agents.of(chat.kind), runsOn: chat.subscription),
        false,
      ),
      // A model its plan leaves out heads its own, by its name (A348).
      null => (
        cause,
        interruptionCause(
          cause,
          agents.of(chat.kind),
          model: interruption.model,
        ),
        interruption.answered,
      ),
    };
    (groups[key] ??= []).add(chat);
  }
  final ordered = groups.entries.toList()
    ..sort((a, b) {
      final ranked = a.key.$1.index.compareTo(b.key.$1.index);
      if (ranked != 0) return ranked;
      final words = a.key.$2.compareTo(b.key.$2);
      if (words != 0) return words;
      return (a.key.$3 ? 1 : 0).compareTo(b.key.$3 ? 1 : 0);
    });
  return [
    for (final MapEntry(:key, :value) in ordered)
      (key.$2, key.$3, value..sort((a, b) => a.id.value.compareTo(b.id.value))),
  ];
}

/// [chats], those on an older version, by the program their agents run and
/// the version installed that they move to, in the order [agents] list
/// them: Claude Code first, then Codex, and in each the oldest chat first.
List<(AgentKind, String, List<Chat>)> _byVersion(
  List<Chat> chats,
  Agents agents,
) {
  final groups = <(AgentKind, String), List<Chat>>{};
  for (final chat in chats) {
    (groups[(chat.kind, chat.agentVersion!.newer!)] ??= []).add(chat);
  }
  final ordered = groups.entries.toList()
    ..sort((a, b) {
      final ranked = agents.rankOf(a.key.$1).compareTo(agents.rankOf(b.key.$1));
      return ranked != 0 ? ranked : a.key.$2.compareTo(b.key.$2);
    });
  return [
    for (final MapEntry(:key, :value) in ordered)
      (key.$1, key.$2, value..sort((a, b) => a.id.value.compareTo(b.id.value))),
  ];
}

/// The room between two chats' rows on Pause all's sheet, and between a
/// group's head and its first row.
const _rowGap = 6.0;

/// A part of Pause all's panel: its title over its intro, its rows, which
/// scroll, and its foot.
typedef _Part = ({String title, String intro, List<Widget> body, Widget? foot});

extension on _Part {
  /// Its pieces in the panel's column, apart from the part above it unless
  /// [first]; its rows take [scroll], and fade at their foot on the
  /// [phone] (A96).
  List<Widget> drawn({
    required bool first,
    required TextStyle titleStyle,
    required TextStyle introStyle,
    required ScrollController? scroll,
    required bool phone,
  }) => [
    if (!first) const SizedBox(height: 22),
    if (first) ...[
      RouteTitle(child: Text(title, style: titleStyle)),
      const SheetUnreached(),
    ] else
      Text(title, style: titleStyle),
    const SizedBox(height: 2),
    Text(intro, style: introStyle),
    const SizedBox(height: 10 - Avatar.reach),
    Flexible(
      child: SheetFade(
        on: phone,
        child: GlideScrollView(
          bars: foot == null ? BarsAt.head : BarsAt.both,
          controller: scroll,
          // The ring a face at work wears with the window away keeps its
          // room over the first row and under the last, where the scroll
          // cuts (A482).
          padding: const EdgeInsets.symmetric(vertical: Avatar.reach),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: body,
          ),
        ),
      ),
    ),
    if (foot case final foot?) ...[
      const SizedBox(height: 14 - Avatar.reach),
      foot,
    ],
  ];
}

/// [chats]' chats, those its coordinator's team doesn't hold, by project:
/// the projects in their own order, then any the app doesn't list, and in
/// each the oldest chat first (the owner's answer on A86, 7).
List<(String, List<Chat>)> chatsByProject(
  List<Chat> chats,
  List<Project> projects,
) {
  final order = {
    for (final (index, project) in projects.indexed) project.id: index,
  };
  final groups = <String, List<Chat>>{};
  for (final chat in listedChats(chats)) {
    (groups[chat.project] ??= []).add(chat);
  }
  int rank(List<Chat> group) => order[group.first.projectId] ?? projects.length;
  final ordered = groups.entries.toList()
    ..sort((a, b) {
      final ranked = rank(a.value).compareTo(rank(b.value));
      return ranked != 0 ? ranked : a.key.compareTo(b.key);
    });
  return [
    for (final MapEntry(:key, :value) in ordered)
      (key, value..sort((a, b) => a.id.value.compareTo(b.id.value))),
  ];
}

/// What a [PausingRow] says after its agent's name.
enum PausingRowSays {
  /// The step its pause is at, then how long its session has run.
  pause,

  /// Whether its agent is back from Resume all, Coming back until its
  /// terminal joins, then ✓ Back ([cameBack]), then how long its session
  /// has run (return/p1 A).
  back,

  /// Its interruption's next try ([nextTryWords]), as the panel's
  /// Interrupted part says it (S146).
  nextTry,

  /// The version its agent runs, and that it updates with its next message,
  /// as the panel's part on an older version says it (A128, L730).
  version,
}

/// An agent's row on Pause all's sheet (app.css's `.ptree .pt-r`): its
/// avatar and its name, a chat's in bold with its project, or a member's
/// in its team; then what it [says].
class PausingRow extends HookConsumerWidget {
  const PausingRow({
    super.key,
    required this.chat,
    this.coordinator,
    this.says = PausingRowSays.pause,
  });

  final Chat chat;

  /// Its chat's coordinator, when it is a member.
  final Chat? coordinator;

  /// What it says after its name.
  final PausingRowSays says;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final coordinator = this.coordinator;
    final since = chat.sessionSince;
    // A usage limit's wait says when it resumes ([limitWaitChange]).
    final wait = says == PausingRowSays.nextTry ? chat.limitWait : null;
    // A chat a limit holds, in a wait or a move waiting to try again, can
    // go on at once, as after a plan's change no reading shows (S219's
    // ruling 5; A165): its Resume tries it alone, which Resume all now
    // leaves out.
    final resumes = says == PausingRowSays.nextTry && chat.heldByLimit;
    final press = ref.watch(pcPressProvider);
    // Its next try's words change as its day does, a restart's "resumes at
    // Sat 00:01" reading "resumes at 00:01" from midnight (A180), and once
    // its minute is over, as its row and the bar's do
    // ([interruptionWordsChange]).
    final next = says == PausingRowSays.nextTry ? chat.interrupted : null;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => wait != null
          ? limitWaitChange(wait, now)
          : next != null
          ? interruptionWordsChange(next, now)
          : since == null
          ? null
          : ranLabelChanges(since, now),
    );
    final muted = TextStyle(color: palette.ink3);
    // A next try or a version takes its own words, with no session's time.
    final own =
        says == PausingRowSays.nextTry || says == PausingRowSays.version;
    // Words after a check, as a step that's done: Stopped, or Back.
    Widget checked(String words) => WholeLine(
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '✓',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: palette.positive,
              ),
            ),
            const WidgetSpan(child: SizedBox(width: 6)),
            TextSpan(text: words),
          ],
        ),
      ),
    );
    final Widget step = switch (chat) {
      // When a usage limit's wait resumes (A165): "resumes 11:01".
      _ when wait != null => Text(
        limitWaitWhen(wait, now, hours) ?? '',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: muted,
      ),
      Chat(interrupted: final interruption?)
          when says == PausingRowSays.nextTry =>
        WholeLine(
          child: Text(
            nextTryWords(interruption, now, hours) ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
        ),
      Chat(agentVersion: AgentVersion(:final runs?))
          when says == PausingRowSays.version =>
        WholeLine(
          child: Text(
            '$runs · updates with its next message',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
        ),
      // Its step cross-fades as its agent comes back (return/p1 A).
      _ when says == PausingRowSays.back => CrossFade(
        alignment: Alignment.centerRight,
        child: cameBack(chat)
            ? KeyedSubtree(key: const ValueKey(true), child: checked('Back'))
            : KeyedSubtree(
                key: const ValueKey(false),
                child: Text.rich(
                  TextSpan(
                    children: [
                      // A ring open on its right (design page 95's
                      // `.stp.cb`), still, as nothing it asked for turns.
                      AmongWords(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 7),
                          child: RotatedBox(
                            quarterTurns: 1,
                            child: TurningRing(
                              size: 7,
                              ring: palette.ink4,
                              lead: const Color(0x00000000),
                              turning: false,
                            ),
                          ),
                        ),
                      ),
                      const TextSpan(text: 'Coming back'),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
              ),
      ),
      Chat(paused: true) => checked('Stopped'),
      Chat(:final underway?) => Text(
        underwayLabel(underway, chat.context),
        style: muted,
      ),
      _ => const SizedBox.shrink(),
    };
    // A member is named by its name in its team, wherever its row stands,
    // a chat of its own by its title (L212).
    final named = teamNameOf(chat, coordinator);
    final name = Text.rich(
      coordinator != null
          ? TextSpan(text: named)
          : TextSpan(
              children: [
                TextSpan(
                  text: named,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: palette.ink,
                  ),
                ),
                if (chat.project.isNotEmpty)
                  TextSpan(text: ' · ${chat.project}', style: muted),
              ],
            ),
    );
    return TreeRowFrame(
      chat: chat,
      member: coordinator != null,
      height: coordinator != null ? 22 : 26,
      hangFrom: 6,
      ring: palette.surface,
      children: [
        // The step takes at most half the room it shares with the name, so
        // that a member's name stays whole beside a long step on the
        // phone's sheet, at its sides' 20 px (L128), the step's words ending
        // short first. A next try takes the room it needs, its time whole,
        // and the name ends short first, with no session's time after it;
        // so does a version (A128).
        Expanded(
          child: LayoutBuilder(
            builder: (context, room) => Row(
              children: [
                Expanded(child: name),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: own ? room.maxWidth * 3 / 4 : room.maxWidth / 2,
                  ),
                  child: step,
                ),
              ],
            ),
          ),
        ),
        if (resumes) ...[
          const SizedBox(width: 6),
          IconButtonGhost(
            glyph: Glyphs.resume,
            label: _resumeNow,
            onPressed: () {
              if (!press.reaches()) return;
              unawaited(
                ref.read(backendProvider).resumeInterrupted(chat.id).catchError(
                  (Object error, StackTrace stack) {
                    press.failed(error, stack, 'while resuming a held agent');
                  },
                ),
              );
            },
          ),
        ],
        if (!own) ...[
          const SizedBox(width: 10),
          SizedBox(
            // As wide as its time grows with the phone's text.
            width: 56 * TextSize.times(context, 11.5),
            child: Text(
              since == null ? '' : ranLabel(since, now),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 11.5,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: palette.ink3,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// What a held row's Resume says, in its tip and to screen readers.
const _resumeNow = 'Resume now: it tries at once';

/// The line over the composer of a chat Pause all holds, once its agent
/// paused (the shell page, paused, its pin 3): it paused with everything
/// else, and Resume this chat brings it back alone, as its header's Resume
/// does, off while it resumes.
class PausedWithAll extends HookConsumerWidget {
  const PausedWithAll({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // Your Resume on its way shows on the row ([resuming]; A426).
    final resuming =
        useDrawn(
          ref,
          drawnOf(
            chat,
            // As it was, while it goes as the chat resumes.
            (chat) => chat.inPauseAll && chat.paused
                ? (resuming: chat.resuming)
                : null,
          ),
        )?.resuming ??
        false;
    return Row(
      spacing: 8,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.ink4,
            shape: BoxShape.circle,
          ),
          child: const SizedBox.square(dimension: 6),
        ),
        Flexible(
          child: Text(
            'Paused with everything else.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          ),
        ),
        Button(
          label: 'Resume this chat',
          small: true,
          onPressed: resuming
              ? null
              : () => ref.read(chatActionsProvider).resume(chat),
        ),
      ],
    );
  }
}
