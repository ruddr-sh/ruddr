import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/change.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glide_list.dart';
import '../widgets/line_through.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'changes_state.dart';
import 'message_text.dart';
import 'time.dart';
import '../widgets/unselected.dart';
import 'read_selection.dart';

// What's new (design page 13): the app's changelog, as one timeline, after a
// Reopen or a phone update and any time, in What's new, Changes and what a
// golden Reopen brings.

/// Where a timeline shows, which sets its type and its room: What's new's
/// sheet on the desktop, Reopen's tip, the phone's sheet, or the phone's
/// Changes screen.
enum ChangesPlace {
  sheet,
  tip,
  phoneSheet,
  phoneScreen;

  bool get _phone => this == phoneSheet || this == phoneScreen;

  /// The type of an entry and a node: `--fs-s`, and 14 px on the phone.
  double get _size => _phone ? 14 : FontSizes.s;

  /// The room above and under an entry.
  double get _entryRoom => _phone ? 6 : 4;

  /// How far the icon stands under the line's top.
  double get _iconDrop => _phone ? 3 : 2;

  /// The room on each side of the timeline: the phone's screen has 16.
  double get _side => this == phoneScreen ? 16 : 12;

  /// How tall a foot's line is, which the timeline's dots go on in.
  double get _footHeight => _phone ? 40 : 30;

  /// The room over a foot: `.sheet-f`'s while the timeline is longer than
  /// it shows, so it scrolls under the foot's line and the foot stands
  /// clear of that line, else `.sheet-f.on`'s, the foot's dots going on
  /// from the rail.
  double _overFoot({required bool scrolls}) =>
      scrolls ? (_phone ? 12 : 10) : (_phone ? 2 : 0);
}

/// The icon of [kind], in its colour: the new in the accent, the fixed in
/// the positive's, the rest muted.
class ChangeKindIcon extends StatelessWidget {
  const ChangeKindIcon(this.kind, {super.key});

  final ChangeKind kind;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (glyph, color) = switch (kind) {
      ChangeKind.added => (Glyphs.added, palette.accent),
      ChangeKind.fixed => (Glyphs.fixed, palette.positive),
      ChangeKind.faster => (Glyphs.faster, palette.ink3),
      ChangeKind.changed => (Glyphs.changed, palette.ink3),
    };
    return Semantics(
      label: kind.label,
      child: Glyph(glyph, size: 14, color: color),
    );
  }
}

/// One change on its line (`.wn-l li`): its kind's icon, then its
/// sentence, with the inline marks it carries, such as code, and `server`
/// after it for one the server runs.
class ChangeLine extends StatelessWidget {
  const ChangeLine({
    super.key,
    required this.change,
    required this.place,
    this.onRail = true,
  });

  final Change change;
  final ChangesPlace place;

  /// Whether it stands on the timeline's rail, indented past its nodes'
  /// dots, rather than alone, as in Reopen's tip.
  final bool onRail;

