import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:ruddr_client/standing.dart' show Standing;

import '../model/decision.dart';
import '../model/review.dart' show linesLabel;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/control.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/unselected.dart';
import '../widgets/whole_line.dart';
import 'count_label.dart';

// The three groups, which the server counts a project's pages by too
// (S621).
export 'package:ruddr_client/standing.dart' show Standing;

// What every list shares (navigation.md, *Every list in three groups*;
// design page 14's `.dl-h` and `.dl-f`): the three groups, each under its
// section's heading, and the rows that fold a part of one away.

/// Where [decision] stands: waiting while it waits on you, a Not blocking
/// one too, answered while it waits on its agent or your answer waits with
/// its page's notes (S136), and settled once it settled or was built.
Standing standingOf(Decision decision) => decision.onYou
    ? Standing.waiting
    : decision.onAgent || decision.answerWaits
    ? Standing.answered
    : Standing.settled;

/// A part's heading in a list (design page 14's `.dl-h`): its name, and how
/// many it holds after it, [padding] around them, as a margin's group
/// takes less (design page 11's `.tcards > .dl-h`).
class ListSection extends StatelessWidget {
  const ListSection(
    this.name,
    this.count, {
    super.key,
    this.padding = const EdgeInsets.fromLTRB(8, 12, 8, 4),
    this.note,
  });

  final String name;

  /// How many it holds; null for a heading that says none, as a new page's
  /// field's links (design page 19's `.np .wmh`) and the parts of the list
  /// @ opens (design page 16's `.ml-h`).
  final int? count;
  final EdgeInsets padding;

  /// What it says at its end, as it's written, as "as it lists them" after
  /// an agent's skills in the list `$` opens (design page 39's `.ml-h
  /// span`).
  final String? note;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: padding,
      child: Row(
        spacing: 6,
        children: [
          // Its name and its count, cut short before what stands at its end.
          Expanded(
            child: Row(
              spacing: 6,
              children: [
                Flexible(
                  child: Text(
                    name.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      letterSpacing: .08 * FontSizes.xs,
                      color: palette.ink3,
                    ),
                  ),
                ),
                if (count case final count?)
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      fontWeight: FontWeight.w400,
                      height: 1.3,
                      color: palette.ink3,
                    ),
                  ),
              ],
            ),
          ),
          if (note case final note?)
            Text(
              note,
              style: TextStyle(
                fontSize: FontSizes.xs,
                fontWeight: FontWeight.w500,
                height: 1.3,
                color: palette.ink3,
              ),
            ),
        ],
      ),
    );
  }
}

/// A row that folds a part of a list away (the decisions page's `.dv-g`,
/// design page 14's `.dl-f`): its chevron, which turns down as it opens, its
/// name, and [info], such as how many it holds and when. Clicking it opens
/// the part, or closes it, its rows opening downward from it and folding
/// back into it (motion.md): a topic of Settled, or a project's other
/// pages. A page's row over its questions (round 2 of design page 2, rview
/// 3) has the page's [glyph], still, in the chevron's place, and opens
/// nothing in the list. One whose [info] [joins] its name reads on from
/// it, as a PR lane's folds' "2 upgrades, by dependabot" (the GitHub
/// page's `.fold`).
class GroupRow extends HookWidget {
  const GroupRow({
    super.key,
    required this.label,
    required this.info,
    this.joins = false,
    this.open = false,
    this.glyph,
    required this.onTap,
  });

  final String label;
  final String info;

  /// Whether [info] follows its name with no room between them.
  final bool joins;
  final bool open;

