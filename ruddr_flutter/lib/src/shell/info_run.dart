import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderMetaData, RendererBinding;
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/clock.dart';
import '../backend/wire.dart' show colourOfHex;
import '../model/agents.dart' show AgentDescriptor;
import '../model/background_opened.dart' show CallRun, RunEnding;
import '../model/chat.dart';
import '../model/chat_find.dart' show FoundItem;
import '../model/count_label.dart';
import '../model/goals.dart';
import '../model/project.dart' show ProjectPalette;
import '../model/state.dart';
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/fold.dart';
import '../widgets/found_words.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/line_box.dart';
import '../widgets/middle_cut.dart';
import '../widgets/path_tip.dart';
import '../widgets/popover.dart'
    show MenuItem, MenuPanel, Popover, RightClickMenu;
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_line.dart';
import 'chat_draws.dart';
import 'chat_models.dart';
import 'context_donut.dart' show compactionWords;
import 'decision_card.dart';
import 'decisions_state.dart' show sidePanelProvider;
import 'page_card.dart';
import 'project_menu.dart' show ProjectSwatch;
import 'file_place.dart';
import 'history_wait.dart';
import 'in_background.dart' show endedRunOf, usedAndTimeLabel;
import 'interrupted.dart'
    show
        limitWaitChange,
        limitWaitSays,
        limitWindowWords,
        minuteOver,
        resumingLabel;
import 'kept_views.dart' show ChatVisit;
import 'live_line.dart' show Elapsed;
import 'margin.dart' show CardClicks, OwnClick;
import 'message_text.dart';
import 'named_files.dart' show namedFileProvider, saidIn;
import 'on_its_way.dart';
import 'open_chat.dart';
import 'run_now_line.dart' show encryptedLabel, runEndingLabel, tookOf;
import 'time.dart'
    show
        Hours,
        hourLabel,
        spanLabel,
        stampLabel,
        stampLabelChanges,
        tryLabel,
        tryLabelChanges,
        useTime;
import '../widgets/tip.dart';
import 'trail.dart' show PlaceHere;
import 'written_by.dart';

/// How many lines a run shows open: its last four.
const openLines = 4;

/// A run of information lines (shell.md, *Information lines pass by*). It
/// rests collapsed into its last line, or its last that is no compaction
/// ([Run.lead]), which opens it, each time its chat opens ([ChatVisit];
/// A396). Open, it shows its last four, with ⋯ above for the rest, and how
/// many they are, which shows them all; and it closes again from its lines,
/// what they opened folding away. While its lines arrive, it lies folded into
/// the live line under it, which alone says what the agent does: a click on
/// that line opens it ([toggle]) and folds it back. Open, it stays open as
/// they arrive and after they stop, until you fold it (chat.md, *The live run
/// opens too*); folded, it rests in that line once they stop.
class InfoRun extends StatefulWidget {
  const InfoRun({
    super.key,
    required this.run,
    required this.chat,
    this.live = false,
    this.toggle,
    this.gap = 0,
  });

  final Run run;

  /// The chat it is in, of which each line reads what it draws
  /// ([_LineDraws]).
  final ChatId chat;

  /// Whether its lines are arriving: it ends the thread while the agent
  /// works, over the live line.
  final bool live;

  /// What tells it of each click on the live line under it, which opens it
  /// while its lines arrive, or folds it back.
  final Listenable? toggle;

  /// The room over it in the thread, which folds with it into the live line.
  final double gap;

  @override
  State<InfoRun> createState() => _InfoRunState();
}

class _InfoRunState extends State<InfoRun> with SingleTickerProviderStateMixin {
  /// Whether you opened it: from its last line, or from the live line while
  /// its lines arrive.
  var _open = false;

  /// Whether you asked for all of it.
  var _all = false;

  /// Whether the click that ends now landed on a part of a line that takes
  /// its own click, as words opened whole, which fold alone (A344).
  var _ownClick = false;

  /// Whether a click at [position], in the window, lands on a part of one
  /// of its lines that takes its own click ([OwnClick]), past which, in the
  /// run's own lines, nothing is.
  bool _ownClickAt(Offset position) {
    final hit = HitTestResult();
    RendererBinding.instance.hitTestInView(
      hit,
      position,
      View.of(context).viewId,
    );
    for (final entry in hit.path) {
      switch (entry.target) {
        case RenderMetaData(:final metaData) when identical(metaData, this):
          return false;
        case RenderMetaData(:final metaData)
            when identical(metaData, OwnClick.mark):
          return true;
      }
    }
    return false;
  }

  /// How far its frame, the line down its side, has come in.
  late final _frame = AnimationController(
    vsync: this,
    value: _expanded ? 1 : 0,
  );
  late final _framing = Motion.curved(_frame);

  /// Whether it shows more than its last line.
  bool get _expanded => _open && widget.run.count > 1;

  /// Whether it lies folded into the live line: its lines arrive, and you
  /// haven't opened it.
  bool get _folded => widget.live && !_open;

  @override
  void initState() {
    super.initState();
    widget.toggle?.addListener(_toggled);
  }

  /// The visits of its chat's view it stands in ([ChatVisit]).
  ValueListenable<int>? _visits;

  /// How many times a visit folded it, which its fold is keyed by: folded
  /// so, it stands at once as a fold first built does, nothing of what was
  /// open in it laid out or moving as the view comes, its live run's lines
  /// none of it either while they arrive (A396).
  var _visitsFolded = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _frame.duration = Motion.of(context).medium;
    final visits = ChatVisit.of(context);
    if (!identical(visits, _visits)) {
      _visits?.removeListener(_visited);
      _visits = visits?..addListener(_visited);
    }
    // One of its lines the chat's Find took you to opens all of it, for the
    // words found to show (A550).
    final found = FoundScope.onOf(context);
    if (found != _found) {
      _found = found;
      if (found != null && _holds(found)) {
        _open = true;
        _all = true;
        _frameIt();
      }
    }
  }

  /// What the chat's Find last had you on.
  FoundItem? _found;

  /// Whether [found] is one of its lines, or of those a rest among them
  /// stands for.
  bool _holds(FoundItem found) => widget.run.lines.any(
    (line) => line is RunRest
        ? restHolds(line, found, end: _lineAfter(widget.run.lines, line))
        : line.id == found.itemId,
  );

  @override
  void didUpdateWidget(InfoRun oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.toggle != oldWidget.toggle) {
      oldWidget.toggle?.removeListener(_toggled);
      widget.toggle?.addListener(_toggled);
    }
    if (widget.live && !oldWidget.live) {
      // Its lines arrive now: it folds into the live line, and rests in its
      // last line once they stop.
      _open = false;
      _all = false;
    }
    _frameIt();
  }

  /// Opens it from the live line, or folds it back, while its lines arrive.
  void _toggled() {
    if (!widget.live) return;
    setState(() {
      _open = !_open;
      _all = false;
      _frameIt();
    });
  }

  /// Frames it as it's open, or takes its frame away, over the motion's
  /// time as it starts, none in a frame that moves nothing (L191).
  void _frameIt() {
    _frame.duration = Motion.of(context).medium;
    if (_expanded) {
      _frame.forward();
    } else {
      _frame.reverse();
    }
  }

  @override
  void dispose() {
    widget.toggle?.removeListener(_toggled);
    _visits?.removeListener(_visited);
    _framing.dispose();
    _frame.dispose();
    super.dispose();
  }

  /// Its chat opens again, its view kept as it stood (A131): it rests folded,
  /// whatever was opened of it before, nothing moving as the view comes (A396).
  /// One that rests so already builds nothing (A811).
  void _visited() {
    if (!_open && !_all) return;
    setState(() {
      _open = false;
      _all = false;
      _frame.value = 0;
      _visitsFolded++;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Folded into the live line, the room over it with it, it opens from
    // that line and folds back into it, keeping its foot on it (motion.md).
    return Fold(
      key: ValueKey(_visitsFolded),
      cutsOpen: false,
      child: _folded ? null : _framed(context),
    );
  }

  /// Its lines, in their frame once it is open, under the room over it.
  /// A rest among them (A170) counts as the lines it stands for, and reads
  /// them as the run shows them all ([_RestLines]).
  Widget _framed(BuildContext context) {
    final lines = widget.run.lines;
    final count = widget.run.count;
    final expanded = _expanded;
    // Open, its last four lines, each rest among them counting as the
    // lines it stands for, from its last (A396): a rest shows as many of
    // its own last lines as the four still take, wherever it stands, as
    // where a thread line dated among a run's lines, or a line Ruddr adds
    // there, leaves a rest at the end of the lines it holds, or between.
    // Each line comes with how many of its last lines a rest shows: all of
    // them where null.
    final open = <(ThreadItem, int?)>[];
    var room = openLines;
    for (final line in lines.reversed) {
      if (room == 0) break;
      final takes = line is RunRest ? math.min(room, line.count) : 1;
      open.insert(0, (line, takes));
      room -= takes;
    }
    final shown = switch ((expanded, _all)) {
      (false, _) => [(widget.run.lead, 1)],
      (true, true) => [for (final line in lines) (line, null)],
      (true, false) => open,
    };
    final shownCount = switch ((expanded, _all)) {
      (false, _) => 1,
      (true, true) => count,
      (true, false) => openLines - room,
    };
    final resting = !expanded && count > 1;
    // The run opens and closes from its lines. The column stays put either
    // way, so that its lines fold and open as the run does.
    final toggles = count > 1;
    final column = _Taps(
      taps: toggles,
      open: expanded,
      // Each of its lines can be a button of its own, so open it says how many
      // it holds; folded, it's its last one.
      says: expanded ? countLabel(count, 'step') : null,
      child: MouseRegion(
        cursor: toggles ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // A click on a part that takes its own click is that part's
          // alone, as words opened whole are: it leaves the run as it is.
          onTapUp: toggles
              ? (details) => _ownClick = _ownClickAt(details.globalPosition)
              : null,
          onTap: toggles
              ? () {
                  if (_ownClick) {
                    _ownClick = false;
                    return;
                  }
                  setState(() {
                    _open = !_open;
                    _all = false;
                    _frameIt();
                  });
                }
              : null,
          child: MetaData(
            metaData: this,
            behavior: HitTestBehavior.translucent,
            child: GlideColumn(
              gap: 5,
              children: [
                if (expanded && !_all && shownCount < count)
                  _Rest(
                    key: const ValueKey(_Rest),
                    count: count - shownCount,
                    onTap: () => setState(() {
                      _open = true;
                      _all = true;
                      _frameIt();
                    }),
                  ),
                for (final (line, last) in shown)
                  if (line is RunRest)
                    // Folded, the run rests in its last line, the rest's
                    // last (A396); open, the rest's last lines the four
                    // take; all of it, the whole.
                    _RestLines(
                      key: ValueKey(line.id),
                      rest: line,
                      after: _lineAfter(lines, line),
                      chat: widget.chat,
                      last: last,
                      resting: resting,
                    )
                  else
                    InfoLine(
                      key: ValueKey(line.id),
                      item: line,
                      chat: widget.chat,
                      resting: resting,
                    ),
              ],
            ),
          ),
        ),
      ),
    );
    final line = Palette.of(context).line2;
    return Padding(
      padding: EdgeInsets.only(top: widget.gap),
      child: AnimatedBuilder(
        animation: _framing,
        builder: (context, column) {
          final shown = _framing.value;
          return CustomPaint(
            painter: _Side(line.withValues(alpha: line.a * shown)),
            // Its frame takes room above and beside its lines only, so that
            // nothing under them changes height and they keep their foot in
            // the thread (motion.md). Open, it sits 4 px closer to what
            // follows than app.css's `.info-run`.
            child: Padding(
              padding: EdgeInsets.fromLTRB(12 * shown, 4 * shown, 0, 0),
              child: column,
            ),
          );
        },
        child: column,
      ),
    );
  }
}