  /// The room the timeline's rail and dots take before a line on it.
  static const railRoom = 28.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        onRail ? railRoom : 0,
        place._entryRoom,
        0,
        place._entryRoom,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 16,
            child: Padding(
              padding: EdgeInsets.only(top: place._iconDrop),
              child: Align(
                alignment: Alignment.topLeft,
                child: ChangeKindIcon(change.kind),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      fontSize: place._size,
                      height: Fonts.height,
                      color: palette.ink,
                    ),
                    child: MessageText(change.text, onPage: true),
                  ),
                ),
                // The server's says so after its words (`.wn-l li > em`).
                if (change.server) ...[
                  const SizedBox(width: 10),
                  Text(
                    'server',
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      height: Fonts.height,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A build's node on the timeline (`.tl-v`): its dot on the rail, filled
/// for the build running, then its version, or Since the last one for
/// what's pending (L282), when it first ran, and its commit; a build
/// before versions by when it first ran.
class _Node extends HookConsumerWidget {
  const _Node({
    super.key,
    required this.node,
    required this.place,
    required this.first,
  });

  final ChangeNode node;
  final ChangesPlace place;

  /// Whether it heads the timeline, with no room above it.
  final bool first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final clock = ref.watch(clockProvider);
    final now = useTime(clock, (now) => buildLabelChanges(node.firstRan, now));
    final dot = node.running
        ? Container(
            width: 15,
            height: 15,
            decoration: BoxDecoration(
              color: palette.ink,
              shape: BoxShape.circle,
              border: Border.all(
                color: palette.surfaceUnder(place),
                width: 3,
                strokeAlign: BorderSide.strokeAlignInside,
              ),
            ),
          )
        : Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: palette.surfaceUnder(place),
              shape: BoxShape.circle,
              border: Border.all(
                color: palette.ink3,
                width: 1.5,
                strokeAlign: BorderSide.strokeAlignInside,
              ),
            ),
          );
    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : 8, bottom: 3),
      child: Row(
        children: [
          // The dot's middle on the rail, 7.5 px in.
          SizedBox(
            width: ChangeLine.railRoom,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                offset: Offset(7.5 - (node.running ? 15 : 9) / 2, 0),
                child: dot,
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                node.name ?? buildLabel(node.firstRan, now),
                style: TextStyle(
                  fontSize: place._size,
                  height: Fonts.height,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              const SizedBox(width: 8),
              if (node.name != null) ...[
                Text(
                  buildLabel(node.firstRan, now),
                  style: TextStyle(
                    fontSize: FontSizes.xs,
                    height: Fonts.height,
                    color: palette.ink3,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                node.commit,
                style: TextStyle(
                  fontFamily: Fonts.mono,
                  fontSize: FontSizes.xs,
                  height: Fonts.height,
                  color: palette.ink3,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

extension on Palette {
  /// The ground a timeline stands on, which rings the dot of the build
  /// running: the surface of a sheet, or the page of the phone's screen.
  Color surfaceUnder(ChangesPlace place) =>
      place == ChangesPlace.phoneScreen ? page : surface;
}

/// The changes' timeline (`.tl`): a node for each build, the newest first,
/// its changes under it, on one rail. [all] shows every node; otherwise the
/// first alone, and the rest open in under it as [all] turns on. Its rail
/// [goesOn] past its foot into the dots that end it.
///
/// A sliver: the app's long list ([GlideList]), which builds only the rows
/// in view and a little past them, however many builds it holds (A194;
/// changelog.md, *Changes builds only what's in view*). Each row draws its
/// own stretch of the rail, as History's line does ([LineThrough]).
class ChangeTimeline extends StatelessWidget {
  const ChangeTimeline({
    super.key,
    required this.nodes,
    required this.place,
    this.all = true,
    this.goesOn = true,
  });

  final List<ChangeNode> nodes;
  final ChangesPlace place;
  final bool all;
  final bool goesOn;

  /// Where the rail's middle runs, in from the timeline's side.
  static const _rail = 7.5;

  List<Widget> _nodeOf(ChangeNode node, {required bool first}) {
    // A unit's file can hold several entries: each line is known by its
    // file and its place among the lines of that file.
    final places = <String, int>{};
    return [
      _Node(
        key: ValueKey(('node', node.build)),
        node: node,
        place: place,
        first: first,
      ),
      for (final change in node.changes)
        ChangeLine(
          key: ValueKey((
            'line',
            node.build,
            change.file,
            places.update(change.file, (n) => n + 1, ifAbsent: () => 0),
          )),
          change: change,
          place: place,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final color = Palette.of(context).line2;
    final rows = [
      for (final (at, node) in (all ? nodes : nodes.take(1)).indexed)
        ..._nodeOf(node, first: at == 0),
    ];
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: place._side),
      // What the server brings as it shows opens in at its place, the rest
      // gliding aside, and so do the older builds as All changes shows
      // them (motion.md).
      sliver: GlideList(
        children: [
          for (final (at, row) in rows.indexed)
            CustomPaint(
              key: row.key,
              painter: LineThrough(
                x: _rail,
                width: 1,
                color: color,
                // It starts at the first node's dot, and ends 12 px short
                // of the last line, or runs past it into the dots.
                top: at == 0 ? 12 : 0,
                past: at < rows.length - 1
                    ? 0
                    : goesOn
                    ? (place._phone ? 8 : 4)
                    : -12,
              ),
              child: row,
            ),
        ],
      ),
    );
  }
}

/// Where the timeline goes on (`.tl-more`, `.tl-end`): the rail breaks into
/// dots, and its words stand to their right, one button with them when
/// [onTap] is given, as All changes is.
class TimelineGoesOn extends StatefulWidget {
  const TimelineGoesOn({
    super.key,
    required this.label,
    required this.place,
    this.onTap,
  });

  final String label;
  final ChangesPlace place;
  final VoidCallback? onTap;

  @override
  State<TimelineGoesOn> createState() => _TimelineGoesOnState();
}

class _TimelineGoesOnState extends State<TimelineGoesOn> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final place = widget.place;
    final button = widget.onTap != null;
    final height = place._footHeight;
    return Unselected(
      child: MouseRegion(
        cursor: button ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Semantics(
            button: button,
            child: StateFade(
              on: _hovered && button,
              builder: (context, t, child) => Container(
                height: height,
                padding: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: button
                      ? palette.hoverRaised.withValues(
                          alpha: palette.hoverRaised.a * t,
                        )
                      : null,
                  borderRadius: BorderRadius.circular(Radii.control(height)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The dots, on the rail: 3 px across, one every 6 px.
                    SizedBox(
                      width: 32,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 10),
                          child: CustomPaint(
                            size: const Size(3, 15),
                            painter: _Dots(
                              Color.lerp(
                                palette.ink3,
                                button ? palette.ink2 : palette.ink3,
                                t,
                              )!,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Text(
                      widget.label,
                      style: TextStyle(
                        fontSize: place._size,
                        height: 1,
                        fontWeight: button ? FontWeight.w500 : FontWeight.w400,
                        color: button
                            ? Color.lerp(palette.ink2, palette.ink, t)
                            : palette.ink3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The rail's dots where the timeline goes on: three, 1.15 px round, one
/// every 6 px down.
class _Dots extends CustomPainter {
  const _Dots(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var y = 1.5; y < size.height; y += 6) {
      canvas.drawCircle(Offset(1.5, y), 1.15, paint);
    }
  }

  @override
  bool shouldRepaint(_Dots oldDelegate) => oldDelegate.color != color;
}

/// How many changes [count] is, as a list's head says it.
String changesCount(int count) => count == 1 ? '1 change' : '$count changes';

/// What's new and Changes, one sheet (`.wn`): after a Reopen or a phone
/// update, What's new, the running build's node and what it brought, with
/// All changes and Close at its foot; with [all], or once All changes is
/// clicked, Changes, the whole timeline, its older builds unfolding under
/// the first as the sheet grows down, its top kept, ending in Older builds
/// as you scroll while more lies below. On the phone, All changes grows the
/// sheet to the screen's top as well, still a sheet.
class WhatsNewSheet extends HookConsumerWidget {
  const WhatsNewSheet({super.key, required this.all, required this.onClose});

  /// Its width on the desktop, its line around it.
  static const width = 640.0 + 2;

  /// Whether it opens as Changes, as from the app's name.
  final bool all;

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final known = ref.watch(changesProvider);
    final phone = Popover.inSheet(context);
    final place = phone ? ChangesPlace.phoneSheet : ChangesPlace.sheet;
    final all = useState(this.all);
    final scroll = useWheelGlideController();
    final more = useState(false);
    // Whether the timeline is longer than the sheet shows: its length, never
    // where it is scrolled to, sets the room over the foot, so nothing moves
    // as it scrolls.
    final scrolls = useState(false);
    // What's new is the first node: the running build's, with its news,
    // which it keeps as it folds away once they're shown; Changes, every
    // node.
    final news = useRef<ChangeNode?>(null);
    news.value = known.newsNode ?? news.value;
    final nodes = switch (news.value) {
      final news? when !all.value => [
        news,
        ...known.nodes.where((node) => node.build != news.build),
      ],
      _ => known.nodes,
    };
    void allChanges() {
      all.value = true;
      // On the phone the sheet grows to the screen's top as well.
      Popover.growSheet(context);
    }

    final head = all.value
        ? WindowSheetHead(
            key: const ValueKey('Changes'),
            title: 'Changes',
            line: switch (known.serverCommit) {
              final commit when commit.isNotEmpty => 'the server runs $commit',
              _ => null,
            },
            onClose: onClose,
          )
        : Row(
            key: const ValueKey('What\'s new'),
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'What\'s new',
                style: TextStyle(
                  fontSize: phone ? 17 : FontSizes.l,
                  fontWeight: FontWeight.w600,
                  height: Fonts.height,
                  color: palette.ink,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                changesCount(nodes.firstOrNull?.changes.length ?? 0),
                style: TextStyle(
                  fontSize: phone ? 14 : FontSizes.s,
                  height: Fonts.height,
                  color: palette.ink3,
                ),
              ),
            ],
          );
    final foot = all.value
        ? (more.value
              ? Row(
                  key: const ValueKey('older'),
                  children: [
                    TimelineGoesOn(
                      label: 'Older builds as you scroll',
                      place: place,
                    ),
                  ],
                )
              : const SizedBox(key: ValueKey('end'), height: 0))
        : Row(
            key: const ValueKey('foot'),
            children: [
              TimelineGoesOn(
                label: 'All changes',
                place: place,
                onTap: allChanges,
              ),
              const Spacer(),
              Button(
                label: 'Close',
                look: ButtonLook.ink,
                small: !phone,
                tall: phone,
                onPressed: onClose,
              ),
            ],
          );
    // Whether the foot holds anything: Changes' at its end holds nothing.
    final footed = !all.value || more.value;
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: AnimatedSwitcher(
            duration: motion.short,
            switchInCurve: Motion.curve,
            switchOutCurve: Motion.reverseCurve,
            layoutBuilder: _topLeft,
            child: head,
          ),
        ),
        Flexible(
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (notification) {
              final metrics = notification.metrics;
              more.value = metrics.extentAfter > 0;
              scrolls.value = metrics.maxScrollExtent > metrics.minScrollExtent;
              return false;
            },
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (notification) {
                more.value = notification.metrics.extentAfter > 0;
                return false;
              },
              child: GlideScrollView.slivers(
                bars: BarsAt.both,
                scrollbar: true,
                // It takes the height of what it holds, up to the sheet's.
                shrinkWrap: true,
                controller: phone ? Popover.scrollOf(context) : scroll,
                slivers: [
                  ChangeTimeline(
                    nodes: nodes,
                    place: place,
                    all: all.value,
                    goesOn: footed,
                  ),
                ],
              ),
            ),
          ),
        ),
        // Where the timeline goes on stands 4 px out, so its dots are on the
        // rail.
        Padding(
          padding: EdgeInsets.fromLTRB(
            8,
            place._overFoot(scrolls: scrolls.value && footed),
            12,
            0,
          ),
          child: AnimatedSwitcher(
            duration: motion.short,
            switchInCurve: Motion.curve,
            switchOutCurve: Motion.reverseCurve,
            layoutBuilder: _topLeft,
            child: foot,
          ),
        ),
      ],
    );
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 12),
      // Its head and foot stand their words 12 px further in, at the
      // phone's 20 (L128).
      phoneSides: SheetSizes.side - 12,
      child: ReadSelection(child: body),
    );
  }

  static Widget _topLeft(Widget? current, List<Widget> previous) =>
      Stack(alignment: Alignment.topLeft, children: [...previous, ?current]);
}

/// The head of a sheet over the window, as Changes' and Keys' (`.wn-h`):
/// its [title], then its [line] fainter, and its × at the end, which closes
/// it ([onClose]), at the phone's sizes in the phone's sheet. Delete's and
/// New team's heads start with their glyph instead ([SheetHead]).
class WindowSheetHead extends StatelessWidget {
  const WindowSheetHead({
    super.key,
    required this.title,
    this.line,
    required this.onClose,
  });

  final String title;
  final String? line;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final line = this.line;
    final words = Text(
      title,
      style: TextStyle(
        fontSize: phone ? 17 : FontSizes.l,
        fontWeight: FontWeight.w600,
        height: Fonts.height,
        color: palette.ink,
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Its line wraps under itself where the sheet is too narrow for it
        // beside the title, as in a window narrowed to the phone's frame.
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              // The title takes the room it needs beside its line, which
              // takes the rest; alone, as Send feedback's, it wraps where
              // the sheet is too narrow for it.
              if (line == null) Flexible(child: words) else words,
              if (line != null) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    line,
                    style: TextStyle(
                      fontSize: phone ? 14 : FontSizes.s,
                      height: Fonts.height,
                      color: palette.ink3,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        IconButtonGhost(
          glyph: Glyphs.x,
          label: 'Close',
          small: !phone,
          onPressed: onClose,
        ),
      ],
    );
  }
}

/// When What's new opens where it is built, on the desktop or the phone:
/// [WhatsNewOpens.atStart] as it comes, while it is due, as when the app
/// starts with what its build brought; and as [WhatsNewOpens.on] changes,
/// once, as the server's first answer after the start brings news while
/// nothing opened it. Built again once it opened, it opens nothing: the
/// changes' state alone says when it is due, once a start (L437).
WhatsNewOpens useWhatsNew(WidgetRef ref) => (
  atStart: useState(
    ref.read(changesProvider).whatsNew == WhatsNewStage.due,
  ).value,
  on: ref.watch(changesProvider.select((known) => known.newsHeard)),
);

typedef WhatsNewOpens = ({bool atStart, int on});

/// Tells what the app knows that What's new, open as [opened] says, opened,
/// or has shown its news once it closes, never to show them again nor open
/// by itself again this start.
void whatsNewOpened(WidgetRef ref, bool opened) {
  final known = ref.read(changesProvider.notifier);
  opened ? known.opening() : known.shown();
}

/// The app's name at the rail's top as the door to Changes (design page
/// 13, 4), and where What's new opens from after a Reopen, once, as the
/// window shows: one sheet over the window, which comes down from the
/// window's top and goes back up. The name takes a ground on hover, and
/// keeps it while Changes is open from it. Without [child], as in a window
/// with no bar of its own, What's new still opens, and nothing opens
/// Changes.
class ChangesDoor extends HookConsumerWidget {
  const ChangesDoor({super.key, this.child});

  /// The app's name, as its lockup draws it.
  final Widget? child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opens = useWhatsNew(ref);
    final fromName = useRef(!opens.atStart);
    // What the server's first answer brings opens What's new, not Changes.
    useValueChanged<int, void>(opens.on, (_, _) => fromName.value = false);
    final open = useState(false);
    final child = this.child;
    return Popover(
      sheetWidth: WhatsNewSheet.width,
      openAtStart: opens.atStart,
      openOn: opens.on,
      onOpen: (opened) {
        if (!context.mounted) return;
        open.value = opened;
        whatsNewOpened(ref, opened);
      },
      anchor: (context, toggle) => child == null
          ? const SizedBox.shrink()
          : _NameButton(
              on: open.value && fromName.value,
              onTap: () {
                fromName.value = true;
                toggle();
              },
              child: child,
            ),
      panel: (context, close) =>
          WhatsNewSheet(all: fromName.value, onClose: close),
    );
  }
}

/// The app's name as a button (design page 13's `.lk`): a ground under it
/// as it is hovered, and while [on].
class _NameButton extends StatefulWidget {
  const _NameButton({
    required this.on,
    required this.onTap,
    required this.child,
  });

  final bool on;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_NameButton> createState() => _NameButtonState();
}

class _NameButtonState extends State<_NameButton> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      button: true,
      label: 'Changes',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: StateFade(
            on: _hovered || widget.on,
            builder: (context, t, child) => Container(
              height: 28,
              padding: const EdgeInsets.fromLTRB(6, 0, 8, 0),
              decoration: BoxDecoration(
                color: palette.hoverRaised.withValues(
                  alpha: palette.hoverRaised.a * t,
                ),
                borderRadius: BorderRadius.circular(Radii.control(28)),
              ),
              child: child,
            ),
            child: Center(widthFactor: 1, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// What a golden Reopen brings, as the pointer rests on it (design page
/// 13, 5; `.wn.tip`): Reopen brings and how many, then each change, by
/// kind, with no timeline.
class ReopenBrings extends StatelessWidget {
  const ReopenBrings({super.key, required this.changes});

  /// Its width, its line around it.
  static const width = 480.0 + 2;

  final List<Change> changes;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final head = TextStyle(
      fontSize: FontSizes.s,
      height: Fonts.height,
      color: palette.ink3,
    );
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(Radii.float),
        border: PixelBorder.allOf(context, color: palette.line, width: 1),
        boxShadow: palette.shadow2,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  'Reopen brings',
                  style: head.copyWith(
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(width: 10),
                Text(changesCount(changes.length), style: head),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final change in changes)
                  ChangeLine(
                    change: change,
                    place: ChangesPlace.tip,
                    onRail: false,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