  /// A page's glyph, for a page's row.
  final GlyphData? glyph;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final hovered = useState(false);
    final glyph = this.glyph;
    final height = TextSize.box(context, 28);
    return ListButton(
      hovered: hovered,
      label: label,
      expanded: glyph == null ? open : null,
      onTap: onTap,
      child: StateFade(
        on: hovered.value,
        builder: (context, t, _) => Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * t),
            borderRadius: BorderRadius.circular(Radii.control(height)),
          ),
          child: Row(
            children: [
              if (glyph != null)
                Glyph(glyph, size: 12, color: palette.ink4)
              else
                AnimatedRotation(
                  turns: open ? .25 : 0,
                  duration: motion.short,
                  curve: Motion.curve,
                  child: Glyph(
                    Glyphs.chevronRight,
                    size: 12,
                    color: palette.ink4,
                  ),
                ),
              const SizedBox(width: 8),
              // Its name keeps its room; its words are cut short first.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, room) => Row(
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: room.maxWidth),
                        child: WholeLine(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.s,
                              fontWeight: FontWeight.w500,
                              color: palette.ink2,
                            ),
                          ),
                        ),
                      ),
                      Flexible(
                        child: Padding(
                          padding: EdgeInsets.only(left: joins ? 0 : 8),
                          child: Text(
                            info,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.s,
                              color: Color.lerp(palette.ink3, palette.ink2, t),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [child] as a list's button for the pointer, a tap and screen readers,
/// named [label], or by the words on it, which tells [hovered] while the
/// pointer is on it. Each stands in a list that scrolls, so its hover begins
/// as the pointer moves onto it, never as the list scrolls it under a still
/// pointer ([Control.restsOnMove]; L431).
class ListButton extends StatelessWidget {
  const ListButton({
    super.key,
    required ValueNotifier<bool> this.hovered,
    this.label,
    this.value,
    this.selected,
    this.expanded,
    required this.onTap,
    required Widget this.child,
  }) : builder = null,
       byKeyboard = false;

  /// One a keyboard reaches too ([Control.byKeyboard]), which draws itself
  /// by how far the pointer's or the keyboard's rest on it has come.
  const ListButton.byKeyboard({
    super.key,
    required String this.label,
    this.value,
    this.expanded,
    required this.onTap,
    required Widget Function(BuildContext context, ControlLook look)
    this.builder,
  }) : hovered = null,
       selected = null,
       child = null,
       byKeyboard = true;

  final ValueNotifier<bool>? hovered;

  /// What it's named, alone; none for all that its face says.
  final String? label;
  final String? value;
  final bool? selected;
  final bool? expanded;
  final VoidCallback onTap;
  final Widget? child;
  final Widget Function(BuildContext context, ControlLook look)? builder;
  final bool byKeyboard;

  @override
  Widget build(BuildContext context) => Control(
    onTap: onTap,
    onHover: switch (hovered) {
      final hovered? => (over) => hovered.value = over,
      null => null,
    },
    restsOnMove: true,
    byKeyboard: byKeyboard,
    says: label == null ? ControlSays.button : ControlSays.label,
    label: label,
    value: value,
    selected: selected,
    expanded: expanded,
    words: ControlWords.apart,
    opaque: true,
    builder: switch (builder) {
      final builder? => (context, look, _) => builder(context, look),
      null => null,
    },
    child: child,
  );
}

/// The chevron at the head of what folds, [size] big: it points at its name
/// while it's folded, and turns down as it opens.
class FoldChevron extends StatelessWidget {
  const FoldChevron({
    super.key,
    required this.open,
    this.size = 12,
    required this.color,
  });

  final bool open;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => AnimatedRotation(
    turns: open ? .25 : 0,
    duration: Motion.of(context).short,
    curve: Motion.curve,
    child: Glyph(Glyphs.chevronRight, size: size, color: color),
  );
}

/// A group's heading that folds its rows away (design page 4's round 2,
/// `.ct-h` with its chevron), as a review's Reviewed and a project's
/// Work's: its name and how many it holds, which a click opens or folds,
/// its chevron turning, [padding] around its name as [ListSection]'s, and
/// its [note] at its end, as how it lists them.
class FoldingSection extends HookWidget {
  const FoldingSection({
    super.key,
    required this.name,
    required this.count,
    required this.open,
    required this.onTap,
    this.padding = const EdgeInsets.fromLTRB(6, 12, 8, 4),
    this.note,
  });

  final String name;
  final int count;
  final bool open;
  final VoidCallback onTap;
  final EdgeInsets padding;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return ListButton(
      hovered: useState(false),
      label: '$name, $count',
      expanded: open,
      onTap: onTap,
      child: Row(
        children: [
          Padding(
            padding: EdgeInsets.only(
              left: 8,
              top: padding.top - padding.bottom,
            ),
            child: FoldChevron(open: open, color: palette.ink4),
          ),
          Expanded(
            child: ListSection(name, count, padding: padding, note: note),
          ),
        ],
      ),
    );
  }
}

/// A list's row's ground, as a page's (design page 14's `.pl-r`, page 15's
/// `.pr`) and a project's work's (round 3 of design page 4, `.wr`): none
/// until the pointer rests on it, then the hover's, as a small change of
/// state, telling [onHover] as the pointer comes and goes, its rest
/// beginning only as the pointer moves onto it, never as its list scrolls
/// it under a still pointer ([Control.restsOnMove]; L431); a click on it
/// opens what it lists. One given its [ground] keeps it at rest, as the page on
/// screen in the phone's sheet. It's a control, its corners its height's
/// (look.md, *Corners*).
class ListRowGround extends StatelessWidget {
  const ListRowGround({
    super.key,
    required this.padding,
    required this.onTap,
    this.onHover,
    this.ground,
    this.selected,
    this.minHeight = 0,
    required this.child,
  });

  final EdgeInsets padding;
  final VoidCallback onTap;
  final ValueChanged<bool>? onHover;
  final Color? ground;

  /// Whether what it opens shows beside its list, whose ground it keeps then,
  /// as a decision's row does; null in a list that opens nothing there.
  final bool? selected;

  /// How tall it is at the least.
  final double minHeight;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Control(
      onTap: onTap,
      onHover: onHover,
      restsOnMove: true,
      // Its words are what you read, which a selection around takes in.
      says: ControlSays.words,
      words: ControlWords.join,
      opaque: true,
      on: selected ?? false,
      selected: selected,
      builder: (context, look, row) => Container(
        constraints: BoxConstraints(minHeight: minHeight),
        alignment: minHeight > 0 ? Alignment.centerLeft : null,
        padding: padding,
        decoration: ControlDecoration(
          color:
              ground ??
              palette.hover.withValues(alpha: palette.hover.a * look.lit),
        ),
        child: row,
      ),
      child: child,
    );
  }
}

/// A fold's head (the page's `.ws-h.fold`), the state panel's Done's or
/// Flags', or Notes' Flags (flags.md): its chevron, turned as it unfolds,
/// then its title and its count as a list's part heads them
/// ([ListSection]), how many of them are [news], "· 2 new" in the accent,
/// when any are, and what stands at its right, as Done's Clear all. A
/// click folds or unfolds what's under it.
class FoldHead extends StatelessWidget {
  const FoldHead({
    super.key,
    required this.title,
    required this.count,
    required this.open,
    required this.onTap,
    this.news = 0,
    this.action,
  });

  final String title;
  final int count;
  final bool open;
  final VoidCallback onTap;

  /// How many of what it folds are new.
  final int news;

  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Semantics(
      button: true,
      expanded: open,
      child: TouchTarget(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Unselected(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Padding(
                padding: phone
                    ? const EdgeInsets.fromLTRB(4, 12, 8, 2)
                    : const EdgeInsets.fromLTRB(4, 12, 10, 4),
                child: Row(
                  children: [
                    FoldChevron(open: open, size: 14, color: palette.ink4),
                    const SizedBox(width: 8),
                    ListSection(title, count, padding: EdgeInsets.zero),
                    if (news > 0) ...[
                      const SizedBox(width: 6),
                      Text(
                        '· $news new',
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          fontWeight: FontWeight.w500,
                          height: 1.3,
                          color: palette.accent,
                        ),
                      ),
                    ],
                    const Spacer(),
                    ?action,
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

/// How many [files] a change holds, when it's given, then the lines it
/// adds, in green, and removes, in red, in [style], as Code's Work says a
/// row's (round 3's `.dl`) and a review's list its tree's and a file's
/// (round 4's `.inr` and `.hv-dl`): "4 files · +219 −1", "+4 −1", or "no
/// changes" for no file.
class ChangedLines extends StatelessWidget {
  const ChangedLines({
    super.key,
    this.files,
    required this.added,
    required this.removed,
    required this.style,
  });

  final int? files;
  final int added;
  final int removed;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final files = this.files;
    if (files == 0) return Text('no changes', style: style);
    return Text.rich(
      TextSpan(
        children: [
          if (files != null) TextSpan(text: '${countLabel(files, 'file')} · '),
          TextSpan(
            text: '+${linesLabel(added)}',
            style: TextStyle(color: palette.positive),
          ),
          const TextSpan(text: ' '),
          TextSpan(
            text: '−${linesLabel(removed)}',
            style: TextStyle(color: palette.negative),
          ),
        ],
      ),
      style: style,
    );
  }
}
