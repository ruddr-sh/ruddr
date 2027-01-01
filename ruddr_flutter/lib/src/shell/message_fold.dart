import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/control.dart';
import '../widgets/fold.dart';
import '../widgets/still_list.dart' show StillOpens;
import 'list_groups.dart' show FoldChevron;

/// A fold of a message: the comment it's in ([FoldsOf]), and which of its folds,
/// in the order they're written.
typedef MessageFoldKey = (Object comment, int at);

/// The words under it are one comment's, known by [comment] wherever they show:
/// what you open in them stays open there, and in no other that says the same
/// (L772). Words in none, as a draft's, keep theirs while they show.
class FoldsOf extends InheritedWidget {
  const FoldsOf({super.key, required this.comment, required super.child});

  final Object comment;

  /// What a comment on lines of [page]'s review is known by, there and in its
  /// Conversation, by its [id] on GitHub.
  static Object onLines(Object? page, int id) => ('on lines', page, id);

  static Object? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FoldsOf>()?.comment;

  @override
  bool updateShouldNotify(FoldsOf oldWidget) => oldWidget.comment != comment;
}

/// The folds of GitHub's words you opened, or folded where they stood open
/// (L772): each stays so through any scroll, wherever its comment shows, while
/// the app runs, as a thread's lines do.
final messageFoldsProvider =
    NotifierProvider<MessageFolds, Map<MessageFoldKey, bool>>(MessageFolds.new);

class MessageFolds extends Notifier<Map<MessageFoldKey, bool>> {
  @override
  Map<MessageFoldKey, bool> build() => const {};

  /// Opens [fold], or folds it.
  void turns(MessageFoldKey fold, {required bool open}) =>
      state = {...state, fold: open};
}

/// What folds on GitHub, its `details`, as it folds here (design page 162): its
/// [name] after a chevron, which a press opens and folds, and under it what it
/// [holds], built once it first opens. It stands [open] from the start where it's
/// written so, until you turn it. Its name stays where you pressed it
/// ([StillOpens]).
class MessageFold extends ConsumerWidget {
  const MessageFold({
    super.key,
    required this.own,
    required this.at,
    required this.open,
    required this.gap,
    required this.name,
    required this.holds,
  });

  /// What its words are known by in no comment ([FoldsOf]), and which of their
  /// folds it is.
  final Object own;
  final int at;
  final bool open;

  /// The room over what it holds.
  final double gap;
  final Widget name;
  final Widget Function() holds;

  static const _chevron = 14.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final of = (FoldsOf._of(context) ?? own, at);
    final open =
        ref.watch(messageFoldsProvider.select((folds) => folds[of])) ??
        this.open;
    final style = DefaultTextStyle.of(context).style;
    return StillOpens(
      moves: Motion.of(context).medium,
      child: Builder(
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Control(
              onTap: () {
                StillOpens.opens(context);
                ref.read(messageFoldsProvider.notifier).turns(of, open: !open);
              },
              expanded: open,
              opaque: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  // Its glyph's own room hangs out before the words' edge.
                  Transform.translate(
                    offset: const Offset(-3, 0),
                    child: SizedBox(
                      height: TextSize.line(
                        context,
                        style.fontSize ?? FontSizes.m,
                        height: style.height ?? Fonts.height,
                      ),
                      child: Center(
                        child: FoldChevron(
                          open: open,
                          size: _chevron,
                          color: Palette.of(context).ink3,
                        ),
                      ),
                    ),
                  ),
                  Flexible(child: name),
                ],
              ),
            ),
            Fold(
              cutsOpen: false,
              child: open
                  ? Padding(
                      padding: EdgeInsets.only(top: gap),
                      child: holds(),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
