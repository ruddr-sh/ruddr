import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/answered_thread.dart';
import '../model/chat.dart';
import '../model/review.dart' show reviewLinesLabel, reviewLinesOf;
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart' show GlideColumn;
import '../widgets/glide_items.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/unread_dot.dart';
import '../widgets/unselected.dart';
import '../widgets/wheel_glide.dart' show GlideScrollView;
import 'chat_composer.dart' show useStagedRoom;
import 'chat_models.dart';
import 'composer.dart' show ComposerColumn;
import 'decisions_state.dart';
import 'open_item.dart' show openDecisionHere;
import 'pages_state.dart'
    show agentPageProvider, decisionCalledProvider, pageCalledProvider;

/// What [thread] is on, as your note's line in the chat names it (S356;
/// threads.md, *A reply to your note says where it is*): a review's lines
/// as `picker.dart 42–43`, else the review, a PR's by its repository and
/// number (L752); a page by its topic; a
/// decision by its topic and code; and by the server's title where the
/// window holds no row of it.
String answeredNameOf(WidgetRef ref, AnsweredThread thread) => switch (thread) {
  AnsweredThread(kind: AnsweredKind.review, :final title)
      when reviewLinesOf(title) != null =>
    reviewLinesLabel(title),
  AnsweredThread(page: final page?) =>
    ref.watch(pageCalledProvider(page)) ?? thread.title,
  AnsweredThread(decision: final id?) =>
    ref.watch(decisionCalledProvider(id)) ?? thread.title,
  _ => thread.title,
};

/// What [thread] is on, as its chat's row says it before who replied: its
/// kind, then its name ([answeredNameOf]), as `Page · Decisions page`; an
/// issue's, which the server tells as a page's, `Issue · #6150` (A755).
String answeredOnOf(WidgetRef ref, AnsweredThread thread) {
  final onIssue = switch (thread.page) {
    final page? => ref.watch(
      agentPageProvider(page).select((row) => row?.issue != null),
    ),
    null => false,
  };
  return '${onIssue ? PanelKind.issue.label : thread.kind.label} · '
      '${answeredNameOf(ref, thread)}';
}

/// Opens [thread]'s answer where it stands, its reply brought into sight
/// wherever it shows already (threads.md, *A reply to your note says where
/// it is*; A236): the review at its note's lines, the page at its note,
/// the decision at its thread's foot.
void openAnswered(BuildContext context, WidgetRef ref, AnsweredThread thread) {
  switch (thread) {
    case AnsweredThread(page: final page?):
      ref.read(footAsksProvider.notifier).ask(noteThread(page, thread.note));
      ref
          .read(sidePanelProvider.notifier)
          .openPage(page, shows: PageNoteShows(thread.note));
    case AnsweredThread(decision: final decision?):
      openDecisionHere(context, ref, decision, atThread: true);
    case AnsweredThread():
  }
}

/// Over chat [chat]'s box, where its agent answered words of yours and you
/// haven't read its answer (review-threads/p2 B; design page 62's `.ansbar`;
/// threads.md, *A reply to your note says where it is*): Answered, then a
/// chip each, its dot and what it's on, which opens its answer where it
/// stands. It opens in over the box as the first comes, the thread gliding
/// up, and folds away once you've read them all (motion.md): the chat keeps
/// no line of them. While something staged rises on the box's top edge, it
/// stands over that tab, gliding with it.
class AnsweredBar extends HookConsumerWidget {
  const AnsweredBar({super.key, required this.chat});

  final ChatId chat;