/// What the line of a pick that came to apply says (picker.md): `Opus ·
/// high from here`.
String runsOnLabel(RunsOn runsOn) => '${runsOn.label} from here';

/// What the line of a chat's move to another agent says (A458; design page
/// 112's `#chat-sent`), each agent by its name, [to] drawn as code:
/// `Switched from Claude to Codex`.
String agentSwitchLabel(String from, String to) => 'Switched from $from to $to';

/// What follows it: what [to] runs on, `· sol, high`; null where it isn't
/// known.
String? agentSwitchDetail(AgentSwitch change) => switch (change.runsOn) {
  final runsOn? => '· ${runsOn.words}',
  null => null,
};

/// What a line of a chat's subscription says (S204, S221, A165, A166;
/// subscriptions.md, *The switch, at the limit*, *Pin a subscription*), its
/// agent by its name, [agent] (A147), the subscription drawn as code
/// ([subscriptionCode]): "Claude's usage limit ran out on Second"; "Pinned
/// to Second subscription", "Unpinned from Second subscription"; "Moves to
/// Main subscription at its next rest"; what a limit's hold waits for, as
/// the chat's row says it ([limitWaitSays]): "Waits for Second's 5 hours",
/// "No subscription has usage left"; where its subscription went from under
/// the chat (S779), "The subscription Second was removed. This chat runs on
/// Main from its next start.", or "Claude didn't accept Second's sign-in. Add
/// the subscription again." before where it runs next, which isn't said while
/// a limit holds the chat; else "Switched session to Second subscription".
String subscriptionLabel(SubscriptionChange change, String agent) =>
    switch (change) {
      SubscriptionChange(:final went?, :final subscription) => [
        switch (went) {
          SubscriptionWent.removed =>
            'The subscription $subscription was removed.',
          SubscriptionWent.refused =>
            "$agent didn't accept $subscription's sign-in. Add the "
                'subscription again.',
        },
        if (change.runsNextOn case final next?)
          'This chat runs on $next from its next start.',
      ].join(' '),
      SubscriptionChange(ranOut: true, :final subscription) =>
        "$agent's usage limit ran out on $subscription",
      SubscriptionChange(pinned: true, :final subscription) =>
        'Pinned to $subscription subscription',
      SubscriptionChange(pinned: false, :final subscription) =>
        'Unpinned from $subscription subscription',
      SubscriptionChange(picked: true, :final subscription) =>
        'Moves to $subscription subscription at its next rest',
      SubscriptionChange(
        :final waitsFor?,
        :final subscription,
        :final window,
        :final model,
      ) =>
        limitWaitSays(waitsFor, on: subscription, window: window, model: model),
      SubscriptionChange(:final subscription) =>
        'Switched session to $subscription subscription',
    };

/// The part of [change]'s words drawn as code: its subscription, which a
/// wait for room doesn't name.
String? subscriptionCode(SubscriptionChange change) =>
    change.waitsFor == LimitWait.room ? null : change.subscription;

/// What [change]'s line is drawn with: for a limit, the mark of [agent],
/// whose limit it names, as the status bar draws it ([agentMarkOf]; the
/// owner, 2026-12-07, L368); a pin for a pin and an unpin, the clock for a
/// wait, else the two arrows of a move (the limits page's `#desk` and
/// `#pin`).
GlyphData subscriptionGlyph(SubscriptionChange change, AgentDescriptor agent) =>
    switch (change) {
      SubscriptionChange(ranOut: true) => agentMarkOf(agent),
      SubscriptionChange(pinned: _?) => Glyphs.pinTo,
      SubscriptionChange(waitsFor: _?) => Glyphs.clock,
      _ => Glyphs.swap,
    };

/// What follows [change]'s words at [now], after a middle dot: which window
/// of a limit ran out and when it resets, "· its 5 hours · resets 11:00",
/// either alone when the other isn't known; who pinned or picked, and when,
/// "· by you, 11:12", a member's coordinator by [coordinator], its chat's
/// name (L539); when a wait resumes, as of when it was decided, "·
/// resumes at 11:01", or for room "· waits until Sun 01:01", and "·
/// Resuming…" once that minute is over while it still holds its chat, in
/// [wait] (L619); what a switch came back on, "· Opus, high"; null for none
/// known.
String? subscriptionDetail(
  SubscriptionChange change,
  DateTime now,
  Hours hours, {
  String? coordinator,
  Interruption? wait,
}) {
  if (change.pinned != null || change.picked) {
    final who = switch (change.by) {
      null => 'you',
      'coordinator' => coordinator ?? 'its coordinator',
      final name => name,
    };
    final stamp = switch (stampLabel(change.at, now, hours)) {
      'Yesterday' => 'yesterday',
      final stamp => stamp,
    };
    return '· by $who, $stamp';
  }
  if (change.waitsFor case final waitsFor?) {
    return switch (change.goesOnAt) {
      final at? when _holds(change, wait) && minuteOver(at, now) =>
        '· $resumingLabel',
      final at? when waitsFor == LimitWait.room =>
        '· waits until ${tryLabel(at, change.at, hours)}',
      final at? => '· resumes at ${tryLabel(at, change.at, hours)}',
      null => null,
    };
  }
  if (change.ranOut) {
    final parts = [
      ?switch (limitWindowWords(change.window, model: change.model)) {
        final window? => 'its $window',
        null => null,
      },
      ?switch (change.resetsAt) {
        final at? => 'resets ${tryLabel(at, now, hours)}',
        null => null,
      },
    ];
    return parts.isEmpty ? null : '· ${parts.join(' · ')}';
  }
  return switch (change.runsOn) {
    final runsOn? => '· ${runsOn.model}, ${runsOn.effort}',
    null => null,
  };
}

/// Whether [change], a wait's line, is the one that holds its chat now, in
/// [wait]: it waits for the same, until the same minute, as the server keeps
/// the two (S855). A wait before it has a minute of its own.
bool _holds(SubscriptionChange change, Interruption? wait) =>
    wait != null &&
    change.goesOnAt != null &&
    change.goesOnAt == wait.resumesAt &&
    change.waitsFor == wait.waitsFor;

/// When [subscriptionDetail] of [change] next reads otherwise after [now]:
/// as its stamp does, for a pin or a pick; as its reset's time does, for a
/// limit; as its chat's [wait] does, for the line that holds it; never for
/// another wait's or a switch, whose words read no clock.
DateTime? subscriptionDetailChanges(
  SubscriptionChange change,
  DateTime now, {
  Interruption? wait,
}) => switch (change) {
  SubscriptionChange(pinned: _?) ||
  SubscriptionChange(picked: true) => stampLabelChanges(change.at, now),
  SubscriptionChange(waitsFor: _?) =>
    _holds(change, wait) ? limitWaitChange(wait, now) : null,
  SubscriptionChange(ranOut: true, :final resetsAt?) => tryLabelChanges(
    resetsAt,
    now,
  ),
  _ => null,
};

