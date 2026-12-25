part of 'page_pane.dart';

// A Markdown file edited where you read it (docs.md, *Read, Edit,
// Markdown*, and *A Markdown file in Files*; design page 73; A268, A269):
// the half of the pane showing it, a page's or Files', which hears the
// page's blocks open and close, keeps your changes on its view's life
// ([PageEditing]), and does what its bar's switch, Discard and Save ask.

/// How a pane's edit sends your changes [sent], as Save does: to the page's
/// next version, or to the file in the folder Files picked. Made at Save's
/// click, before anything waits, of what it needs then, as the pane may go
/// before the answer comes.
typedef MarkdownSend = Future<MarkdownSaved> Function(MarkdownEdits sent);

/// A pane's edit of a Markdown file shown as its page (A268; A269 for
/// Files'): Edit has a click on a block open its lines where it stands, as
/// its Markdown, its marks muted as the composer mutes them
/// ([composerStylesOf]), styled again as you type; Esc, or a click
/// elsewhere, closes it, your words a change to the version you edit
/// ([MarkdownEdits]), and the page draws it again from its Markdown (S408's
/// pages.block). Markdown shows the whole text, a page's to edit as the
/// code view does ([PageMarkdown]), Files' in its code view. Save sends the
/// changes ([sendOf]): saved, the page reads what was written, which a
/// page outlines as it does today, and a toast says so; a change its
/// agent's words stood in the way of stays, its block open again with your
/// words, and the bar says so (docs.md, *Build notes*). Discard drops them
/// all, the page drawn as its version draws it.
mixin MarkdownEditor<W extends ConsumerStatefulWidget> on ConsumerState<W>
    implements PageEditActions {
  /// The life of the view the pane shows the file in.
  AgentPageLife get editedLife;

  /// The version you edit: the one the page shows, else, before it shows
  /// one, the one its pane reads; null for none.
  int? get editedVersion;

  /// Version [version]'s whole text; null for a file that isn't Markdown.
  Future<String?> textOf(int version);

  /// How Save sends your changes, made at its click ([MarkdownSend]).
  MarkdownSend get sendOf;

  /// Runs [future], reporting what it throws, as the pane does [doing].
  Future<void> quietly(Future<void> future, String doing);

  /// Whether Markdown edits the text, as a page's does; Files' shows the
  /// file as it stands, read-only (A269's answer 3).
  bool get editsMarkdown => true;

  PageEditing get _editing => editedLife.editing;

  /// What stands under [ComposerMarks], whose styles an open block takes.
  final marks = GlobalKey(debugLabel: "The composer's marks");

  /// The version you edit, its text read once Edit or Markdown first needs
  /// it, with your changes: the one the page shows, read again once it
  /// shows another while none of your changes holds it; null for a file
  /// that isn't Markdown, or none shown.
  Future<MarkdownEdits?> _editsNow() async {
    final shown = editedVersion;
    final had = _editing.edits;
    if (had != null && (had.version == shown || had.count > 0)) return had;
    if (shown == null) return null;
    final text = await textOf(shown);
    if (text == null) return null;
    final now = _editing.edits;
    if (now != null && (now.version == shown || now.count > 0)) return now;
    return _editing.edits = MarkdownEdits.of(shown, text);
  }

  /// What the page's view tells of your edit.
  void editHeard(PageEvent event) {
    switch (event) {
      case PageBlockClick():
        unawaited(quietly(_openBlock(event), 'while opening a block'));
      case PageBlockTyped(:final text):
        unawaited(
          quietly(
            editedLife.surface.styleBlock(text, _marksOf(text)),
            'while styling a block',
          ),
        );
      case PageBlockClosed():
        _closed(event);
      case PageSaveKey():
        save();
      default:
    }
  }

  /// Opens the block you clicked, its lines in the text you edit.
  Future<void> _openBlock(PageBlockClick click) async {
    final edits = await _editsNow();
    if (edits == null || _editing.mode != PageMode.edit || _editing.saving) {
      return;
    }
    await _openLines(edits, click.first, click.last);
  }

  Future<void> _openLines(MarkdownEdits edits, int first, int last) async {
    final lines = edits.lines;
    if (first < 1 || last < first || last > lines.length) return;
    final text = lines.sublist(first - 1, last).join('\n');
    final opened = await editedLife.surface.openBlock(
      first,
      last,
      text: text,
      marks: _marksOf(text),
    );
    if (opened) _editing.open = true;
  }

  /// [text] as the composer styles it, run by run: its marks muted, its
  /// bold, italic, struck and linked words, and its code (A268).
  List<BlockMarks> _marksOf(String text) {
    final context = marks.currentContext;
    if (context == null || text.isEmpty) return const [];
    final palette = Palette.of(context);
    final styles = composerStylesOf(
      context,
      text,
      TextStyle(color: palette.ink2, fontSize: FontSizes.m),
    );
    String marksOf(TextStyle? style) => switch (style) {
      null => '',
      final style => [
        if (style.color == palette.ink4) 'm',
        if ((style.fontWeight?.value ?? 400) >= 600) 'b',
        if (style.fontStyle == FontStyle.italic) 'i',
        if (style.fontFamily == Fonts.code) 'c',
        if (style.decoration?.contains(TextDecoration.lineThrough) ?? false)
          's',
        if (style.decoration?.contains(TextDecoration.underline) ?? false) 'u',
      ].join(),
    };
    final runs = <BlockMarks>[];
    var start = 0;
    var current = marksOf(styles.first);
    for (var at = 1; at <= text.length; at++) {
      final marks = at < text.length ? marksOf(styles[at]) : null;
      if (marks == current) continue;
      if (current.isNotEmpty) {
        runs.add((from: start, to: at, marks: current));
      }
      start = at;
      current = marks ?? '';
    }
    return runs;
  }

  /// A block closed with your words: a change to the text you edit, which
  /// the page draws again from it.
  void _closed(PageBlockClosed closed) {
    _editing.open = false;
    final edits = _editing.edits;
    if (edits == null) return;
    final next = edits.replaced(closed.first, closed.last, closed.lines);
    _editing.edits = next;
    final backend = ref.read(backendProvider);
    final surface = editedLife.surface;
    final count = closed.lines.length;
    unawaited(
      quietly(() async {
        final html = count == 0
            ? null
            : await backend.markdownBlock(
                next.text,
                from: closed.first,
                to: closed.first + count - 1,
                item: closed.item,
              );
        await surface.drawBlock(closed.id, html, first: closed.first);
      }(), 'while drawing a block again'),
    );
  }

  /// Closes the block open, keeping your words, as Esc does.
  Future<void> _closeOpen() async {
    if (!_editing.open) return;
    final closed = await editedLife.surface.closeBlock();
    _editing.open = false;
    if (closed != null) _closed(closed);
  }

  /// What your typing in the whole Markdown made of the text you edit.
  void typedMarkdown(String text) {
    final edits = _editing.edits;
    if (edits == null) return;
    final next = edits.typed(text);
    if (identical(next, edits)) return;
    _editing
      ..edits = next
      ..behind = true;
  }

  /// The page drawn again as the text you edit, once you typed in the whole
  /// Markdown, each block you changed named so.
  Future<void> _drawWhole() async {
    final edits = _editing.edits;
    if (edits == null || !_editing.behind) return;
    if (edits.changes.isEmpty) {
      // Typed back as it was: the page as its version draws it.
      _editing.behind = false;
      editedLife.drawAgain();
      return;
    }
    final html = await ref
        .read(backendProvider)
        .markdownBlock(
          edits.text,
          from: 1,
          to: math.max(1, edits.lines.length),
          item: false,
        );
    await editedLife.surface.drawAll(html ?? '', changed: edits.changedRuns);
    _editing.behind = false;
  }

  @override
  void choose(PageMode mode) =>
      unawaited(quietly(_choose(mode), 'while switching how a page reads'));

  /// Switches to [mode], as [choose] does, done once it has.
  Future<void> chooseNow(PageMode mode) => _choose(mode);

  Future<void> _choose(PageMode mode) async {
    final was = _editing.mode;
    if (mode == was) return;
    await _closeOpen();
    if (mode != PageMode.read && await _editsNow() == null) return;
    if (was == PageMode.markdown) await _drawWhole();
    // Its views take Edit as the life dresses them in it.
    _editing.mode = mode;
  }

  @override
  void discard() =>
      unawaited(quietly(_discard(), 'while dropping your changes'));

  Future<void> _discard() async {
    final edits = _editing.edits;
    if (_editing.open) await editedLife.surface.closeBlock();
    _editing.open = false;
    if (edits == null) return;
    final changed = edits.changes.isNotEmpty || _editing.behind;
    // Dropped, they hold the page no more: a newer version waiting beside
    // it takes its place, else the page loads again as its version draws
    // it, beside the one you changed, which it takes the place of once
    // painted, where you are.
    _editing
      ..edits = edits.dropped()
      ..behind = false;
    if (changed) editedLife.drawAgain();
  }

  @override
  void save() => unawaited(quietly(_save(), 'while saving your changes'));

  Future<void> _save() async {
    final editing = _editing;
    if (editing.saving) return;
    // The save is under way from your click, before anything waits, the
    // close of a block open included, so a second click finds it so and
    // does nothing; until its answer comes, the page and its Markdown take
    // no typing, so that the answer is of the text you see. The bar says
    // the newest save's outcome, the last one's refusal no more. What
    // follows is the view's life's, as the pane may go before it comes.
    final life = editedLife;
    final send = sendOf;
    editing
      ..failed = false
      ..saving = true
      ..edits = editing.edits?.unrefused();
    try {
      await _closeOpen();
      final sent = editing.edits;
      if (sent == null || sent.count == 0) return;
      final MarkdownSaved done;
      try {
        done = await send(sent);
      } on Exception {
        // It didn't save, or no answer came within the server's time (its
        // client's): the page is yours again, your words as they were, and
        // the bar says so.
        editing.failed = true;
        return;
      }
      // A page's save writes its next version, a file's none.
      if (done.saved.isNotEmpty) editing.wrote(done.version);
      if (done.refused.isEmpty) {
        // Saved, the page reads what was written (design page 73's #doc-d
        // and #files-d).
        editing
          ..clear()
          ..behind = false
          ..mode = PageMode.read;
        return;
      }
      final after = sent.savedAs(saved: done.saved, refused: done.refused);
      editing.edits = after;
      // A change its agent's words stood in the way of stays, its block
      // open again with your words (docs.md, *Build notes*), in Edit, but
      // in a Markdown you edit, which shows them; one that only took lines
      // out has none to open.
      if (editing.mode == PageMode.markdown && editsMarkdown) return;
      if (editing.mode != PageMode.edit) editing.mode = PageMode.edit;
      editing.saving = false;
      final refused = after.refusedLines
          .where((lines) => lines.last >= lines.first)
          .firstOrNull;
      if (refused == null || editing.open) return;
      final block = await life.surface.startsAt(refused.first);
      if (block == null) return;
      await _openLines(after, block.first, block.last);
    } finally {
      editing.saving = false;
    }
  }

  /// The text you edit read again, once the page shows another version
  /// while none of your words holds it, its Markdown showing it (A268).
  void versionMoved() {
    final edits = _editing.edits;
    if (edits == null || edits.version == editedVersion || _editing.holds) {
      return;
    }
    if (_editing.mode != PageMode.markdown) return;
    unawaited(quietly(_editsNow(), 'while reading a page again'));
  }
}

