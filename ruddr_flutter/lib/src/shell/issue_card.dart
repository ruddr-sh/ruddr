import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/thread.dart' show IssueCard;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import 'card_frame.dart';
import 'decisions_state.dart' show sidePanelProvider;
import 'message_text.dart' show gitHubTitleSpans;

/// The card of an issue you gave a chat by Start (A688; github.md, *Issues*),
/// as a review's stands there ([CardFrame]): its number, when you pressed it,
/// and its title as it was then. Open issue shows it in the chat's place, as
/// a click on its row does, or on the phone as its screen, and ‹ comes back to
/// the chat ([SidePanelNotifier.openIssue]); one of another repository than
/// the project reads now opens on GitHub.
class IssueCardView extends ConsumerWidget {
  const IssueCardView({super.key, required this.card, required this.now});

  final IssueCard card;

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CardFrame(
    item: card.id,
    kind: 'Issue',
    head: '#${card.number}',
    at: card.at,
    now: now,
    glyph: Glyphs.issue,
    title: gitHubTitleSpans(
      card.title,
      palette: Palette.of(context),
      fontSize: FontSizes.s,
    ),
    titleInWords: true,
    foot: Align(
      alignment: Alignment.centerRight,
      child: Button(
        label: 'Open issue',
        look: ButtonLook.primary,
        small: true,
        onPressed: () => ref
            .read(sidePanelProvider.notifier)
            .openIssue(card.project, card.number, repository: card.repository),
      ),
    ),
  );
}
