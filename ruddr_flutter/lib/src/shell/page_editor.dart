part of 'page_pane.dart';

// A Markdown file edited where you read it (docs.md, *You type into the page*, and
// *A Markdown file in Files*; design pages 73 and 90; A268, A269, A758): the half of
// the pane showing it, a page's or Files', which does what its bar's switch, its
// count, Discard and Save ask of your changes, kept on its view's life
// ([PageEditing]).

/// How a pane's edit sends your changes [sent], as Save does: to the page's
/// next version, or to the file in the folder Files picked. Made at Save's
/// click, before anything waits, of what it needs then, as the pane may go
/// before the answer comes.
typedef MarkdownSend = Future<MarkdownSaved> Function(MarkdownEdits sent);

/// A pane's edit of a Markdown file shown as its page (A268; A269 for Files'):
/// Edit has you type in the page itself, and Markdown shows its whole text, a
/// page's to edit as the code view does ([PageMarkdown]), Files' in its code view,
/// both your changes to the version you edit ([PageEditing.typing]). Save sends them
/// ([sendOf]): saved, the page reads what was written, which a page outlines as it
/// does today, and a toast says so; a change its agent's words stood in the way of
/// stays, the caret at it, and the bar says so (docs.md, *Build notes*). Discard
/// drops them all, the page as its version has it.
mixin MarkdownEditor<W extends ConsumerStatefulWidget> on ConsumerState<W>
    implements PageEditActions {
  /// The life of the view the pane shows the file in.
  AgentPageLife get editedLife;

  /// How Save sends your changes, made at its click ([MarkdownSend]).
  MarkdownSend get sendOf;

  /// Whether Markdown edits the text, as a page's does; Files' shows the
  /// file as it stands, read-only (A269's answer 3).
  bool get editsMarkdown => true;

  /// Whether it's the phone's, where the keyboard waits for your first touch of the
  /// page, and what's saved or discarded is read again (design page 151; A762).
  bool get onPhone => false;

  PageEditing get _editing => editedLife.editing;

  /// What your typing in the whole Markdown made of the text you edit.
  void typedMarkdown(String text) {
    if (_editing.typing case final typing?) {
      typing.edits = typing.edits.typed(text);
    }
  }

  @override
  void choose(PageMode mode) {
    _editing.showsChanges.value = false;
    _editing.mode = mode;
    if (mode == PageMode.edit && !onPhone) editedLife.typesNow();
  }

  @override
  void showChanges() {
    final shows = !_editing.showsChanges.value;
    if (_editing.mode != PageMode.edit) choose(PageMode.edit);
    _editing.showsChanges.value = shows;
    if (onPhone) shows ? editedLife.restsKeys() : editedLife.typesNow();
  }

  @override
  void discard() => _editing.drops();

  @override
  void save() => unawaited(quietly(_save(), 'while saving your changes'));

  Future<void> _save() async {
    final life = editedLife;
    final AgentPageLife(:editing) = life;
    final typing = editing.typing;
    if (editing.saving || typing == null || editing.count == 0) return;
    // The save is under way from your click, before anything waits, so a second
    // click finds it so and does nothing; until its answer comes, the page and its
    // Markdown take no typing, so that the answer is of the text you see. The bar
    // says the newest save's outcome, the last one's refusal no more. What follows
    // is the view's life's, as the pane may go before it comes.
    final send = sendOf;
    editing.showsChanges.value = false;
    final sent = typing.edits = typing.edits.unrefused();
    editing
      ..failed = false
      ..saving = true;
    try {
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
      // What came from another device meanwhile was typed last, and stands (A772).
      if (!identical(editing.edits, sent)) return;
      if (done.refused.isEmpty) {
        // Saved, the page reads what was written (design page 73's #doc-d
        // and #files-d).
        editing.clear();
        return;
      }
      final after = typing.edits = sent.savedAs(
        saved: done.saved,
        refused: done.refused,
      );
      // A change its agent's words stood in the way of stays, the caret at your
      // words (docs.md, *Build notes*), in Edit, but in a Markdown you edit, which
      // shows them.
      if (editing.mode == PageMode.markdown && editsMarkdown) return;
      final cameBack = editing.mode != PageMode.edit;
      editing.mode = PageMode.edit;
      if (cameBack && writtenField() == null) life.typesNow();
      if (after.refusedLines.firstOrNull case final refused?) {
        typing.moveToLine(refused.first);
      }
    } finally {
      editing.saving = false;
    }
  }
}

/// The page, and its whole Markdown over it while [editing] is in
/// Markdown, [markdown] of the text it edits (A268; design page 73's
/// #doc-c), or, not [ofEdits], of the file as it stands, as Files' code
/// view shows it (A269; #files-c): the one that comes fades in as another
/// view does (motion.md, *Another view fades in*), the Markdown going
/// forward, from below, and the page coming back, from above; the one that
/// goes only fades. The page stands under the Markdown all along, its view
/// as its life keeps it, but a screen reader hears the Markdown alone, which
/// covers it.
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
          child: SlideTransition(
            position: _backDown,
            child: ExcludeSemantics(
              excluding: text != null,
              child: widget.page,
            ),
          ),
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