/// What the line where the agent moved onto a newer Claude Code or Codex
/// says (S147; agents.md, Onto a new Claude Code or Codex): `Now on Claude
/// Code 2.1.330`, or `Couldn't move to Claude Code 2.1.330` when it couldn't
/// come back on it, why after it ([newVersionDetail]).
String newVersionLabel(NewVersion item) => item.failure == null
    ? 'Now on ${item.onto}'
    : "Couldn't move to ${item.onto}";

/// What follows [item]'s words on its line (S147): why it couldn't come
/// back, as `· it ended before it was ready`; else when it came back, as a
/// pick's line has it.
String newVersionDetail(NewVersion item, DateTime now, Hours hours) =>
    switch (item.failure) {
      final failure? => '· $failure',
      null => stampLabel(item.at, now, hours),
    };

/// The line down an open run's side (app.css's `.info-run`).
class _Side extends CustomPainter {
  _Side(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, 1.5, size.height),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Side old) => old.color != color;
}

/// Whether [rest] stands for [found], what a chat's Find took you to, by its
/// time, [end] the run's line after the rest: the server reads a chat back
/// without its runs, so what it finds has no place in one (S758).
bool restHolds(RunRest rest, FoundItem found, {required ThreadItem? end}) =>
    !found.at.isBefore(rest.at) && !(end != null && found.at.isAfter(end.at));

/// The line of [lines], a run's, after [line]; none for its last.
ThreadItem? _lineAfter(List<ThreadItem> lines, ThreadItem line) =>
    lines.elementAtOrNull(lines.indexOf(line) + 1);

/// The lines a run's rest stands for (A170), as the run shows them all:
/// read from where it says, as a cut item's whole is ([runRestProvider]),
/// a page at a time (S598): the newest as it opens, and each before it
/// once their top stands less than two of the view's heights above it
/// ([historyScreensAhead]). They come in above those it shows, which stay
/// where they are, under its agent's face, as a view's history does
/// ([useHistoryFace]), which stands only where you reach their top before
/// they come ([historyFaceReach]). A page that fails says so where they'll
/// come, and its words read it again. Its [last] lines alone, as the run
/// folds into its last or opens on its four, take its newest page alone.
class _RestLines extends HookConsumerWidget {
  const _RestLines({
    super.key,
    required this.rest,
    required this.after,
    required this.chat,
    this.last,
    this.resting = false,
  });

  final RunRest rest;

  /// The run's line after it, where its lines end; null for none.
  final ThreadItem? after;

  final ChatId chat;

  /// How many of its lines it shows, its last: all of them while null.
  /// Its read stands in their place while it's on its way, and says why
  /// it failed, in one line (A396).
  final int? last;

  /// Whether the one line it shows is the run's, folded into it, as
  /// [InfoLine.resting] says.
  final bool resting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cursor = rest.wholeAt;
    final RestRead of = (
      chat: chat,
      run: rest.runId,
      from: rest.runAt,
      count: rest.count,
      firstId: rest.firstId,
      cursor: cursor ?? '',
      end: after?.id,
    );
    // What the chat's Find took you to among its lines, which it reads back
    // to (A550).
    final found = switch (FoundScope.onOf(context)) {
      final found? when restHolds(rest, found, end: after) => found.itemId,
      _ => null,
    };
    final read = cursor == null
        ? const RestLines(whole: true)
        : ref.watch(runRestProvider(of));
    void readOn() => ref.read(runRestProvider(of).notifier).readOn();
    final last = this.last;
    // Shown whole, it reads on as you near its top; its last lines alone
    // are on its newest page, and its read stands in their place while
    // it's on its way, in one line (A396).
    final whole = last == null;
    // Whether their top stands where the face stands for what's on its
    // way: as near the view's top as a view's history has it, or in sight.
    final near = useState(true);
    final scrollable = Scrollable.maybeOf(context);
    // Not while you hold the thread's thumb, as its own history doesn't.
    final held = ThumbHeld.of(context);
    // From what the frame laid out, after it: as the view scrolls, its
    // children stand where the frame after it lays them. Its newest page
    // as it shows, and, shown whole, each before it as you near its top;
    // none while you hold the thread's thumb.
    void look() {
      if (!context.mounted || cursor == null) return;
      final box = context.findRenderObject();
      final view = scrollable?.context.findRenderObject();
      if (box is! RenderBox ||
          !box.attached ||
          !box.hasSize ||
          view is! RenderBox ||
          !view.hasSize) {
        return;
      }
      final above =
          view.localToGlobal(Offset.zero).dy -
          box.localToGlobal(Offset.zero).dy;
      near.value = above < historyFaceReach;
      if (held?.value ?? false) return;
      final now = ref.read(runRestProvider(of));
      if (now.reading || now.whole || now.failed != null) return;
      if (now.lines.isEmpty ||
          (whole && above < historyScreensAhead * view.size.height) ||
          (found != null && now.lines.every((line) => line.id != found))) {
        readOn();
      }
    }

    // The listeners below, kept from the build they were added in, look as
    // the latest build says: shown whole or its last lines alone.
    final latest = useRef(look);
    latest.value = look;
    final looks = useRef(false);
    void lookAfterFrame() {
      if (looks.value) return;
      looks.value = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        looks.value = false;
        latest.value();
      });
    }

    final position = scrollable?.position;
    useEffect(() {
      position?.addListener(lookAfterFrame);
      return () => position?.removeListener(lookAfterFrame);
    }, [position]);
    // And as you let go of the thumb, where it went.
    useEffect(() {
      held?.addListener(lookAfterFrame);
      return () => held?.removeListener(lookAfterFrame);
    }, [held]);
    // And once what a page brought is laid out, or it's shown otherwise.
    useEffect(() {
      lookAfterFrame();
      return null;
    }, [read.lines.length, read.reading, whole, found]);
    final failed = read.failed;
    final face = useHistoryFace(
      chat: chat,
      wait: whole && read.reading && near.value ? HistoryWait.reading : null,
      failed: null,
      again: readOn,
      history: [for (final line in read.lines) line.id],
      middle: false,
    );
    final unread = rest.count - read.lines.length;
    final shown = switch (last) {
      null => read.lines,
      final last => read.lines.skip(math.max(0, read.lines.length - last)),
    };
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (failed != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: OnItsWayLine.failed(
                  ViewFailed.of(
                    "Couldn't read ${countLabel(unread, 'line')}",
                    failed,
                    again: readOn,
                  ),
                  chat: chat,
                ),
              ),
            if (!whole && !read.whole && read.lines.isEmpty && failed == null)
              OnItsWayLine(what: 'Reading the history', chat: chat),
            if (face.top case final top?)
              Padding(padding: const EdgeInsets.only(bottom: 5), child: top),
            GlideColumn(
              gap: 5,
              children: [
                for (final line in shown)
                  RisesIn(
                    key: ValueKey(line.id),
                    rise: face.risesBy(line.id) ?? kAlwaysCompleteAnimation,
                    child: InfoLine(
                      key: ValueKey(line.id),
                      item: line,
                      chat: chat,
                      resting: resting,
                    ),
                  ),
              ],
            ),
          ],
        ),
        Positioned.fill(child: face.leaving),
      ],
    );
  }
}

/// A part of a run that takes a tap while it [taps], [child]: a screen reader
/// hears it as a button and, where the tap opens it in its place and folds it
/// back, whether it's [open]; by what it [says], first, or by its words alone.
class _Taps extends StatelessWidget {
  const _Taps({
    this.taps = true,
    this.open,
    this.says,
    this.apart,
    required this.child,
  });

  final bool taps;
  final bool? open;
  final String? says;

  /// Whether it's a node of its own on the desktop too ([TouchTarget.apart]).
  final bool? apart;

  final Widget child;

  @override
  Widget build(BuildContext context) => TouchTarget(
    active: taps,
    apart: apart,
    child: Semantics(
      button: taps ? true : null,
      expanded: taps ? open : null,
      label: taps ? says : null,
      child: child,
    ),
  );
}

/// The ⋯ above the lines a run shows, standing for the rest, and how many
/// they are (app.css's `.info-fold`, the chat page's `9 more`).
class _Rest extends StatelessWidget {
  const _Rest({super.key, required this.count, required this.onTap});

  /// How many lines it stands for.
  final int count;

