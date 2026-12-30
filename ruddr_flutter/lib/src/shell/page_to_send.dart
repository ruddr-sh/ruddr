part of 'page_pane.dart';

// What Send notes sends, as you rest on it (A710; the owner, 2026-12-29:
// "Hovering "send notes" could show the list of notes to send"): the card a
// chat's row lists what waits in, on what the button counts.

/// What a control that sends your notes takes from the list of them that stands
/// by it ([ToSendRest]): what a long press on it does, the phone's, none while
/// nothing waits; and what it tells as what its click opened comes and goes,
/// which the list gives way to.
typedef ToSendRests = ({
  VoidCallback? onLongPress,
  ValueChanged<bool> onCovered,
});

/// [anchor], which sends what waits of your notes on [page], or gives them to
/// an agent, with the list of them: under it as the pointer rests on it, by the
/// one rule of what a hover opens ([HoverRest]), and in the phone's sheet on a
/// long press. None while nothing waits. It says what a click does, [label],
/// and its [keys], as its tip would.
class ToSendRest extends HookConsumerWidget {
  const ToSendRest({
    super.key,
    required this.page,
    required this.label,
    this.keys,
    required this.anchor,
  });

  final AgentPage page;
  final String label;
  final SingleActivator? keys;
  final Widget Function(ToSendRests rest) anchor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final any = ref.watch(
      pageNotesToSendProvider(page.id).select((count) => count > 0),
    );
    final asks = useMemoized(PopoverAsks.new);
    useEffect(() => asks.dispose, const []);
    final covered = useRef(false);
    // Where a row goes, read here: the phone's sheet stands apart from it, and
    // outlasts it.
    final showing = PageShowingScope.of(context, ref);
    final container = ProviderScope.containerOf(context, listen: false);
    return Popover(
      hover: !phone,
      opensOnRest: () =>
          !covered.value && ref.read(pageNotesToSendProvider(page.id)) > 0,
      toEnd: true,
      asks: asks,
      anchor: (context, toggle) => anchor((
        onLongPress: phone && any ? toggle : null,
        onCovered: (covers) {
          covered.value = covers;
          if (covers) asks.close();
        },
      )),
      panel: (context, close) => ToSendCard(
        page: page.id,
        label: label,
        keys: keys,
        close: close,
        onRow: (each) {
          close();
          _showToSend(container, showing, page, each, phone: phone);
        },
      ),
    );
  }
}

/// Shows [each] on [page], its thread or its question open, as its row in
/// Threads does: one on a review itself alone, as there.
void _showToSend(
  ProviderContainer container,
  PageShowing showing,
  AgentPage page,
  ToSend each, {
  required bool phone,
}) {
  final shows = switch (each) {
    NoteToSend(:final thread) => PageNoteShows(thread),
    QuestionToSend(:final question) => PageQuestionShows(question.id),
  };
  if (!page.review) return showing.showOnPage(shows);
  final alone = switch (each) {
    NoteToSend(:final thread) when !phone =>
      container.read(reviewThreadsProvider(page.id)).heldOf(thread)?.place ==
          ReviewThreadPlace.conversation,
    _ => false,
  };
  container.read(sidePanelProvider.notifier).showOnPage(shows, alone: alone);
}

/// What waits to be sent on [page], a row each, in the page's order
/// ([pageToSendProvider]): how many, then each on what it's on, then what a
/// click on what it stands by does, its [label] and its [keys]. A row tells
/// [onRow] on a click or a tap; nothing is changed from here. Past [_most] rows
/// they scroll. One sent or deleted meanwhile folds away, and with the last it
/// [close]s.
class ToSendCard extends HookConsumerWidget {
  const ToSendCard({
    super.key,
    required this.page,
    required this.label,
    this.keys,
    required this.close,
    required this.onRow,
  });

  final PageId page;
  final String label;
  final SingleActivator? keys;
  final VoidCallback close;
  final ValueChanged<ToSend> onRow;

