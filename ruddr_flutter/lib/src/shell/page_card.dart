import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show chatsProvider;
import '../model/chat.dart';
import '../model/chat_model.dart';
import '../model/count_label.dart';
import '../model/decision.dart' show Decision, DecisionBlock;
import '../model/page.dart';
import '../model/review.dart';
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/found_words.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_line.dart';
import '../widgets/whole_pixels.dart';
import 'attention.dart';
import 'card_comes.dart';
import 'chat_models.dart';
import 'decision_card.dart';
import 'decision_view.dart';
import 'decisions_state.dart';
import 'info_run.dart';
import 'message_images.dart';
import 'message_text.dart';
import 'page_pane.dart' show questionTextOf;
import 'pages_state.dart';
import 'review_state.dart';
import 'thread_landing.dart';
import 'time.dart';

/// [page]'s kind's sign, and what opens it, wherever a page stands as a line
/// or a card (L719): a review's own, or a page's.
GlyphData pageGlyph(AgentPage page) => page.review ? Glyphs.review : Glyphs.web;
String openPageLabel(AgentPage page) =>
    page.review ? 'Open review' : 'Open page';

/// A page's card in the chat whose agent put it there (decisions.md, *A page
/// in the app*; A43's default 8): the decision card's frame, with Page, its
/// topic and version, and when it opened; its file; at its foot, as a
/// decision's card says whom it waits on, how many of its questions wait on
/// you and how many of your notes wait to be sent on it (S81), with Open
/// page; and under that, each of its questions waiting on you, in page
/// order, by its code and question, with its options' letters (asks/p1 A),
/// one that settles folding away. It stands for its questions, which get
/// no card each
/// (round 2 of design page 2, rnext 4). It is kept current from the page.
/// Open page opens it in the side panel, or on the phone full screen (L56),
/// at the first question waiting on you in page order, or at its list with
/// none. Until the window has the page, it stands as still bars while the
/// page is on its way, and fills in place as it comes ([CardComes]); one
/// that doesn't come draws nothing. A chat's work's review (S130) is a
/// line in its place, as round 3 of design page 4 draws it: Its work, its
/// folders, how many of your notes wait to be sent on it, and that it
/// opens beside the chat on the desktop or over it on the phone.
class PageCardView extends ConsumerWidget {
  const PageCardView({
    super.key,
    required this.card,
    required this.chat,
    required this.now,
    this.ringed = false,
  });

  /// What its head says before its page's topic.
  static const _topicIs = 'topic: ';

  final PageCard card;

  /// The chat whose thread holds it.
  final ChatId chat;

  final DateTime now;

  /// Whether it is ringed, as its page's title went back to it
  /// ([CardRing]).
  final bool ringed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final held = ref.watch(chatPageProvider((chat, card.page)));
    if (held == null) {
      return CardComes(
        coming: ref.watch(pageComingProvider((chat, card.page))),
      );
    }
    final page = held.page;
    // A review's card (A101) draws its head as the model holds it, which
    // says whether it's a chat's work; one git can't read keeps its card.
    // Meanwhile the review is read as its page draws it, its colours too,
    // so that it opens from the card at once (A129).
    if (page.review) ref.listen(reviewProvider(card.page), (_, _) {});
    final review = held.review;
    final palette = Palette.of(context);
    final questions = [
      for (final id in held.questions)
        ?ref.watch(chatDecisionProvider((chat, id))),
    ];
    final waiting = [
      for (final ChatDecision(:decision) in questions)
        if (decision.open && decision.needsYou) decision,
    ];
    final views = {
      for (final ChatDecision(:decision, :view) in questions) decision.id: view,
    };
    // Where its questions stand on the page, for their order alone.
    final placed = ref.watch(
      pageReadingProvider(page.id).select((reading) => reading.questions),
    );
    final meta = TextStyle(
      fontSize: FontSizes.xs,
      height: 1,
      color: palette.ink3,
    );
    void open() => openPageAt(ref, page, waiting);