  /// Shows the rest.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return _Taps(
      child: Tip(
        tip: 'Show the rest',
        onPhone: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            // As tall as the page's count makes it, in the window's line.
            child: LineBox(
              fontSize: FontSizes.xs,
              child: Row(
                children: [
                  _withWords(
                    Glyph(Glyphs.chevronDown, size: 12, color: palette.ink4),
                  ),
                  const SizedBox(width: 6),
                  // The page's ⋯ at 15 px, drawn: the app's fonts have no
                  // such character.
                  _withWords(
                    CustomPaint(
                      size: const Size(16, 15),
                      painter: _Dots(palette.ink3),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$count more',
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// [mark] moved down with the count's words, which the app sets lower in
  /// their line than the page's browser does, so that each mark sits against
  /// the words where the page draws it (`.info-fold`).
  static Widget _withWords(Widget mark) =>
      Transform.translate(offset: const Offset(0, _wordsLower), child: mark);

  /// How much lower the app sets the count's words in their line than the
  /// page's browser, the same Geist in the same line.
  static const _wordsLower = 1.4;
}

/// Three dots down a 15 px line, where the page's ⋯ draws them.
class _Dots extends CustomPainter {
  _Dots(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final x in const [3.0, 8.0, 13.0]) {
      canvas.drawCircle(Offset(x, 7.7), 1, paint);
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.color != color;
}

/// An information line (app.css's `.info`) for [item]: its icon, what
/// happened, and its detail, on one muted line. A thinking line with words
/// to show opens them under it. A message from another agent leads with the
/// sender's face and the message's way in, From, the sender and its first
/// words, and opens the whole message under it (shell.md, *Messages from
/// other agents*). What the agent did with its team leads the same way
/// (the shell page's team state): Started and the member, which opens the
/// member's chat in place; To, the member and the message's first words,
/// with the way out, opening the whole message; or Made worktree and its
/// branch, which copies the worktree's path, with Copy the path as its tip
/// on the desktop. A call the agents' CLI refused says Not and why, and
/// opens the whole message it carried. A message it opens reads as its
/// Markdown, as a message on the page does, while the line quotes its first
/// line (shell.md, *Information lines pass by*). A call on a file says the
/// file's name, then its folder, and copies its whole path, which its tip
/// shows on the desktop (chat.md, *A file's line leads with its name*). An
/// artifact's line says its title, and opens it by its address, in the side
/// panel on the desktop and in a Chrome tab inside the app on the phone
/// (L52).
class InfoLine extends ConsumerStatefulWidget {
  const InfoLine({
    super.key,
    required this.item,
    required this.chat,
    this.resting = false,
    this.live = false,
  });

  final ThreadItem item;

  /// The chat it is in, of which each line reads what it draws
  /// ([_LineDraws]).
  final ChatId chat;

  /// Whether it stands for its whole run, which it opens: a chevron takes
  /// its icon's place, and what it opened folds away.
  final bool resting;

  /// Whether it is the call the live line names, where a click opens the
  /// run over that line (chat.md, *Thinking*, 7): it copies nothing, though
  /// a file's tip still shows its whole path on the desktop, and it draws no
  /// glyph for its kind, nor its tool's name: its command or its file alone
  /// (*Its next step*, 1).
  final bool live;

  @override
  ConsumerState<InfoLine> createState() => _InfoLineState();
}

/// What a run's line draws of its chat: its agent, which it names; the folder
/// a file's place is told from; and its face, which its words lead with, its
/// project's colours an agent's the app didn't start too.
typedef _LineDraws = ({
  AgentKind kind,
  String? folder,
  String seed,
  ProjectPalette palette,
});

_LineDraws _lineDrawsOf(Chat chat) => (
  kind: chat.kind,
  folder: chat.folder,
  seed: chat.avatarSeed,
  palette: chat.palette,
);

class _InfoLineState extends ConsumerState<InfoLine> {
  /// What it draws of its chat, as it was last once that's gone.
  _LineDraws? _read;
  _LineDraws get _chat => _read!;

  /// Whether what it opens shows.
  var _unfolded = false;

  /// Whether the pointer is over it, on a line that copies.
  var _hovered = false;

  /// What the chat's Find last had you on.
  FoundItem? _found;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // One the chat's Find took you to opens whole, for the words found to
    // show (A550).
    final found = FoundScope.onOf(context);
    if (found == _found) return;
    _found = found;
    if (found?.itemId == widget.item.id && !widget.live) _unfolded = true;
  }

  @override
  void didUpdateWidget(InfoLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    // However its run comes to rest on it, what it opened folds away, as a
    // tap on it folds it.
    if (widget.resting && !oldWidget.resting) _unfolded = false;
  }

  @override
  Widget build(BuildContext context) {
    _read = ref.watch(drawnOf(widget.chat, _lineDrawsOf)) ?? _read;
    if (_read == null) return const SizedBox.shrink();
    final item = widget.item;
    // Open, one its chat's model holds cut reads whole as it comes, its cut
    // words standing meanwhile (S154).
    final whole = switch (item.wholeAt) {
      final at? when _unfolded =>
        ref.watch(wholeItemProvider((widget.chat, at))).value,
      _ => null,
    };
    // What opens under it: a thinking's words, another agent's message, the
    // agent's words in a turn you didn't start, a message this one sent, or
    // what a refused call carried.
    final words = switch (whole ?? item) {
      Thinking(:final text) ||
      FromAgent(:final text) ||
      AgentMessage(:final text) ||
      TeamCall(kind: TeamCallKind.sent, :final text) ||
      TeamCall(
        refusal: _?,
        :final text,
      ) when text.trim().isNotEmpty => text.trim(),
      _ => null,
    };
    final line = switch (item) {
      FromAgent() => _fromLine(item),
      AgentMessage() => _wordsLine(item),
      TeamCall() => _teamLine(item),
      HouseChange() => _houseLine(item),
      DecisionLine() => DecisionLineView(
        line: item,
        chat: widget.chat,
        resting: widget.resting,
      ),
      PageLine() => PageLineView(
        line: item,
        chat: widget.chat,
        resting: widget.resting,
      ),
      ToolCall() => _callLine(item),
      Compaction() => _compactionLine(item),
      // A goal's or a loop's step, by its own icon (design page 96, rules
      // 4 to 8), its run's chevron where it rests.
      Notice(:final goal?) when !widget.live => _goalLine(item, goal),
      // The live line names what the agent does in words alone, with no
      // glyph for their kind (L94), nor a tool's name (live-line/p1 A): a
      // change to its state keeps its words, Updated S24.
      _ => InfoLineRow(
        glyph: widget.resting
            ? Glyphs.chevronRight
            : widget.live
            ? null
            : _glyphOf(item),
        // Its agent the one that wrote it, above a move's line too (A458).
        what: _whatOf(
          item,
          ref.watch(agentProvider(WrittenBy.of(context) ?? _chat.kind)).name,
        ),
        // Open, its words read whole under it, and its line no longer
        // quotes them (A344).
        detail: item is Thinking && _unfolded
            ? null
            : _detailOf(item, _chat.folder),
      ),
    };
    // A member's start, or its fresh start (S178), opens its chat in place,
    // once the server tells which, a call that started a subagent, or wrote to
    // one, opens its run (A766), and an artifact's line opens it by its
    // address (L52).
    final VoidCallback? open = switch (item) {
      ToolCall(starts: CallRun(:final id)) =>
        () => ref
            .read(sidePanelProvider.notifier)
            .openRun(widget.chat, id, from: PlaceHere.of(context, ref)),
      TeamCall(
        kind: TeamCallKind.started || TeamCallKind.fresh,
        refusal: null,
        :final toChat?,
      )
          when words == null =>
        () => ref.read(openChatIdProvider.notifier).open(toChat),
      Artifact(:final url?) => () => openWebPage(
        context,
        ref,
        url,
        from: widget.chat,
      ),
      _ => null,
    };
    if (open != null) {
      final opens = !widget.resting && !widget.live;
      return _Taps(
        taps: opens,
        child: MouseRegion(
          cursor: opens ? SystemMouseCursors.click : MouseCursor.defer,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: opens ? open : null,
            child: line,
          ),
        ),
      );
    }
    // A worktree's line copies its path, which you open where you like, as
    // Copy hc attach copies its command (the owner, 2026-11-08). A file's
    // line opens the file beside the chat, once the server tells it's one
    // that Files reads, as a name in the agent's words does (A529), and its
    // menu copies its path; any other copies the path, which its tip shows
    // whole (chat.md, *A file's line leads with its name*).
    final file = _fileOf(item);
    final path = switch (item) {
      TeamCall(kind: TeamCallKind.worktree, refusal: null, :final path?) =>
        path,
      _ => file,
    };
    if (path != null) {
      final acts = !widget.resting && !widget.live;
      final desktop = FormFactor.of(context) != FormFactor.phone;
      final opens = file == null || !acts
          ? null
          : ref
                .watch(
                  namedFileProvider((
                    chat: widget.chat,
                    at: item.at,
                    words: file,
                  )),
                )
                ?.files
                .firstOrNull;
      void copy() => unawaited(Clipboard.setData(ClipboardData(text: path)));
      Widget acting = _Taps(
        taps: acts,
        // A line, whose menu is said of it from outside.
        apart: false,
        child: MouseRegion(
          cursor: acts ? SystemMouseCursors.click : MouseCursor.defer,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: switch (opens) {
              _ when !acts => null,
              final opens? =>
                () => ref
                    .read(sidePanelProvider.notifier)
                    .openNamed(widget.chat, opens),
              null => copy,
            },
            // On the desktop, a ground under the pointer, as a click acts.
            child: desktop
                ? InfoLineGround(on: acts && _hovered, child: line)
                : line,
          ),
        ),
      );
      if (file != null && acts) {
        acting = RightClickMenu(
          enabled: opens != null,
          menu: (context, _, asked) => Popover(
            openOn: asked,
            anchor: (_, _) => const SizedBox.shrink(),
            panel: (context, close) => MenuPanel(
              children: [
                MenuItem(
                  label: 'Copy path',
                  glyph: Glyphs.copy,
                  onTap: () {
                    close();
                    copy();
                  },
                ),
              ],
            ),
          ),
          child: acting,
        );
      }
      // On the live line, a file's tip shows its whole path, which a click
      // there does nothing with: it opens the run over that line.
      if (desktop && widget.live && file != null) {
        return PathTip(path: file, does: null, child: acting);
      }
      if (!acts || !desktop) return acting;
      return file == null
          ? Tip(tip: 'Copy the path', child: acting)
          : PathTip(
              path: file,
              does: opens == null ? 'Click to copy' : 'Click to open',
              child: acting,
            );
    }
    if (words == null) return line;
    // A resting line's tap opens its run, and the live line's opens the run
    // over it. Either keeps its fold, so that what it opened folds away in
    // place.
    final toggles = !widget.resting && !widget.live;
    void toggle() => setState(() => _unfolded = !_unfolded);
    final tapped = _Taps(
      taps: toggles,
      open: _unfolded,
      child: MouseRegion(
        cursor: toggles ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: toggles ? toggle : null,
          child: line,
        ),
      ),
    );
    // The whole message reads as its Markdown, as a message on the page
    // does, upright and in the run's ink (shell.md, *Information lines pass
    // by*).
    final read = DefaultTextStyle.merge(
      style: TextStyle(
        fontSize: FontSizes.s,
        height: _wholeHeight,
        color: Palette.of(context).ink3,
      ),
      child: FoundWords(
        item: item.id,
        child: MessageText(
          words,
          onPage: true,
          said: saidIn(switch (item) {
            FromAgent(:final chat?) => chat,
            _ => widget.chat,
          }, at: item.at),
        ),
      ),
    );
    // The agent's words, whose line is its words alone, grow into the whole
    // of them from where its quote stands, its face kept, and fold back
    // into the one line: the line folds away as they open in its place,
    // each fading as it goes or comes. A click on them open folds them, but
    // on a link, or on words a double click selects (A344).
    if (item is AgentMessage) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Fold(fades: true, cutsOpen: false, child: _unfolded ? null : tapped),
          Fold(
            fades: true,
            // Their click is theirs: it folds them, never the run.
            child: _unfolded
                ? OwnClick(
                    // To a screen reader, the button its line was still, which
                    // folds them, with the words to read under it.
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      button: true,
                      expanded: true,
                      label: firstLineOf(words),
                      onTap: toggle,
                      child: CardClicks(
                        open: true,
                        onOpen: () {},
                        onFold: toggle,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: _Face._size,
                              child: LineBox(
                                fontSize: FontSizes.s,
                                height: _wholeHeight,
                                child: _ownFace(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: read),
                          ],
                        ),
                      ),
                    ),
                  )
                : null,
          ),
        ],
      );
    }
    // A line with what happened before its words keeps it, and no longer
    // quotes them while they read whole under it (A344).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tapped,
        Fold(
          child: _unfolded
              ? Padding(
                  padding: const EdgeInsets.only(
                    left: InfoLineRow.lead,
                    top: 4,
                  ),
                  child: read,
                )
              : null,
        ),
      ],
    );
  }

  /// How tall the whole message's lines are, as a multiple of its font's
  /// size.
  static const _wholeHeight = 1.5;

  /// This chat's face, which the agent's words lead with.
  Widget _ownFace() =>
      _Face(seed: _chat.seed, colors: AvatarPalettes.of(_chat.palette));

  /// The chat [chat], as the rail's rows have it, or null.
  Chat? _chatOf(ChatId? chat) => switch (chat) {
    final chat? => ref.watch(
      chatsProvider.select(
        (chats) => chats.value?.where((each) => each.id == chat).firstOrNull,
      ),
    ),
    null => null,
  };

  /// [item]'s line: the sender as the app knows it, the chat whose agent sent
  /// it, by its face and the name its team gives it or its own, this chat's
  /// coordinator by its chat's name (L539), or else the agent by its hc
  /// name, or its terminal, with a face drawn from that in this chat's
  /// project's colours.
  /// A resting line keeps the face after its chevron.
  Widget _fromLine(FromAgent item) {
    final sender = _chatOf(item.chat);
    final name = switch (sender) {
      final sender? => sender.agentName,
      null => item.name ?? item.terminal,
    };
    final text = item.text.trim();
    return InfoLineRow(
      glyph: widget.resting ? Glyphs.chevronRight : null,
      face: _Face(
        seed: sender?.avatarSeed ?? item.name ?? item.terminal,
        colors: AvatarPalettes.of(sender?.palette ?? _chat.palette),
        way: Glyphs.messageIn,
      ),
      what: 'From $name',
      // Open, the message reads whole under it, and its line no longer
      // quotes it (A344). One its agent's program encrypts has no words, and
      // says so (A766).
      detail: item.encrypted
          ? InfoDetail.plain(
              encryptedLabel(ref.watch(agentProvider(_chat.kind)).name),
            )
          : text.isEmpty || _unfolded
          ? null
          : InfoDetail.quote(text),
    );
  }

  /// [item]'s line, the agent's words in a turn you didn't start (quiet.md,
  /// *Only your words and the agent's replies to them are bubbles*), or its
  /// progress note in any turn (L220): led by
  /// this chat's face, as another agent's message leads with its sender's,
  /// then its first line as quoted words, as its bubble reads it. A resting
  /// line keeps the face after its chevron.
  Widget _wordsLine(AgentMessage item) => InfoLineRow(
    glyph: widget.resting ? Glyphs.chevronRight : null,
    face: _ownFace(),
    what: '',
    detail: InfoDetail.quote(item.text),
  );

  /// [item]'s line, led by the face of the member or chat it reaches, as the
  /// rail's rows have it, or one drawn from its name: Started and the
  /// member, its vendor and the task's first line; To and the member, with
  /// the message's way out, and its first words; Made worktree and the
  /// branch, under the branch's icon; Started the member fresh (S178). A
  /// refused call says Not, what it would
  /// have done and why. A resting line keeps its face after its chevron.
  Widget _teamLine(TeamCall item) {
    final member = _chatOf(item.toChat);
    // A member by its name in the team, and this one's coordinator by its
    // chat's (L539), as its row and the team strip say it, before the name
    // the call gave it:
    // reviewer-2, started as reviewer because its role was taken, or a
    // member another session reached by socket (S49). Another chat of the
    // app's, which another Claude session's message reaches, as the rail
    // names it; and a session no chat of the app's runs, or a member whose
    // chat the server can't tell yet, by the name the call gave it (shell.md,
    // *Messages from other agents*).
    final name = switch (member) {
      final chat? => chat.agentName,
      null => item.toName ?? '',
    };
    final first = item.text.trim().split('\n').first;
    final label = switch (member) {
      final member? => ref.watch(agentProvider(member.kind)).name,
      null => null,
    };
    final reason = item.reason;
    final face = item.kind == TeamCallKind.worktree
        ? null
        : _Face(
            seed: member?.avatarSeed ?? name,
            colors: AvatarPalettes.of(member?.palette ?? _chat.palette),
            way: item.kind == TeamCallKind.sent ? Glyphs.messageOut : null,
          );
    // On the live line, its words alone (L94).
    return InfoLineRow(
      glyph: widget.resting
          ? Glyphs.chevronRight
          : face == null && !widget.live
          ? Glyphs.branch
          : null,
      face: widget.live ? null : face,
      what: switch ((item.kind, reason)) {
        (TeamCallKind.started, null) => 'Started $name',
        (TeamCallKind.started, _?) => 'Not started: $name',
        (TeamCallKind.sent, null) => 'To $name',
        (TeamCallKind.sent, _?) => 'Not sent: $name',
        (TeamCallKind.worktree, null) => 'Made worktree',
        (TeamCallKind.worktree, _?) => 'Not made: worktree',
        (TeamCallKind.fresh, null) => 'Started $name fresh',
        (TeamCallKind.fresh, _?) => 'Not started fresh: $name',
      },
      detail: switch ((item.kind, reason)) {
        (_, final reason?) => InfoDetail.plain(reason),
        (TeamCallKind.started, null) when first.isNotEmpty => InfoDetail.words(
          item.text,
          lead: label == null ? '' : '$label · ',
        ),
        (TeamCallKind.started, null) => InfoDetail.plain(label ?? ''),
        // Open, the message reads whole under it, and its line no longer
        // quotes it (A344).
        (TeamCallKind.sent, null) when first.isNotEmpty && !_unfolded =>
          InfoDetail.quote(item.text),
        (TeamCallKind.worktree, null) when first.isNotEmpty => InfoDetail.code(
          first,
        ),
        _ => null,
      },
    );
  }

  /// [item]'s line (SPEC §20, *Your housekeeping, when you ask*; design
  /// page 46, house a): the icon of the app's own way to make that change,
  /// what the agent changed, "this chat" for its own, else the chat or the
  /// project by the name it had, a chat with none by the list's own name
  /// for it, then that it did so on your ask. A made project with no name
  /// piped in takes its folder's ([projectOf]). A colour leads with its
  /// swatch, as Colour… does. A resting line has its chevron in the icon's
  /// place, and the live line its words alone (L94).
  Widget _houseLine(HouseChange item) {
    final HouseChange(:text, :toName, :toChat) = item;
    final own = toChat == null ? toName == null : toChat == widget.chat;
    final chat = own ? 'this chat' : '“${chatNameOf(title: toName)}”';
    final project = toName ?? '';
    final colour = item.kind == HouseKind.recolouredProject
        ? colourOfHex(text)
        : null;
    final lead = !widget.resting && !widget.live;
    return InfoLineRow(
      glyph: widget.resting
          ? Glyphs.chevronRight
          : !lead
          ? null
          : switch (item.kind) {
              HouseKind.renamedChat ||
              HouseKind.renamedProject => Glyphs.rename,
              HouseKind.archivedChat ||
              HouseKind.archivedProject ||
              HouseKind.reopenedProject => Glyphs.archive,
              HouseKind.deletedChat || HouseKind.deletedProject => Glyphs.trash,
              HouseKind.madeProject => Glyphs.plus,
              HouseKind.wroteNote => Glyphs.note,
              HouseKind.recolouredProject => null,
            },
      face: switch (colour) {
        final colour? when lead => ProjectSwatch(colour: colour, size: 14),
        _ => null,
      },
      what: switch (item.kind) {
        HouseKind.renamedChat => 'Renamed $chat to “$text”',
        HouseKind.archivedChat => 'Archived $chat',
        HouseKind.deletedChat => 'Deleted $chat',
        HouseKind.madeProject =>
          'Made project “${text.isEmpty ? projectOf(project) : text}”',
        HouseKind.renamedProject => 'Renamed project $project to “$text”',
        HouseKind.recolouredProject => 'Recoloured project $project',
        HouseKind.archivedProject => 'Archived project $project',
        HouseKind.reopenedProject => 'Reopened project $project',
        HouseKind.deletedProject => 'Deleted project $project',
        HouseKind.wroteNote => 'Wrote “$text” in $project\'s notes',
      },
      detail: const InfoDetail.plain('· on your ask'),
    );
  }

  /// The run [call] started, [starts], with how it ended: as the call has it, or,
  /// for one its turn went on without, as the window was told it ([endedRunOf]).
  CallRun _runOf(ToolCall call, CallRun starts) {
    final callId = call.callId;
    if (call.running || starts.end != null || callId == null) return starts;
    final ended = endedRunOf(ref, widget.chat, callId);
    return ended == null ? starts : starts.and(ended);
  }

  /// [call]'s line (tool-icons/p1 A; shell.md, *A call leads with its
  /// kind's icon*): the icon of its kind, never of its tool's name, then
  /// its own words, its command, file or query. Other keeps its tool's
  /// name before them, as no icon says it, and so does a call of a kind
  /// the app doesn't know, or none; a call with no words of its own shows
  /// its tool's name. On the desktop, resting the pointer on the icon names
  /// the tool as its agent called it. At rest, the chevron keeps the icon's
  /// place and its words follow alone, as the live line's do, which draws
  /// no icon (live-line/p1 A).
  ///
  /// One that started a subagent leads with its kind, and once that ended has
  /// its tokens and its time at its end, with how it ended where it isn't done,
  /// in red and with why where it failed (A766; design page 150's
  /// `#open-done`).
  Widget _callLine(ToolCall call) {
    final detail = _detailOf(call, _chat.folder);
    final kind = call.kind ?? ToolKind.other;
    final leads = !widget.resting && !widget.live;
    if (call.starts case final starts? when leads) {
      final CallRun(:type, :end, :tokens, :took) = _runOf(call, starts);
      final failed = end?.how == RunEnding.failed;
      return InfoLineRow(
        glyph: _kindGlyphs[kind],
        tip: call.asCalled ?? call.name,
        what: type ?? (detail == null ? call.name : ''),
        detail: detail,
        bad: failed ? [runEndingLabel(end!), ?end.why].join(' · ') : null,
        end: end == null
            ? null
            : [
                if (!failed && end.how != RunEnding.done) runEndingLabel(end),
                if (usedAndTimeLabel(tokens, took == null ? null : tookOf(took))
                    case final used when used.isNotEmpty)
                  used,
              ].join(' · '),
      );
    }
    return InfoLineRow(
      glyph: widget.resting
          ? Glyphs.chevronRight
          : leads
          ? _kindGlyphs[kind]
          : null,
      mark: leads && kind == ToolKind.skill ? CodeMark.skill : null,
      tip: leads ? call.asCalled ?? call.name : null,
      what: switch (detail) {
        _ when widget.live => '',
        null => call.name,
        _ when leads && kind == ToolKind.other => call.name,
        _ => '',
      },
      detail: detail,
    );
  }

  /// A compaction's line, [item] (chat.md, *A compaction is a step of its
  /// run*): Compact now's icon, or its run's chevron where it rests, then when
  /// and why it ran and what it freed ([compactionWords]), no louder than a
  /// call's own words, its time following the clock as a message's does.
  Widget _compactionLine(Compaction item) => HookConsumer(
    builder: (context, ref, _) {
      final now = useTime(
        ref.watch(clockProvider),
        (now) => stampLabelChanges(item.at, now),
      );
      return InfoLineRow(
        glyph: widget.resting ? Glyphs.chevronRight : Glyphs.compact,
        what: '',
        detail: InfoDetail.plain(compactionWords(item, now, Hours.of(context))),
      );
    },
  );

  /// A line of a goal's or a loop's, [notice], telling its step [goal]
  /// (design page 96, rules 4 to 8; goals.md, *The thread tells each
  /// step*): a check not met, "Not met yet" and Claude's reason; a firing,
  /// its time and the loop's words; a loop Ruddr set again on a resume,
  /// "Loop set again" and the loop's words (S532); met, its check in the
  /// positive ink, "Goal met" and its checks, its time and its tokens; any
  /// other step in its notice's own words, a goal turn's, a pause's, a
  /// resume's, a clear's, a stop's, or one of a step this app doesn't know.
  /// Each leads with its kind's icon, the goal's ◎ or the loop's, or its
  /// run's chevron where it rests.
  Widget _goalLine(Notice notice, GoalLine goal) {
    final (what, detail) = switch (goal.step) {
      GoalStep.notMet => (
        'Not met yet',
        switch (goal.reason ?? notice.text) {
          final reason when reason.trim().isNotEmpty => '· ${reason.trim()}',
          _ => null,
        },
      ),
      GoalStep.fired => (
        hourLabel(notice.at, Hours.of(context)),
        notice.text.trim().isEmpty ? null : '· ${notice.text.trim()}',
      ),
      GoalStep.setAgain => (
        'Loop set again',
        notice.text.trim().isEmpty ? null : '· ${notice.text.trim()}',
      ),
      GoalStep.met => (
        'Goal met',
        switch ([
          if (goal.checks case final checks?) countLabel(checks, 'check'),
          if (goal.durationMs case final ms?)
            spanLabel(Duration(milliseconds: ms)),
          if (goal.tokens case final tokens?) tokenCount(tokens),
        ]) {
          [] => null,
          final parts => '· ${parts.join(' · ')}',
        },
      ),
      _ => (notice.text, null),
    };
    return InfoLineRow(
      glyph: widget.resting
          ? Glyphs.chevronRight
          : switch (goal.step) {
              GoalStep.met => Glyphs.check,
              _ when goal.loop => Glyphs.loop,
              _ => Glyphs.goal,
            },
      positive: !widget.resting && goal.step == GoalStep.met,
      what: what,
      detail: detail == null ? null : InfoDetail.plain(detail),
    );
  }

  /// Each call's kind's icon (shell.md, *A call leads with its kind's
  /// icon*): Skill's is its `$` ([CodeMark.skill]).
  static const _kindGlyphs = {
    ToolKind.run: Glyphs.terminal,
    ToolKind.read: Glyphs.file,
    ToolKind.edit: Glyphs.edit,
    ToolKind.search: Glyphs.search,
    ToolKind.web: Glyphs.web,
    ToolKind.agent: Glyphs.team,
    ToolKind.plan: Glyphs.list,
    ToolKind.other: Glyphs.code,
  };

  static GlyphData _glyphOf(ThreadItem item) => switch (item) {
    // Ruddr's resume, the first line of the work it starts (A165).
    Notice(resume: true) => Glyphs.goOn,
    Thinking() => Glyphs.note,
    Artifact() => Glyphs.web,
    StateChange() => Glyphs.state,
    _ => Glyphs.alert,
  };

  /// [item]'s words, its chat's agent named [agent] where they name it.
  static String _whatOf(ThreadItem item, String agent) => switch (item) {
    // [_callLine] draws its line, by its kind's icon.
    ToolCall() => '',
    Thinking() => 'Thinking',
    Notice(:final text) => text,
    TooLarge() => 'Too large to show',
    Artifact(:final title) => title,
    // [_compactionLine] draws its line, by when it ran.
    Compaction() => '',
    // [_fromLine] draws its line, by the sender as the app knows it.
    FromAgent(:final name, :final terminal) => 'From ${name ?? terminal}',
    // [_teamLine] draws its line, by the member as its team names it.
    TeamCall() => '',
    // [_houseLine] draws its line, "this chat" for its own.
    HouseChange() => '',
    YourMessage(:final text) || AgentMessage(:final text) => text,
    // Never in a run: each is a piece of its own.
    Asked() => 'Allow? sent to you',
    ApprovalLine(:final end) => end.label,
    Stopped() => 'Stopped',
    Pause(fresh: true, starting: true) => 'Starting fresh…',
    Pause(fresh: true) => 'Started fresh',
    Pause(:final resumed) => resumed ? 'Resumed' : 'Paused',
    RunsOnChange(:final runsOn) => runsOnLabel(runsOn),
    final SubscriptionChange change => subscriptionLabel(change, agent),
    NewVersion() => newVersionLabel(item),
    // Its piece draws its own line (S244), as a move's does (A458) and a
    // routine's (A477).
    LostConnection() ||
    AgentSwitch() ||
    RoutineLine() ||
    RoutineRun() ||
    DiskOutage() ||
    // They draw nothing (S900, S966).
    YourAsk() ||
    QuietEnd() ||
    QuietStart() => '',
    // Each draws its own line.
    RunRest() ||
    // Each draws its own line.
    DecisionCard() ||
    DecisionLine() ||
    PageCard() ||
    PageLine() ||
    IssueCard() ||
    ThreadLine() => '',
    // A change to the chat's state names its block as the page does,
    // Updated S24, and the headline, which is never dropped, as the
    // headline (quiet.md).
    StateChange(block: StateBlock.now) => 'Updated the headline',
    StateChange(:final block, :final dropped) =>
      '${dropped ? 'Dropped' : 'Updated'} ${StateBlock.nameOf(block)}',
  };

  /// The path of the file [item] names, when it is a call the server marks
  /// a file of (L272), whatever its tool.
  static String? _fileOf(ThreadItem item) => switch (item) {
    ToolCall(files: [final path, ...]) when path.isNotEmpty => path,
    _ => null,
  };

  /// The tools whose call's summary is a command, a path's pattern, a URL
  /// or a patch, as the line read a call before its adapter marked its
  /// words (S426): Claude's Glob and WebFetch, and Codex's commands and
  /// patches. Only a call from a server before S426, unmarked, reads by
  /// them, as a new app on a server from before keeps today's reading
  /// (chat.md, *One machine decides it*, 3; startup.md, *The wire only
  /// grows*). They go once no server from before S426 can serve an app.
  static const _codeTools = {
    'Glob',
    'WebFetch',
    'command',
    'exec',
    'exec_command',
    'shell',
    'apply_patch',
  };

  /// What [item]'s line says after what happened: a file's name and its
  /// folder, from the chat's [folder], or the call's words, code or words
  /// as its adapter marks them (S426; chat.md, *A line's words in Geist*),
  /// unmarked by its tool ([_codeTools]), or the start of a thinking's
  /// words. A call the server marks a file of draws a file's line
  /// ([_fileOf]).
  static InfoDetail? _detailOf(ThreadItem item, String? folder) {
    if (_fileOf(item) case final path?) {
      final (:name, folder: shown) = filePlaceOf(path, chatFolder: folder);
      return InfoDetail.file(name, folder: shown);
    }
    return switch (item) {
      // A skill's name is set as code, as the box's lists set it, by its
      // kind where the server marks no words (tool-icons/p1 A). Blank
      // words are none of its own, as Claude's TodoWrite of a list alone
      // gives them.
      ToolCall(:final name, :final kind, :final summary?, :final summaryCode)
          when summary.trim().isNotEmpty =>
        InfoDetail.called(
          summary,
          code:
              summaryCode ??
              (_codeTools.contains(name) || kind == ToolKind.skill),
        ),
      Thinking(:final text) when text.trim().isNotEmpty => InfoDetail.quote(
        text,
      ),
      StateChange(line: final line?) => InfoDetail.words(line),
      // Ruddr's, as the page has it: "Continue where you stopped. · Ruddr".
      Notice(resume: true) => const InfoDetail.plain('· Ruddr'),
      _ => null,
    };
  }
}

