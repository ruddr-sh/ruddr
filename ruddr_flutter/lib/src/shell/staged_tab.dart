import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart' show picturesLine;

import '../backend/acts.dart' show actLateProvider;
import '../model/chat.dart';
import '../model/thread.dart' show YourImage;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/buttons.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/menu_keys.dart' show MenuEntry, OwnMenu;
import '../widgets/popover.dart';
import '../widgets/section_label.dart';
import '../widgets/state_fade.dart';
import 'composer.dart';
import 'composer_images.dart' show ImageThumb;
import 'message_text.dart';
import 'staged.dart';
import 'time.dart';
import 'window_keys.dart' show Keys;

/// What's staged in [chat] (design page 22's `.stk`; chat.md, *Stage a
/// message, send another, bring it back*): a tab on the composer's top
/// edge, at its right, in the box's own ground, its corners flowing into
/// the box, showing the stack and how many from two. It rises from behind
/// the box's edge with the first, and sinks back with the last (motion.md).
/// A click or a tap brings the newest back. Resting on it on the desktop
/// lists them over it (`.stg`), as → does with the keyboard on it (A690); on
/// the phone, a long press lists them as the phone's sheet. Drawn its [heightOf] tall over the box's top edge,
/// across the composer's column, and [under] into the box, in the box's
/// ground, so that no seam shows between them where the desktop's zoom
/// puts the box's edge between two pixels.
class StagedTab extends HookConsumerWidget {
  const StagedTab({super.key, required this.chat});

  final ChatId chat;