  /// How many rows it shows at once on the desktop.
  static const _most = 10;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final review = ref.watch(
      agentPageProvider(page).select((page) => page?.review ?? false),
    );
    final now = toSendInOrder(
      ref.watch(pageToSendProvider(page)),
      reading: ref.watch(pageReadingProvider(page)),
      threads: review
          ? threadsInCode(
              ref.watch(reviewThreadsProvider(page)),
              ref.watch(reviewShownProvider(page)).value,
            )
          : null,
    );
    // It goes away whole, on what it last listed.
    final listed = useRef(now);
    if (now.isNotEmpty) listed.value = now;
    useEffect(() {
      if (now.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) close();
        });
      }
      return null;
    }, [now.isEmpty]);
    final count = notesToSendLabel(listed.value.length);
    final rows = GlideColumn(
      gap: RestCard.gap,
      children: [
        for (final each in listed.value)
          _ToSendRow(
            key: ValueKey(each.key),
            page: page,
            each: each,
            onOpen: () => onRow(each),
          ),
      ],
    );
    if (Popover.inSheet(context)) {
      return PopPanel(
        width: RestCard.width,
        children: [
          SheetTitle(
            title: Text(label),
            under: TextSpan(text: count),
          ),
          rows,
        ],
      );
    }
    return RestCard(
      title: count,
      most: RestCardRow.roomOf(context, _most),
      foot: Row(
        spacing: 8,
        children: [Text(label), if (keys case final keys?) KeyWords(keys)],
      ),
      child: rows,
    );
  }
}

/// One of what waits to be sent on [page], [each]: what it's on, as its
/// thread's row says it, an answer with the options it picks, as `P1 · A`; then
/// its words on a line, with the mark of a picture or a file it carries. One
/// you're editing says what its box holds, which goes in its place
/// ([openEditOf]). An answer with no words says its question.
class _ToSendRow extends ConsumerWidget {
  const _ToSendRow({
    super.key,
    required this.page,
    required this.each,
    required this.onOpen,
  });

  final PageId page;
  final ToSend each;
  final VoidCallback onOpen;

  String _on(WidgetRef ref) {
    switch (each) {
      case NoteToSend(:final thread):
        final note = ref
            .watch(pageViewProvider(page))
            .value
            ?.notes
            .where((note) => note.id == thread)
            .firstOrNull;
        if (note == null) return '';
        final (:element, :rest) = noteOnOf(ref, page, note);
        return onLineOf(element, rest);
      case QuestionToSend(:final question, :final entry):
        return [
          question.codeLabel,
          if (entry.kind == DecisionEntryKind.answer)
            question.kind == DecisionKind.check
                ? question.checkAnswer.given
                : entry.options.isEmpty
                ? 'none'
                : entry.options.join(', '),
        ].join(' · ');
    }
  }

  /// [text], with [pictures] pictures, on its line.
  String _line(WidgetRef ref, String text, int pictures) {
    final words = text
        .replaceAll(imageTokens, '')
        .replaceAll(RegExp(' {2,}'), ' ')
        .trim();
    if (words.isNotEmpty) return words;
    if (pictures > 0) return picturesLine(pictures);
    return switch (each) {
      QuestionToSend(:final question) => questionTextOf(ref, question),
      NoteToSend() => askedDraftLine,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final row = ref.watch(agentPageProvider(page));
    final note = row == null ? null : waitingNoteOf(row, each);
    final edit = note == null ? null : openEditOf(ref.watch, note);
    final pictures = edit?.images.length ?? each.images.length;
    Widget mark(GlyphData glyph) => Glyph(glyph, size: 12, color: palette.ink3);
    return RestCardRow(
      onOpen: onOpen,
      child: RestCardLines(
        what: Text(
          _on(ref),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        under: Row(
          spacing: 6,
          children: [
            Flexible(
              child: MessageLine(
                _line(ref, edit?.text ?? each.words, pictures),
                first: true,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (pictures > 0) mark(Glyphs.image),
            if ((edit?.chips ?? each.chips).any(
              (chip) => chip.kind == ChipKind.file,
            ))
              mark(Glyphs.file),
          ],
        ),
      ),
    );
  }
}