/// The other agent's face a message's line leads with, 14 px, and the
/// message's [way] on it (app.css's `.info .av` and `.av .dir`): a 9 px disc
/// of the muted ink over its corner, ringed by the page, its arrow in the
/// page's colour. The disc rests on the line's foot, 1.6 px above where
/// app.css puts it, since the line's fold holds the line alone and would cut
/// it.
class _Face extends StatelessWidget {
  const _Face({required this.seed, required this.colors, this.way});

  final String seed;
  final List<Color> colors;

  /// The message's way on it, in or out; none on a start's face.
  final GlyphData? way;

  static const _size = 14.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final way = this.way;
    return SizedBox.square(
      dimension: _size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Avatar(seed: seed, colors: colors, size: _size, ring: palette.page),
          if (way != null)
            Positioned(
              right: -4,
              bottom: -(FontSizes.s * InfoLineRow.height - _size) / 2,
              width: 9,
              height: 9,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.ink3,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: palette.page, spreadRadius: 1.5),
                  ],
                ),
                child: Center(child: Glyph(way, size: 7, color: palette.page)),
              ),
            ),
        ],
      ),
    );
  }
}

/// What an information line says after what happened: code, a quote, plain
/// words, or a file's name and its folder (app.css's `.info code`, `q` and
/// `span`, and the chat page's `.info.file`). A quote, and [InfoDetail.words],
/// are words an agent or you wrote, whose first line it draws as their
/// bubble reads it ([MessageLine]); code and plain words are drawn as
/// written. Each but code draws a chat written by its number as its chip,
/// as a message does (L248).
@immutable
class InfoDetail {
  const InfoDetail.code(this.text)
    : _kind = _Detail.code,
      folder = null,
      lead = '';
  const InfoDetail.quote(this.text)
    : _kind = _Detail.quote,
      folder = null,
      lead = '';
  const InfoDetail.plain(this.text)
    : _kind = _Detail.plain,
      folder = null,
      lead = '';