  /// How tall it stands over the box, as the jump buttons stand over it
  /// too (page 22's `.jumps.over`): taller on the phone, for the thumb.
  static double heightOf(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone ? 30 : 26;

  /// How far its ground reaches past its foot, under the box's top edge.
  static const under = 1.0;

  /// How far its end stands from the box's, a little nearer on the phone.
  static double fromEndOf(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone ? 22 : _fromEnd;

  static const _fromEnd = 24.0;

  /// How far past its end the list stands, to page 22's (`.stg`, 8 px from
  /// the box's end).
  static const _listPast = _fromEnd - 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final staged = ref.watch(
      stagedProvider.select((all) => all[chat] ?? const <Staged>[]),
    );
    // While it sinks with the last one, it shows what it showed.
    final shownCount = useRef(0);
    if (staged.isNotEmpty) shownCount.value = staged.length;
    final count = shownCount.value;
    final height = heightOf(context);
    final notifier = ref.read(stagedProvider.notifier);

    Widget tab(VoidCallback toggle) => OwnMenu.at(
      context,
      onOpen: toggle,
      child: Semantics(
        button: true,
        label: 'Staged: $count',
        onTap: () => notifier.bringBack(chat),
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => notifier.bringBack(chat),
            onLongPress: phone ? toggle : null,
            child: CustomPaint(
              // A tab: its top corners, and those flowing into the box, its
              // height's (look.md, *Corners*).
              painter: _TabGround(
                color: palette.well,
                round: Radii.control(height),
              ),
              child: Container(
                height: height + under,
                padding: EdgeInsets.fromLTRB(
                  phone ? 11 : 9,
                  0,
                  phone ? 11 : 9,
                  under,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Glyph(
                      Glyphs.stack,
                      size: 14,
                      color: count > 1 ? palette.ink : palette.ink2,
                    ),
                    if (count > 1) ...[
                      const SizedBox(width: 5),
                      Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          height: 1,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: palette.ink,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return SizedBox(
      height: height + under,
      // It rises from behind the box's top edge, which cuts it.
      child: ClipRect(
        child: ComposerColumn(
          child: Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: EdgeInsets.only(right: fromEndOf(context)),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: staged.isEmpty ? 0 : 1),
                duration: Motion.of(context).medium,
                curve: Motion.curve,
                builder: (context, risen, child) => risen == 0
                    ? const SizedBox.shrink()
                    : FractionalTranslation(
                        translation: Offset(0, 1 - risen),
                        child: child,
                      ),
                child: Popover(
                  hover: !phone,
                  over: true,
                  outdent: _listPast,
                  anchor: (context, toggle) => tab(toggle),
                  panel: (context, close) =>
                      StagedList(chat: chat, close: close),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tab's ground (page 22's `.stk` and its `::before` and `::after`):
/// round at its top, and flowing into the box at its foot, a quarter
/// circle cut out past each side.
class _TabGround extends CustomPainter {
  const _TabGround({required this.color, required this.round});

  final Color color;
  final double round;

  @override
  void paint(Canvas canvas, Size size) {
    final r = round;
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(-r, h)
      ..arcToPoint(
        Offset(0, h - r),
        radius: Radius.circular(r),
        clockwise: false,
      )
      ..lineTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
      ..lineTo(w, h - r)
      ..arcToPoint(
        Offset(w + r, h),
        radius: Radius.circular(r),
        clockwise: false,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TabGround oldDelegate) =>
      oldDelegate.color != color || oldDelegate.round != round;
}

/// What's staged in [chat], as resting on the tab lists it (page 22's
/// `.stg`), or as the phone's sheet does: newest first, two lines each. A
/// click or a tap on a row brings it back; its icons bring it back or
/// discard it, shown as you rest on it on the desktop and always on the
/// phone. It closes with [close] once nothing is staged.
class StagedList extends HookConsumerWidget {
  const StagedList({super.key, required this.chat, required this.close});

  final ChatId chat;
  final VoidCallback close;

  /// Its width on the desktop (`.stg`).
  static const width = 380.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staged = ref.watch(
      stagedProvider.select((all) => all[chat] ?? const <Staged>[]),
    );
    useEffect(() {
      if (staged.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) => close());
      }
      return null;
    }, [staged.isEmpty]);
    final phone = Popover.inSheet(context);
    final notifier = ref.read(stagedProvider.notifier);
    Widget rowOf(Staged staged, {required bool newest}) {
      // One press for the row and its first icon, which → passes.
      void back() {
        notifier.bringBack(chat, staged);
        close();
      }

      return MenuEntry(
        key: ValueKey(notifier.shownKey(staged)),
        label: staged.box.text,
        onPress: back,
        child: _StagedRow(
          chat: chat,
          staged: staged,
          newest: newest,
          onBringBack: back,
        ),
      );
    }

    return MenuPanel(
      width: width,
      children: [
        SectionLabel(
          'Staged · ${staged.length}',
          padding: phone
              ? const EdgeInsets.fromLTRB(6, 2, 6, 8)
              : const EdgeInsets.fromLTRB(8, 4, 8, 6),
        ),
        // One discarded or brought back folds away in place as those
        // below glide up, and one staged meanwhile opens in (motion.md).
        GlideColumn(
          children: [
            for (final (index, each) in staged.indexed)
              rowOf(each, newest: index == 0),
          ],
        ),
      ],
    );
  }
}

/// One staged message in the list (`.stg-r`): its words, or, with none, its
/// pictures, two lines at the most, and when it was staged, which its icons
/// take the place of as you rest on it; on the phone, its icons always,
/// larger.
class _StagedRow extends HookConsumerWidget {
  const _StagedRow({
    required this.chat,
    required this.staged,
    this.newest = false,
    required this.onBringBack,
  });

  final ChatId chat;
  final Staged staged;

  /// Whether it is the newest, which Ctrl+S with nothing written brings
  /// back, as its Bring it back's tip names (navigation.md, *Doors, menus
  /// and keys*, rule 5).
  final bool newest;
  final VoidCallback onBringBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final phone = Popover.inSheet(context);
    final hovered = useState(false);
    final notifier = ref.read(stagedProvider.notifier);
    final acts = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: phone ? 4 : 2,
      children: [
        IconButtonGhost(
          glyph: Glyphs.bringBack,
          label: 'Bring it back',
          keys: newest ? Keys.stage : null,
          small: !phone,
          onPressed: onBringBack,
        ),
        IconButtonGhost(
          glyph: Glyphs.trash,
          label: 'Discard it',
          firstClickOnly: true,
          small: !phone,
          onPressed: () => notifier.discard(chat, staged),
        ),
      ],
    );
    // Its stage past its wait, in its time's place, as an act on a chat's
    // row says it (A425's answer 2), and under its words on the phone, whose
    // row has no time (A509).
    final late = switch (staged.token) {
      final token? => ref.watch(actLateProvider(token)),
      null => false,
    };
    final stamp = TextStyle(
      fontSize: FontSizes.xs,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: palette.ink3,
    );
    final time = Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        late
            ? 'On its way'
            : stampLabel(staged.at, ref.read(clockProvider).now(), hours),
        style: stamp,
      ),
    );
    final placedActs = Transform.translate(
      offset: const Offset(4, -3),
      child: MenuEntry.apart(context, acts),
    );
    final style = TextStyle(
      fontSize: phone ? 14 : 13,
      height: 1.45,
      color: palette.ink2,
    );
    // Its words as its bubble's text reads them on a line (A69): their
    // marks drawn, never written. With none, its pictures (L664).
    final words = staged.box.text.trim().isEmpty
        ? _StagedPictures(
            pictures: notifier.picturesIn(chat, staged),
            style: style,
          )
        : MessageLine(
            staged.box.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: style,
          );
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onBringBack,
        // As you rest on it, its ground fades in and its icons take its
        // time's place, fading in as the time fades out (motion.md).
        child: StateFade(
          on: MenuEntry.litOf(context, hovered: hovered.value && !phone),
          builder: (context, t, words) => Container(
            padding: phone
                ? const EdgeInsets.symmetric(horizontal: 6, vertical: 10)
                : const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: ControlDecoration(
              color: palette.hoverRaised.withValues(
                alpha: palette.hoverRaised.a * t,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Expanded(
                  child: Semantics(
                    focused: MenuEntry.focusedOf(context),
                    child: words,
                  ),
                ),
                if (phone)
                  placedActs
                else
                  Stack(
                    alignment: AlignmentDirectional.topEnd,
                    children: [
                      if (t < 1) Opacity(opacity: 1 - t, child: time),
                      // There to take a click as soon as you rest on it.
                      if (t > 0 || hovered.value)
                        Opacity(opacity: t, child: placedActs),
                    ],
                  ),
              ],
            ),
          ),
          child: phone && late
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    words,
                    Text('On its way', style: stamp),
                  ],
                )
              : words,
        ),
      ),
    );
  }
}

/// What the list shows of a message staged with no words (L664): each of its
/// [pictures], small in its own frame, and its name, one after another, on
/// two lines at the most, as words are.
class _StagedPictures extends StatelessWidget {
  const _StagedPictures({required this.pictures, required this.style});

  final List<YourImage> pictures;
  final TextStyle style;

  /// The room between a picture and its name, and after its name.
  static const _gap = 6.0, _apart = 12.0;

  @override
  Widget build(BuildContext context) => Text.rich(
    semanticsLabel: picturesLine(pictures.length),
    TextSpan(
      children: [
        for (final (index, picture) in pictures.indexed)
          AmongWords(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                end: index < pictures.length - 1 ? _apart : 0,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: _gap,
                children: [
                  ImageThumb(
                    image: picture,
                    radius: Radii.control(ImageThumb.size.height),
                  ),
                  Flexible(
                    child: Text(
                      picture.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
    style: style,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
  );
}