/// The page, and its whole Markdown over it while [editing] is in
/// Markdown, [markdown] of the text it edits (A268; design page 73's
/// #doc-c), or, not [ofEdits], of the file as it stands, as Files' code
/// view shows it (A269; #files-c): the one that comes fades in as another
/// view does (motion.md, *Another view fades in*), the Markdown going
/// forward, from below, and the page coming back, from above; the one that
/// goes only fades. The page stands under the Markdown all along, its view
/// as its life keeps it.
class PageOrMarkdown extends StatefulWidget {
  const PageOrMarkdown({
    super.key,
    required this.editing,
    required this.page,
    required this.markdown,
    this.ofEdits = true,
  });

  final PageEditing editing;
  final Widget page;

  /// The Markdown, of the text [editing] edits, null before it's read.
  final Widget? Function(MarkdownEdits? edits) markdown;

  /// Whether the Markdown is of the text you edit, which it waits for, as a
  /// page's is, whose Markdown you edit; not Files', which shows the file
  /// as it stands (A269).
  final bool ofEdits;

  @override
  State<PageOrMarkdown> createState() => _PageOrMarkdownState();
}

class _PageOrMarkdownState extends State<PageOrMarkdown>
    with SingleTickerProviderStateMixin {
  /// The page coming back as the Markdown goes, at 1 while it stands.
  late final _back = AnimationController(vsync: this, value: 1);
  late final _backCurved = CurvedAnimation(parent: _back, curve: Motion.curve);
  late final _backDown = Tween(
    begin: const Offset(0, -viewRise),
    end: Offset.zero,
  ).animate(_backCurved);
  var _markdown = false;

  @override
  void initState() {
    super.initState();
    widget.editing.addListener(_moved);
    _markdown = _shows;
  }

  @override
  void didUpdateWidget(PageOrMarkdown old) {
    super.didUpdateWidget(old);
    if (identical(old.editing, widget.editing)) return;
    old.editing.removeListener(_moved);
    widget.editing.addListener(_moved);
  }

  @override
  void dispose() {
    widget.editing.removeListener(_moved);
    _backCurved.dispose();
    _back.dispose();
    super.dispose();
  }

  bool get _shows =>
      widget.editing.mode == PageMode.markdown &&
      (!widget.ofEdits || widget.editing.edits != null);

  void _moved() {
    final shows = _shows;
    if (shows != _markdown && !shows) {
      _back
        ..duration = Motion.of(context).medium
        ..forward(from: 0);
    }
    _markdown = shows;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final text = _markdown ? widget.markdown(widget.editing.edits) : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        FadeTransition(
          opacity: _backCurved,
          child: SlideTransition(position: _backDown, child: widget.page),
        ),
        ViewSwap(
          rise: text != null ? viewRise : -viewRise,
          child: KeyedSubtree(
            key: ValueKey(text != null),
            child: text ?? const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}

/// The toast of a save from where you read the page (design page 73's
/// `.toast2`, `#doc-d`): what [words] says of the save, as Saved as v2, and
/// that its chat's agent is told what changed, at the page's foot, in its
/// middle, on the surface, its check in the positive's ink. It rises in and
/// fades out after as long as every notification stays (motion.md,
/// *Toast*).
class SavedToast extends StatelessWidget {
  const SavedToast({super.key, required this.saved, required this.words});

  final ValueNotifier<({int? version, int shown})?> saved;

  /// What it says of a save that wrote [version], a page's, or none, a
  /// file's: its words in bold, then what follows them, if anything.
  final (String, String?) Function(int? version) words;

  /// Its room from the page's foot.
  static const _foot = 22.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: _foot),
    child: ValueListenableBuilder(
      valueListenable: saved,
      builder: (context, said, _) {
        final showing = said == null ? null : ValueKey(('saved', said.shown));
        return ToastSwitcher(
          showing: showing,
          alignment: Alignment.bottomCenter,
          child: switch (said) {
            final said? => ToastStay(
              key: showing,
              shown: said.shown,
              onGone: () {
                if (saved.value?.shown == said.shown) saved.value = null;
              },
              child: _SavedPill(words: words(said.version)),
            ),
            null => const SizedBox.shrink(),
          },
        );
      },
    ),
  );
}

/// What the Saved toast says, on its pill (`.toast2`): its [words] in bold,
/// then what follows them.
class _SavedPill extends StatelessWidget {
  const _SavedPill({required this.words});

  final (String, String?) words;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (bold, after) = words;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: palette.surface,
        // What floats takes its corner (look.md, *Corners*).
        borderRadius: BorderRadius.circular(Radii.float),
        border: PixelBorder.allOf(context, color: palette.line2),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
        maxLines: 1,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Glyph(Glyphs.check, size: 14, color: palette.positive),
            Text(
              bold,
              style: TextStyle(fontWeight: FontWeight.w600, color: palette.ink),
            ),
            // Short of room, as beside a docked panel's margin, cut at their
            // end.
            if (after != null)
              Flexible(child: Text(after, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }
}