  /// A call's words, [text], as its adapter marks them (S426): [code], set
  /// as code, a command, a path's pattern, a URL or a patch; else plain
  /// words, in the line's own type (chat.md, *A line's words in Geist*).
  factory InfoDetail.called(String text, {required bool code}) =>
      code ? InfoDetail.code(text) : InfoDetail.plain(text);

  /// Words an agent wrote, [text], in the line's own type, after [lead], the
  /// app's own words, as written.
  const InfoDetail.words(this.text, {this.lead = ''})
    : _kind = _Detail.words,
      folder = null;

  /// A file's name, [text], and the [folder] after it, if it shows one.
  const InfoDetail.file(this.text, {this.folder})
    : _kind = _Detail.file,
      lead = '';

  final String text;

  /// The folder a file's line shows after its name.
  final String? folder;

  /// The app's words before an agent's.
  final String lead;

  final _Detail _kind;
}

enum _Detail { code, quote, plain, words, file }

/// The type of a line's code, a path or a command (app.css's `.info code`).
const _code = TextStyle(fontFamily: Fonts.code, fontSize: 11.5);

/// A file's name, which keeps its width, then its folder 8 px after it, in
/// the faintest ink, which gives way first, cut in its middle (the chat
/// page's `.info.file code` and `.fd`).
class _File extends StatelessWidget {
  const _File(this.detail);

