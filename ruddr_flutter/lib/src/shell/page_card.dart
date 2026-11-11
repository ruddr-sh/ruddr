import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/decision.dart';
import '../model/page.dart';
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_pixels.dart';
import 'attention.dart';
import 'decisions_state.dart';
import 'info_run.dart';
import 'pages_state.dart';
import 'time.dart';

/// A page's card in the chat whose agent put it there (decisions.md, *A page
/// in the app*; A43's default 8): the decision card's frame, with Page, its
/// topic and version, and when it opened; its file; and Open page, with how
/// many of its questions wait. It is kept current from the page. On the
/// phone, which draws no page, it has no Open page. Until the window has the
/// page, it draws nothing.
class PageCardView extends ConsumerWidget {
  const PageCardView({super.key, required this.card, required this.now});

  final PageCard card;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(agentPageProvider(card.page));
    if (page == null) return const SizedBox.shrink();
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final waiting = ref
        .watch(pageQuestionsProvider(card.page))
        .where((question) => question.state == DecisionState.waiting)
        .length;
    final meta = TextStyle(
      fontSize: FontSizes.xs,
      height: 1,
      color: palette.ink3,
    );
    final waits = waiting == 0
        ? null
        : Text(
            '$waiting ${waiting == 1 ? 'question waits' : 'questions wait'}',
            style: meta,
          );
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: Sizes.of(context).cardWidth),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(Radii.float),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  border: PixelBorder.of(
                    context,
                    bottom: BorderSide(color: palette.line),
                  ),
                ),
                child: Row(
                  children: [
                    KindTag(label: 'Page', dot: palette.kind3),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'topic: ${page.topicLabel} · v${page.latestVersion}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: meta,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(stampLabel(card.at, now), style: meta),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Row(
                  spacing: 8,
                  children: [
                    Glyph(Glyphs.web, size: 14, color: palette.ink3),
                    Expanded(
                      child: Text(
                        page.file,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: Fonts.mono,
                          fontSize: FontSizes.s,
                          height: 1.35,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                child: Row(
                  children: [
                    if (!phone)
                      Button(
                        label: 'Open page',
                        look: ButtonLook.primary,
                        small: true,
                        onPressed: () => ref
                            .read(sidePanelProvider.notifier)
                            .openPage(page.id),
                      ),
                    if (!phone && waits != null) const SizedBox(width: 10),
                    ?waits,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A page's line in its chat (pages.md, *S52's rule* 8; A43's default 8):
/// your note, with the page and your words; your words in a note; or a
/// version its agent published, with the notes it answers and the
/// questions it opened. On the desktop it opens the page there: at the
/// note, or at the version. A line of its run, as a decision's is.
class PageLineView extends ConsumerWidget {
  const PageLineView({super.key, required this.line, this.resting = false});

  final PageLine line;

  /// Whether it stands for its whole run, which it opens: a chevron takes
  /// its icon's place.
  final bool resting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(agentPageProvider(line.page));
    final label = page?.topicLabel ?? 'the page';
    final entry = line.entry;
    final words = (entry.words ?? '').trim().split('\n').first;
    final row = switch (entry.kind) {
      PageEntryKind.note => InfoLineRow(
        glyph: resting ? Glyphs.chevronRight : Glyphs.pin,
        what: 'Your note on $label',
        detail: words.isEmpty ? null : InfoDetail.quote(words),
      ),
      PageEntryKind.write => InfoLineRow(
        glyph: resting ? Glyphs.chevronRight : Glyphs.message,
        what: 'You wrote in a note on $label',
        detail: words.isEmpty ? null : InfoDetail.quote(words),
      ),
      PageEntryKind.version => InfoLineRow(
        glyph: resting ? Glyphs.chevronRight : Glyphs.history,
        what: '$label v${entry.version}',
        detail: switch (versionSummary(entry)) {
          final summary? => InfoDetail.plain(summary),
          null => null,
        },
      ),
      PageEntryKind.reply ||
      PageEntryKind.resolve ||
      PageEntryKind.read => null,
    };
    if (row == null) return const SizedBox.shrink();
    // Resting, the line opens its run; the phone draws no page.
    if (resting || FormFactor.of(context) == FormFactor.phone || page == null) {
      return row;
    }
    final panel = ref.read(sidePanelProvider.notifier);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => panel.openPage(
          page.id,
          shows: switch (entry.note) {
            final note? => PageNoteShows(note),
            null => const PageList(),
          },
        ),
        child: row,
      ),
    );
  }
}

/// What a version's entry says after its number: the notes it answers and
/// the questions it opened, as `answers 2 notes · P9 opened`; null when
/// it says neither.
String? versionSummary(PageEntry entry) {
  final answers = entry.answers.length;
  final parts = [
    if (answers > 0) 'answers $answers ${answers == 1 ? 'note' : 'notes'}',
    if (entry.opened.isNotEmpty)
      '${entry.opened.map((code) => code.toUpperCase()).join(', ')} opened',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}