    final toSend = notesToSendOn(page, held.view, [
      for (final ChatDecision(:decision, :view) in questions)
        (decision, view.thread),
    ]);
    if (review != null && review.ofWork) {
      return CardComes(
        coming: false,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: open,
            child: InfoLineRow(
              glyph: Glyphs.review,
              what: reviewTitleOf(review),
              detail: InfoDetail.plain(
                [
                  foldersLabel(review.folderCount),
                  if (toSend > 0) notesToSendLabel(toSend),
                  FormFactor.of(context) == FormFactor.phone
                      ? 'opened over the chat'
                      : 'opened beside the chat',
                ].join(' · '),
              ),
            ),
          ),
        ),
      );
    }
    // What waits on you comes and goes as a decision's card's foot does
    // ([CardFoot]); the counts themselves change with no motion (round 2's
    // motion).
    final count = waiting.length;
    final waits = count > 0 || toSend > 0;
    final foot = Row(
      key: ValueKey(waits),
      spacing: 8,
      children: [
        Expanded(
          child: !waits
              ? const SizedBox.shrink()
              : Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (count > 0)
                        DecisionPill(
                          words:
                              '${countLabel(count, 'question waits', 'questions wait')}'
                              ' on you',
                          look: DecisionStands.waits,
                        ),
                      if (toSend > 0)
                        DecisionPill(
                          words: notesToSendLabel(toSend),
                          look: DecisionStands.waits,
                        ),
                    ],
                  ),
                ),
        ),
        Button(
          label: openPageLabel(page),
          look: ButtonLook.primary,
          small: true,
          onPressed: open,
        ),
      ],
    );
    return CardComes(
      coming: false,
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: Sizes.of(context).cardWidth),
          // Ringed while its page's title went back to it.
          child: CardRing(
            on: ringed,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(Radii.card),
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
                        KindTag(
                          label: page.review ? 'Review' : 'Page',
                          dot: palette.kind3,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: WholeLine(
                            child: FoundWords(
                              item: card.id,
                              skips: page.review ? 0 : _topicIs.length,
                              child: Text(
                                // A review's head and commits (A101), as its bar
                                // says them given the window.
                                switch (review) {
                                  final review? => reviewHeadOf(review),
                                  null when page.review => '',
                                  null =>
                                    '$_topicIs${page.topicLabel} · '
                                        'v${page.latestVersion}',
                                },
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: meta,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(stampLabel(card.at, now, hours), style: meta),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                    child: Row(
                      spacing: 8,
                      children: [
                        Glyph(
                          page.review ? Glyphs.branch : Glyphs.web,
                          size: 14,
                          color: palette.ink3,
                        ),
                        Expanded(
                          child: FoundWords(
                            item: card.id,
                            child: Text.rich(
                              // A review's PR title, or its branch against its
                              // base.
                              TextSpan(
                                children: switch (review) {
                                  Review(:final title?) => gitHubTitleSpans(
                                    title,
                                    palette: palette,
                                    fontSize: FontSizes.s,
                                  ),
                                  final review? => [
                                    TextSpan(
                                      text:
                                          '${review.branch} against '
                                          '${review.baseBranch}',
                                    ),
                                  ],
                                  null when page.review => [
                                    TextSpan(text: page.topicLabel),
                                  ],
                                  null => [TextSpan(text: page.file)],
                                },
                              ),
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
                        ),
                      ],
                    ),
                  ),
                  CardFoot(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                    child: foot,
                  ),
                  // Under today's pill, each question waiting on you, as long
                  // as it waits: one that settles folds away as the card
                  // closes up under it (motion.md, *Cards*).
                  GlideColumn(
                    children: [
                      for (final question in questionsInPageOrder(
                        waiting,
                        PageReading(questions: placed),
                      ))
                        PageCardQuestion(
                          key: ValueKey(question.id),
                          code: question.codeLabel,
                          text: questionTextOf(ref, question),
                          letters: [
                            for (final option
                                in views[question.id]?.options ??
                                    const <DecisionBlock>[])
                              option.id,
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A question of a page waiting on you, as the page's card says it (the
/// asks page's `.cq`): its code and its question, on one line, and its
/// options' letters at its end, [lettersAcross] a line at the most, the
/// rest on lines under them, as a question of several choices may have a
/// dozen.
class PageCardQuestion extends StatelessWidget {
  const PageCardQuestion({
    super.key,
    required this.code,
    required this.text,
    required this.letters,
  });

  final String code;
  final String text;
  final List<String> letters;

  /// How many letters stand on a line at the most.
  static const lettersAcross = 5;

  /// A letter's chip, and the room between two.
  static const _letter = 20.0;
  static const _between = 4.0;

  /// How far in from its card's sides it stands, its corners the card's
  /// less that (look.md, *Corners*).
  static const _inCard = 12.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final letter = TextSize.box(context, _letter, fontSize: 10.5, height: 1);
    return Container(
      margin: const EdgeInsets.fromLTRB(_inCard, 0, _inCard, 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.inside(Radii.card, _inCard)),
      ),
      child: Row(
        spacing: 8,
        children: [
          Glyph(Glyphs.decide, size: 14, color: palette.accent),
          Expanded(
            child: MessageLine(
              text,
              lead: '$code · ',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: FontSizes.s,
                height: 1.35,
                color: palette.ink,
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: lettersAcross * letter + (lettersAcross - 1) * _between,
            ),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: _between,
              runSpacing: _between,
              children: [
                for (final each in letters)
                  Container(
                    width: letter,
                    height: letter,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: palette.well,
                      borderRadius: BorderRadius.circular(
                        Radii.control(letter),
                      ),
                    ),
                    child: Text(
                      each,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1,
                        fontWeight: FontWeight.w600,
                        color: palette.ink2,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A page's line in its chat (pages.md, *S52's rule* 8; A43's default 8):
/// your note, with the page and your words; your words in a note; or a
/// version its agent published, with the notes it answers and the
/// questions it opened; or its agent's drop of the page, with the
/// questions it withdrew, or its coming back (S83); or its move from one
/// chat to another (S114), which in the chat it came to names the chat it
/// came from, and in the chat it left the chat it went to; or a review's
/// close (S291), its PR's, as `#191 merged: its review closed`, or its
/// agent's, as `Review measure tokens closed`. On the desktop
/// it opens the page there: at the note, or at the version; on the phone,
/// your words' lines open it full screen. A line of its run, as a
class PageLineView extends ConsumerWidget {
  const PageLineView({
    super.key,
    required this.line,
    required this.chat,
    this.resting = false,
  });

  final PageLine line;

  /// The chat it stands in.
  final ChatId chat;

  /// Whether it stands for its whole run, which it opens: a chevron takes
  /// its icon's place.
  final bool resting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(agentPageProvider(line.page));
    final label = page?.topicLabel ?? 'the page';
    final entry = line.entry;
    final words = (entry.words ?? '').trim();
    final review = page?.review ?? false;
    // It opens the page, at the note or at the version, in the side panel
    // or on the phone full screen, as its card's Open page does (L56).
    final VoidCallback? open = switch (page) {
      final page? => () {
        // A commit's line opens its review on the commit's lens.
        if (entry case PageEntry(
          kind: PageEntryKind.commit,
          :final address?,
        ) when review) {
          ref.read(reviewPlaceProvider(page.id).notifier).showCommit(address);
        }
        ref
            .read(sidePanelProvider.notifier)
            .openPage(
              page.id,
              shows: switch (entry.note) {
                final note? => PageNoteShows(note),
                null => const PageList(),
              },
            );
      },
      null => null,
    };
    // Your own words keep their way to the page while the line rests for
    // its run, as your note's and your answer's on a decision do (A139):
    // what they're on opens it.
    final onWhat = review ? reviewLinesLabel(entry.path ?? '') : label;
    final row = switch (entry.kind) {
      // A review's names its file and lines (S115; round 2's docked state).
      PageEntryKind.note => InfoLineRow(
        glyph: resting ? Glyphs.chevronRight : Glyphs.pin,
        what: 'Your note on $onWhat',
        link: onWhat,
        onLink: open,
        detail: words.isEmpty ? null : InfoDetail.quote(words),
      ),
      PageEntryKind.write => InfoLineRow(
        glyph: resting ? Glyphs.chevronRight : Glyphs.message,
        what: 'You wrote in a note on $label',
        link: label,
        onLink: open,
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
      // Its agent dropped it, with the questions it took along, or brought
      // it back (S83).
      PageEntryKind.drop => InfoLineRow(
        glyph: resting ? Glyphs.chevronRight : Glyphs.close,
        what: 'Dropped $label',
        detail: entry.opened.isEmpty
            ? null
            : InfoDetail.plain(
                'withdrew '
                '${entry.opened.map((code) => code.toUpperCase()).join(', ')}',
              ),
      ),
      PageEntryKind.back => InfoLineRow(
        glyph: resting ? Glyphs.chevronRight : Glyphs.pages,
        what: 'Restored $label',
      ),
      // Another chat's agent opened it, which moved it there (S114): in the
      // chat it left, where it went; in the one it came to, from where.
      // Undo of Ask an agent (S567): a review given back to you, no chat
      // holding it.
      PageEntryKind.move when entry.fromChat == chat && entry.toChat == null =>
        InfoLineRow(
          glyph: resting ? Glyphs.chevronRight : Glyphs.messageOut,
          what: '$label is with you again',
        ),
      PageEntryKind.move when entry.fromChat == chat => InfoLineRow(
        glyph: resting ? Glyphs.chevronRight : Glyphs.messageOut,
        what: '$label moved to ${_chatNameOf(ref, entry.toChat)}',
      ),
      PageEntryKind.move => InfoLineRow(
        glyph: resting ? Glyphs.chevronRight : Glyphs.messageIn,
        what: '$label moved here from ${_chatNameOf(ref, entry.fromChat)}',
      ),
      // A review's new head (S115), its commit and subject.
      PageEntryKind.commit => InfoLineRow(
        glyph: resting ? Glyphs.chevronRight : Glyphs.commit,
        what: 'Commit ${shortSha(entry.address ?? '')}',
        detail: words.isEmpty ? null : InfoDetail.plain(words),
      ),
      // A review's close (S291; review.md, A PR's review closes with its
      // PR): its PR's, by its number and how it closed; its agent's, by
      // its label, as a drop names it.
      PageEntryKind.close => switch (pullNumberOf(entry.url)) {
        final number? => InfoLineRow(
          glyph: resting ? Glyphs.chevronRight : Glyphs.pullRequest,
          what:
              '#$number ${words.isEmpty ? ReviewClose.closed.name : words}: '
              'its review closed',
        ),
        null => InfoLineRow(
          glyph: resting ? Glyphs.chevronRight : Glyphs.review,
          what: '$label closed',
        ),
      },
      // A unit's reviewer's finding (S131) stands in its team's review
      // alone, and its agent's own note (S333) in its thread, never as
      // yours.
      PageEntryKind.reply ||
      PageEntryKind.agentNote ||
      PageEntryKind.resolve ||
      PageEntryKind.read ||
      PageEntryKind.delete ||
      PageEntryKind.send ||
      PageEntryKind.finding ||
      PageEntryKind.edit ||
      // A PR's review's drafts for GitHub (S258) stand in their threads.
      PageEntryKind.draft ||
      PageEntryKind.discard ||
      PageEntryKind.posted => null,
    };
    if (row == null) return const SizedBox.shrink();
    // Resting, the line opens its run, but from your words' link. Else it
    // opens its page, on the phone as on the desktop: its agent's version,
    // drop, move or commit too (A250).
    final yours =
        entry.kind == PageEntryKind.note || entry.kind == PageEntryKind.write;
    final shown = resting || open == null
        ? row
        : InfoLineOpens(onOpen: open, child: row);
    if (!yours || entry.images.isEmpty) return shown;
    // The images your note or write carried under it, as your bubble's are
    // under your words (S84; AGENTS.md, Code: one core), 6 px under the
    // line, where its words start: the page's chat keeps them, as the
    // note's thread reads them.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        shown,
        Padding(
          padding: const EdgeInsets.only(left: InfoLineRow.lead, top: 6),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 1,
            // Read by its page, wherever the server keeps them (S567).
            child: PageImages(
              page: line.page,
              child: MessageImages(
                chat: page?.chat,
                message: YourMessage(
                  id: entry.id ?? line.id,
                  at: entry.at,
                  text: entry.words ?? '',
                  images: entry.images,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The name of chat [chat] as the window lists it, else `another chat`.
String _chatNameOf(WidgetRef ref, ChatId? chat) =>
    ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == chat).firstOrNull?.name,
      ),
    ) ??
    'another chat';

/// What a version's entry says after its number: the notes it answers and
/// the questions it opened, as `answers 2 notes · P9 opened`; null when
/// it says neither.
String? versionSummary(PageEntry entry) {
  final answers = entry.answers.length;
  final parts = [
    if (answers > 0) 'answers ${countLabel(answers, 'note')}',
    if (entry.opened.isNotEmpty)
      '${entry.opened.map((code) => code.toUpperCase()).join(', ')} opened',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Opens [page] in the side panel at the first of [waiting], its questions
/// that wait, in page order, else at its list: a page card's Open page, and
/// the page's line in a chat's row's card (n17). A review that waits on
/// you opens at what waits ([ReviewPlaceNotifier.showWaiting]; A230).
void openPageAt(WidgetRef ref, AgentPage page, List<Decision> waiting) {
  if (page.review && page.waitsOnYou != null) {
    ref.read(sidePanelProvider.notifier).openPage(page.id);
    ref.read(reviewPlaceProvider(page.id).notifier).showWaiting();
    return;
  }
  final first = questionsInPageOrder(
    waiting,
    ref.read(pageReadingProvider(page.id)),
  ).firstOrNull;
  ref
      .read(sidePanelProvider.notifier)
      .openPage(
        page.id,
        shows: first == null ? const PageList() : PageQuestionShows(first.id),
      );
}