  final InfoDetail detail;

  @override
  Widget build(BuildContext context) =>
      FileName(name: detail.text, folder: detail.folder);
}

/// A file's [name], which keeps its width, then its [folder] 8 px after
/// it, in the faintest ink, which gives way first, cut in its middle, as a
/// file's line shows it, and a review's file in its list (A101); in [ink]
/// when given, a line's second ink else; at [size] when given, as the
/// phone's list has it (A103). A name longer than its room stands on one
/// line too, cut in its middle as its folder is (the owner, 2026-12-16;
/// L431), unless both keep their [whole] width, as a page's bar has them,
/// which leaves out what it has no room for (A767).
class FileName extends StatelessWidget {
  const FileName({
    super.key,
    required this.name,
    this.folder,
    this.ink,
    this.size,
    this.whole = false,
  });

  final String name;
  final String? folder;
  final Color? ink;
  final double? size;

  /// Whether its name and its folder keep their whole width, whatever room
  /// they're given.
  final bool whole;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final folder = this.folder;
    final nameStyle = _code.copyWith(
      fontSize: size,
      color: ink ?? palette.ink2,
    );
    if (whole) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(name, style: nameStyle),
          if (folder != null)
            Text(
              folder,
              style: _code.copyWith(fontSize: size, color: palette.ink4),
            ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth),
            child: MiddleCut(name, style: nameStyle),
          ),
          if (folder != null)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: MiddleCut(
                  folder,
                  style: _code.copyWith(fontSize: size, color: palette.ink4),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A ground under an information line that copies, while the pointer is on
/// it, reaching past its sides (the chat page's `.fl .info.hov`), which fades
/// in and out as a hover does (motion.md). Its piece of the thread cuts it
/// only while it opens or folds ([FoldTransition]).
class InfoLineGround extends StatelessWidget {
  const InfoLineGround({super.key, required this.on, required this.child});

  /// Whether the pointer is on the line.
  final bool on;

  /// The line.
  final Widget child;

  /// How far the ground reaches past the line's sides, and above and below
  /// it.
  static const _past = EdgeInsets.symmetric(horizontal: 6, vertical: 2);

  @override
  Widget build(BuildContext context) {
    final hover = Palette.of(context).hover;
    return StateFade(
      on: on,
      builder: (context, t, line) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            left: -_past.left,
            top: -_past.top,
            right: -_past.right,
            bottom: -_past.bottom,
            child: DecoratedBox(
              decoration: ControlDecoration(
                color: hover.withValues(alpha: hover.a * t),
              ),
            ),
          ),
          line!,
        ],
      ),
      child: child,
    );
  }
}