  /// How far over the box it stands, and how far apart its chips are.
  static const _over = 8.0;
  static const _apart = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final answered = ref.watch(
      chatModelProvider(
        chat,
      ).select((model) => model?.answered ?? const <AnsweredThread>[]),
    );
    final staged = useStagedRoom(context, ref, chat);
    // It opens in over the box where it will stand, and folds away there.
    return RestsOnFoot(
      child: Fold(
        fades: true,
        child: answered.isEmpty
            ? null
            : ComposerColumn(
                child: Padding(
                  padding: EdgeInsets.only(bottom: _over + staged),
                  // From the box's start, as wide as it is.
                  child: SizedBox(
                    width: double.infinity,
                    child: _Chips(answered: answered),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Answered, then a chip of each of [answered], the oldest answer first as
/// they read in the chat, on one row, each keeping its place while it
/// stands: one that comes opens in at the end, and one you've read folds
/// away where it stood, as what follows glides (motion.md), by the books a
/// list's children keep ([GlideItems]), as a [GlideColumn]'s do.
class _Chips extends StatefulWidget {
  const _Chips({required this.answered});

  /// The newest answer first, as the server tells them.
  final List<AnsweredThread> answered;

  @override
  State<_Chips> createState() => _ChipsState();
}

class _ChipsState extends State<_Chips> with TickerProviderStateMixin {
  /// The threads standing, by their keys, in the order they came.
  late var _order = _orderOf(const [], widget.answered);

  /// Their chips as they come and go: those there as the bar opens show at
  /// once.
  late final _items = GlideItems(
    vsync: this,
    children: _chips(),
    duration: Duration.zero,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );

  /// The keys of [answered] in the order they came: those of [was] that
  /// still stand where they stood, then those that came since, the oldest
  /// first.
  static List<Object> _orderOf(
    List<Object> was,
    List<AnsweredThread> answered,
  ) {
    final now = {for (final thread in answered) thread.key};
    return [
      for (final key in was)
        if (now.contains(key)) key,
      for (final thread in answered.reversed)
        if (!was.contains(thread.key)) thread.key,
    ];
  }

  /// A chip each, in [_order].
  List<Widget> _chips() {
    final byKey = {for (final thread in widget.answered) thread.key: thread};
    return [
      for (final key in _order)
        AnsweredChip(key: ValueKey(key), thread: byKey[key]!),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _items.retime(Motion.of(context).medium);
  }

  @override
  void didUpdateWidget(_Chips oldWidget) {
    super.didUpdateWidget(oldWidget);
    _items.retime(Motion.of(context).medium);
    _order = _orderOf(_order, widget.answered);
    _items.update(_chips());
  }

  @override
  void dispose() {
    _items.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // One row, as page 62 draws it (`white-space: nowrap`), which scrolls
    // across where its chips outgrow it, its wheel gliding as every
    // scroll's does: an arrival opens in at the row's end and stays where
    // it opens, and what follows one that leaves glides up to its place,
    // never into another row (motion.md).
    return LayoutBuilder(
      builder: (context, room) => GlideScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Answered',
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
            ),
            // Each opens and folds across the row, the room before it with
            // it, fading as it goes, as wide as the row at the most.
            for (final item in _items.items)
              SizeTransition(
                key: item.key,
                sizeFactor: item.size,
                axis: Axis.horizontal,
                // As tall as its chip, never the room around the row.
                fixedCrossAxisSizeFactor: 1,
                alignment: AlignmentDirectional.centerStart,
                child: FadeTransition(
                  opacity: item.size,
                  child: Padding(
                    padding: const EdgeInsets.only(left: AnsweredBar._apart),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: room.maxWidth),
                      child: item.child,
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

/// A thread its agent answered you in, on the bar over the chat's box
/// (design page 62's `.chip2`): its dot and what it's on, on the accent's
/// soft ground, as a pill. A click opens its answer where it stands
/// ([openAnswered]).
class AnsweredChip extends HookConsumerWidget {
  const AnsweredChip({super.key, required this.thread});

  final AnsweredThread thread;

  /// How tall it stands.
  static const height = 24.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, height);
    final name = answeredNameOf(ref, thread);
    final hovered = useState(false);
    return TouchTarget(
      child: Semantics(
        button: true,
        label: "$name: a reply you haven't read",
        onTap: () => openAnswered(context, ref, thread),
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: Unselected(
            child: GestureDetector(
              onTap: () => openAnswered(context, ref, thread),
              child: StateFade(
                on: hovered.value,
                builder: (context, t, row) => Container(
                  height: tall,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      palette.accentSoft,
                      Color.alphaBlend(palette.hover, palette.accentSoft),
                      t,
                    ),
                    borderRadius: BorderRadius.circular(Radii.round),
                  ),
                  child: row,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: UnreadDot.gap,
                  children: [
                    const UnreadDot(),
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          height: 1,
                          color: palette.ink,
                        ),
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