/// An information line's parts, laid out as app.css's `.info`: a 14 px icon,
/// the other agent's face on a message's line, what happened in medium
/// weight, and the detail, which is cut short first. It stands at its
/// room's end where the text around it does ([DefaultTextStyle.textAlign]),
/// as a step at the end of a row on Pause all's sheet.
class InfoLineRow extends StatelessWidget {
  const InfoLineRow({
    super.key,
    this.glyph,
    this.mark,
    this.tip,
    this.face,
    required this.what,
    this.detail,
    this.after,
    this.when,
    this.trailing,
    this.warn = false,
    this.strong = false,
    this.positive = false,
    this.link,
    this.onLink,
    this.code,
    this.inInk,
    this.bad,
    this.end,
  });

  /// What went wrong, in red after its detail, cut short with it, as why a
  /// subagent failed; none for null.
  final String? bad;

  /// What stands at the line's end, whole while the detail is cut short, as an
  /// ended subagent's tokens and time, drawn as a message's; none for null or no
  /// words.
  final String? end;

  /// How tall a line is, as a multiple of its font's size.
  static const height = 1.35;

  /// How far in a line's words start past its icon, or its face: the 14 px
  /// lead and the 8 after it. What a line opens under it starts there.
  static const lead = 22.0;

  final GlyphData? glyph;

  /// A character of the code font in the icon's place ([CodeMark]), as a
  /// Skill call's line leads with a skill's `$` (tool-icons/p1 A); none
  /// for null, or where [glyph] is.
  final String? mark;

  /// What resting the pointer on its icon, or its [mark], says on the
  /// desktop, as a call's names its tool as its agent called it
  /// (tool-icons/p1 A); none for null.
  final String? tip;

  /// Who a message came from, 14 px, after the icon if it has one.
  final Widget? face;

  final String what;
  final InfoDetail? detail;

  /// What goes on from the detail, right after it and kept whole while it's cut
  /// short, as since when a command runs: ` · since 12:26`.
  final String? after;

  /// When it happened, after the detail.
  final String? when;

  /// What follows the line's words, 8 px after them and kept whole while
  /// the detail is cut short, as a page's version line has its Show (the
  /// decisions page's `.try`).
  final Widget? trailing;

  /// Whether it is a line about something that needed you (app.css's
  /// `.info.warn`): its icon on the accent, and what happened darker.
  final bool warn;

  /// Whether it is Ruddr's line of a lost connection (design page 43's
  /// `.info.lost`): its icon and what happened darker, on the second ink.
  final bool strong;

  /// Whether its icon is in the positive's ink, as a goal met's check
  /// (design page 96's `.gm`).
  final bool positive;

  /// The part of [what] that opens what it names, its first, on a click or
  /// a tap ([onLink]), as a decision's code opens the decision; the rest of
  /// the line stays as it is. None while [onLink] is null.
  final String? link;
  final VoidCallback? onLink;

  /// The part of [what] drawn as code, its first, as a subscription's name
  /// is in its switch's line (app.css's `.info b code`); none for null.
  final String? code;

  /// The part of [what] in ink, its first, the rest as the detail's words
  /// are, as a routine's name is in its line (design page 117's `.rt-l`);
  /// none for null.
  final String? inInk;

  /// The style of quoted words: Literata, italic (app.css's `.info q`).
  static TextStyle quoted(BuildContext context) => TextStyle(
    fontFamily: Fonts.read,
    fontStyle: FontStyle.italic,
    fontSize: FontSizes.s,
    height: 1.3,
    color: Palette.of(context).ink3,
  );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final detail = this.detail;
    final glyph = this.glyph;
    final mark = this.mark;
    final face = this.face;
    final ink = warn
        ? palette.accent
        : strong
        ? palette.ink2
        : positive
        ? palette.positive
        : palette.ink4;
    final Widget? drawn = switch ((glyph, mark)) {
      (final glyph?, _) => Glyph(glyph, size: 14, color: ink),
      (null, final mark?) => SizedBox.square(
        dimension: 14,
        child: Center(child: CodeMark(mark, color: ink)),
      ),
      _ => null,
    };
    final icon = switch ((drawn, tip)) {
      (final drawn?, final tip?) => Tip(tip: tip, child: drawn),
      (final drawn, _) => drawn,
    };
    return DefaultTextStyle.merge(
      style: TextStyle(
        fontSize: FontSizes.s,
        height: height,
        color: palette.ink3,
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      child: LineBox(
        fontSize: FontSizes.s,
        height: height,
        child: Row(
          mainAxisAlignment:
              DefaultTextStyle.of(context).textAlign == TextAlign.end
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          children: [
            if (icon != null) ...[icon, const SizedBox(width: 8)],
            if (face != null) ...[face, const SizedBox(width: 8)],
            // Its words take what its time and what follows it leave, and all
            // of that where something stands at the line's end.
            Flexible(
              fit: (end ?? '').isEmpty ? FlexFit.loose : FlexFit.tight,
              child: LayoutBuilder(
                builder: (context, words) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // What happened keeps its room; the detail is cut short first.
                    // A line that says it with its detail alone, as the agent's
                    // words do, leads with that.
                    if (what.isNotEmpty)
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: words.maxWidth),
                        child: WholeLine(
                          child: _What(
                            what,
                            link: link,
                            onLink: onLink,
                            code: code,
                            inInk: inInk,
                            style: TextStyle(
                              fontWeight: inInk == null
                                  ? FontWeight.w500
                                  : FontWeight.w400,
                              color: warn || strong ? palette.ink2 : null,
                            ),
                          ),
                        ),
                      ),
                    if (detail != null)
                      Flexible(
                        child: Padding(
                          padding: EdgeInsets.only(left: what.isEmpty ? 0 : 8),
                          child: switch (detail._kind) {
                            _Detail.file => _File(detail),
                            _Detail.code => Text(detail.text, style: _code),
                            _Detail.quote => MessageLine(
                              detail.text,
                              style: quoted(context),
                              chips: true,
                            ),
                            _Detail.plain => WholeLine(
                              child: MessageLine(
                                detail.text,
                                written: true,
                                chips: true,
                              ),
                            ),
                            _Detail.words => WholeLine(
                              child: MessageLine(
                                detail.text,
                                lead: detail.lead,
                                chips: true,
                              ),
                            ),
                          },
                        ),
                      ),
                    if (bad case final bad?)
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            bad,
                            style: TextStyle(color: palette.negative),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (after case final after?) Text(after),
            if (when case final time?)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(time),
              ),
            if (trailing case final trailing?)
              Padding(padding: const EdgeInsets.only(left: 8), child: trailing),
            if (end case final end? when end.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(end, style: Elapsed.styleOf(context)),
              ),
          ],
        ),
      ),
    );
  }
}

/// A line of a run, [child], that opens what it names, [onOpen], on a
/// click or a tap anywhere on it, its whole row the pointer's hand, as your
/// note's line on a page opens the page: on the phone, a row's room is what
/// a thumb can take, where a link's word alone isn't (A250).
class InfoLineOpens extends StatelessWidget {
  const InfoLineOpens({super.key, required this.onOpen, required this.child});

  final VoidCallback onOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) => TouchTarget.heard(
    child: Semantics(
      button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: child,
        ),
      ),
    ),
  );
}

/// What happened on an information line, [text], its [link] opening what
/// it names on a click or a tap ([InfoLineRow.link]).
class _What extends StatefulWidget {
  const _What(
    this.text, {
    this.link,
    this.onLink,
    this.code,
    this.inInk,
    this.style,
  });

  final String text;
  final String? link;
  final VoidCallback? onLink;
  final String? code;
  final String? inInk;
  final TextStyle? style;

  @override
  State<_What> createState() => _WhatState();
}

class _WhatState extends State<_What> {
  final _tap = TapGestureRecognizer();

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    final link = widget.link;
    final onLink = widget.onLink;
    final at = link == null || link.isEmpty ? -1 : text.indexOf(link);
    if (onLink == null || at < 0) {
      final apart = widget.code ?? widget.inInk;
      final from = apart == null || apart.isEmpty ? -1 : text.indexOf(apart);
      if (from < 0) return Text(text, style: widget.style);
      return Text.rich(
        TextSpan(
          children: [
            TextSpan(text: text.substring(0, from)),
            TextSpan(
              text: apart,
              style: widget.code != null
                  ? _code
                  : TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Palette.of(context).ink,
                    ),
            ),
            TextSpan(text: text.substring(from + apart!.length)),
          ],
        ),
        style: widget.style,
      );
    }
    _tap.onTap = onLink;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text.substring(0, at)),
          TextSpan(
            text: link,
            recognizer: _tap,
            mouseCursor: SystemMouseCursors.click,
          ),
          TextSpan(text: text.substring(at + link!.length)),
        ],
      ),
      style: widget.style,
    );
  }
}
