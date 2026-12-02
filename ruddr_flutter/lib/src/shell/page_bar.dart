part of 'page_pane.dart';

// The page's bar on the desktop and its app bar on the phone (design
// page 9's `.pbar`): its title, its version, what changed, Seen,
// Threads and Note.

/// The page's bar (design page 9's `.pbar`): its title (L259), the chat
/// that holds it (navigation/p6 A), given the window its file, a Markdown
/// page's at any width, and the version
/// it shows, cut at its end in a narrow panel;
/// once a version came since the one you saw, how many changes it outlines
/// and Seen; then Threads, the page's one (navigation.md, *A page's
/// questions are among its threads*), which counts its questions and
/// threads that wait on you, in the accent, and opens the margin and puts
/// it away, its icon alone docked (`#d-docked`), and Note, which turns note
/// mode on and off. Before Threads, the notes' switch, and on Together Send
/// notes with how many wait while any does, its words given the window
/// (S81). A review's has no Threads, its threads inline under their lines
/// and listed in its list's Threads (review.md, round 4; A151).
class PageBar extends StatelessWidget {
  const PageBar({
    super.key,
    required this.page,
    required this.chatName,
    required this.shown,
    required this.expanded,
    required this.changes,
    required this.canSee,
    required this.noting,
    required this.threads,
    required this.listOpen,
    required this.onSeen,
    required this.onNoting,
    required this.onList,
    required this.onBack,
    required this.onTitle,
    required this.toSend,
    this.title,
    this.chatFolder,
    this.detail,
    this.lens,
    this.backTip = 'Back to Pages',
    this.listShown = false,
    this.onShownList,
    this.post,
  });

  /// Where its ‹ goes, as its tip says it.
  final String backTip;

  /// What stands last on it, as a PR's review's Post review (S258;
  /// review.md, *Its head*); none for none.
  final Widget? post;

  /// A review's list button at its start, after ‹, over the list it shows
  /// or hides (n54; round 4's rule 18), on while [listShown]; null for a
  /// page's bar, which has none.
  final VoidCallback? onShownList;
  final bool listShown;

  final AgentPage? page;

  /// What its title says: the page's own, as its view read it (L259), or a
  /// review's (A101); null for the title the server saved of it, else its
  /// topic.
  final String? title;

  /// What it says given the window after the chat, in the file's place: a
  /// review's head and commits; null for the page's file.
  final String? detail;

  /// What stands in the changes' place, before Seen: a review's Since your
  /// review; null for the changes since you looked.
  final Widget? lens;

  /// The name of the chat that holds it, after its title; null while the
  /// window doesn't list that chat.
  final String? chatName;

  /// The folder of the chat that holds it, which a Markdown page's path is
  /// read from, as a file's line reads it ([filePlaceOf]); null while the
  /// window doesn't list that chat.
  final String? chatFolder;

  /// What its title does: go back to the message that brought the page.
  final VoidCallback? onTitle;
  final int? shown;

  /// How many of your notes on the page wait to be sent (S81).
  final int toSend;

  /// Whether the page has the window, its file named in its bar.
  final bool expanded;

  final int changes;
  final bool canSee;
  final bool noting;

  /// How many of the page's questions and threads wait on you.
  final int threads;

  /// Whether the margin shows.
  final bool listOpen;

  final VoidCallback? onSeen;

  /// Turns Note on or off; null for a page that takes no notes, one its
  /// agent dropped, whose bar has no Note.
  final VoidCallback? onNoting;

  /// Threads, which opens the margin and puts it away; null for a bar with
  /// no Threads, a review's.
  final VoidCallback? onList;

  /// Back to Pages, leaving the page from any depth (L115); null for none.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final page = this.page;
    final shown = this.shown;
    final onBack = this.onBack;
    return PanelBar(
      height: 44,
      child: Container(
        // The back arrow's icon stands about where the page's would.
        padding: EdgeInsets.fromLTRB(
          onBack != null
              ? 6
              : expanded
              ? 18
              : 14,
          0,
          12,
          0,
        ),
        decoration: BoxDecoration(
          color: palette.page,
          border: PixelBorder.of(
            context,
            bottom: BorderSide(color: palette.line),
          ),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          child: CustomMultiChildLayout(
            delegate: _BarLayout(gap: expanded ? 10 : 8),
            children: [
              // What the page is takes the room the rest leaves, its file
              // cut short first, then its end.
              LayoutId(
                id: _BarPart.title,
                child: CutRow(
                  spacing: expanded ? 10 : 8,
                  children: [
                    // Its tip says where it goes (navigation.md, *‹ goes up
                    // one level*; A79, L115).
                    if (onBack != null)
                      BackButtonGhost(label: backTip, onPressed: onBack)
                    else if (onShownList == null)
                      Glyph(Glyphs.web, size: 14, color: palette.ink3),
                    if (onShownList case final onShownList?)
                      IconButtonGhost(
                        glyph: Glyphs.panel,
                        label: 'The list: Files, Threads and Commits',
                        color: listShown ? palette.ink : null,
                        onPressed: onShownList,
                      ),
                    if (page != null) ...[
                      _TitleLink(
                        onPressed: onTitle,
                        child: Text(
                          title ?? page.titleLabel,
                          style: TextStyle(
                            fontSize: FontSizes.m,
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      // The chat that holds it (navigation/p6 A).
                      ?switch (chatName) {
                        final name? => Text(name),
                        null => null,
                      },
                      // A Markdown page's path, docked too (pages.md, *A
                      // Markdown file is a page*), as a file's line names
                      // it: its name, then its folder, which gives way
                      // first (L259).
                      if (detail == null && page.markdown)
                        Flexible(
                          child: switch (filePlaceOf(
                            page.file,
                            chatFolder: chatFolder,
                          )) {
                            (:final name, :final folder) => FileName(
                              name: name,
                              folder: folder,
                            ),
                          },
                        )
                      else if (expanded)
                        Flexible(
                          child: Text(
                            detail ?? page.file,
                            style: const TextStyle(
                              fontFamily: Fonts.mono,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                    ],
                    if (shown != null) Text('v$shown'),
                  ],
                ),
              ),
              if (lens case final lens?)
                LayoutId(id: _BarPart.changes, child: lens)
              else if (canSee && changes > 0)
                LayoutId(
                  id: _BarPart.changes,
                  child: BarNews(
                    '$changes ${changes == 1 ? 'change' : 'changes'} '
                    'since you looked',
                  ),
                ),
              LayoutId(
                id: _BarPart.buttons,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    if (canSee)
                      Button(label: 'Seen', small: true, onPressed: onSeen),
                    // The notes' switch, and Send notes after it while notes
                    // wait (S81).
                    if (page != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _NotesSwitch(page: page),
                          _SendNotes(
                            page: page,
                            count: toSend,
                            shows: expanded,
                            gap: 8,
                          ),
                        ],
                      ),
                    if (onList case final onList?)
                      _BarButton(
                        glyph: Glyphs.thread,
                        label: 'Threads',
                        // Docked, its icon and its count alone.
                        shows: expanded,
                        count: threads == 0 ? null : threads,
                        you: true,
                        on: listOpen,
                        ghost: true,
                        onPressed: onList,
                      ),
                    if (onNoting case final onNoting?)
                      _BarButton(
                        glyph: Glyphs.notePlus,
                        label: 'Note',
                        on: noting,
                        onPressed: onNoting,
                      ),
                    ?post,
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

/// A page's title in its bar, [child], a link back to the message that
/// brought the page once [onPressed] is given (navigation.md, *A thing's
/// head carries its links*), as a decision's head links back to its card.
class _TitleLink extends StatelessWidget {
  const _TitleLink({required this.onPressed, required this.child});

  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (onPressed) {
    final onPressed? => HeadLink(
      label: 'The message that brought it',
      onPressed: onPressed,
      child: child,
    ),
    null => child,
  };
}

/// The page's bar on the phone (design page 9 v3, *Phone*): the phone's app
/// bar, with ←, which goes Back; the page's title over the version it shows
/// and its chat, muted, a Markdown page's path before them; and Threads,
/// its icon and how many of the page's
/// questions and threads wait on you, as docked, which brings them up in
/// the sheet and puts them away. A review's (A103) is its own [title] over
/// its [detail], its project and its chat, and has Note before Threads, its
/// icon with its tip, which writes a note on the review itself (A159).
///
/// Once a version came since the one you saw, Seen stands first, its icon
/// with its tip, as the desktop's bar has Seen (L262).
class PagePhoneBar extends ConsumerWidget {
  const PagePhoneBar({
    super.key,
    required this.page,
    required this.shown,
    required this.threads,
    required this.listOpen,
    required this.onList,
    required this.onTitle,
    this.title,
    this.detail,
    this.actions = const [],
    this.noting = false,
    this.onNoting,
    this.onSeen,
  });

  final AgentPage? page;
  final int? shown;
  final int threads;
  final bool listOpen;
  final VoidCallback onList;

  /// Note, on while its box is written; null for a bar with no Note.
  final bool noting;
  final VoidCallback? onNoting;

  /// Seen, which tells the server you saw the version it shows; null while
  /// nothing changed since the one you saw, and for a bar with no Seen.
  final VoidCallback? onSeen;

  /// What it holds before Threads, as a file's Wrap (review-speed/p4 n3).
  final List<Widget> actions;

  /// What its title does: go back to the chat, at the message that brought
  /// the page.
  final VoidCallback? onTitle;

  /// What it says in the page's title's place, and under it in place of
  /// its version and its chat.
  final String? title;
  final String? detail;

  /// The type size of the title (`.ab-t b`).
  static const _titleSize = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final page = this.page;
    final chat = page?.chat;
    final chatName = chat == null
        ? null
        : ref.watch(
            chatsProvider.select(
              (chats) => chats.value
                  ?.where((each) => each.id == chat)
                  .firstOrNull
                  ?.name,
            ),
          );
    // A Markdown page's path before its version (pages.md, *A Markdown file
    // is a page*).
    final under =
        detail ??
        [
          if (page != null && page.markdown) page.file,
          if (shown != null) 'v$shown',
          ?chatName,
        ].join(' · ');
    return PhoneAppBar(
      // ← leaves the page from any depth, where the system's Back goes up
      // the sheet's levels first, as Escape does (L115).
      onBack: () => Navigator.of(context).pop(),
      title: DefaultTextStyle.merge(
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _TitleLink(
              onPressed: onTitle,
              child: Text(
                title ?? page?.titleLabel ?? '',
                style: TextStyle(
                  fontSize: _titleSize,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                  color: palette.ink,
                ),
              ),
            ),
            if (under.isNotEmpty)
              Text(
                under,
                style: TextStyle(
                  fontSize: FontSizes.s,
                  height: 1.25,
                  color: palette.ink3,
                ),
              ),
          ],
        ),
      ),
      actions: [
        if (onSeen case final onSeen?)
          _BarButton(
            glyph: Glyphs.check,
            label: 'Seen',
            shows: false,
            on: false,
            ghost: true,
            height: 32,
            onPressed: onSeen,
          ),
        ...actions,
        if (onNoting case final onNoting?)
          _BarButton(
            glyph: Glyphs.notePlus,
            label: 'Note',
            shows: false,
            on: noting,
            ghost: true,
            height: 32,
            onPressed: onNoting,
          ),
        _BarButton(
          glyph: Glyphs.thread,
          label: 'Threads',
          shows: false,
          count: threads == 0 ? null : threads,
          you: true,
          on: listOpen,
          ghost: true,
          // As tall as the phone's other bar buttons (`.phone .appbar
          // .tbtn`).
          height: 32,
          onPressed: onList,
        ),
      ],
    );
  }
}

/// A button of the page's bar (design page 9's `.tbtn`): its icon, its
/// words while it [shows] them, with its tip while it doesn't, and its
/// [count], when it has one; on the raised ground, or on none until
/// hovered as a [ghost] one, and in the ink while [on], as a toggle; 28
/// points tall, unless given its [height]. A count of what waits on [you]
/// is in the accent, as a chat's door's is (design page 14's `.n.you`). A
/// toggle whose look stays is [toggled] for screen readers alone. A new
/// icon crosses into the old one, as a small change of state does
/// (motion.md).
class _BarButton extends StatefulWidget {
  const _BarButton({
    required this.glyph,
    required this.label,
    required this.on,
    required this.onPressed,
    this.shows = true,
    this.count,
    this.you = false,
    this.ghost = false,
    this.height = 28,
    this.glyphSize = 14,
    this.toggled,
  });

  final GlyphData glyph;

  /// How large its icon is: 14 points, unless given.
  final double glyphSize;
  final String label;
  final bool shows;
  final int? count;

  /// Whether [count] is of what waits on you.
  final bool you;
  final bool on;
  final bool ghost;
  final double height;
  final VoidCallback onPressed;

  /// Whether it is toggled on, as screen readers tell it, when its look
  /// doesn't: [on] otherwise.
  final bool? toggled;

  @override
  State<_BarButton> createState() => _BarButtonState();
}

class _BarButtonState extends State<_BarButton> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (ground, hover, ink) = switch (widget) {
      _BarButton(on: true) => (
        palette.ink,
        Color.lerp(palette.ink, palette.page, .12)!,
        palette.page,
      ),
      _BarButton(ghost: true) => (
        palette.hoverRaised.withValues(alpha: 0),
        palette.hoverRaised,
        palette.ink2,
      ),
      _ => (palette.hoverRaised, palette.accentSoft, palette.ink),
    };
    final count = widget.count;
    final button = TouchTarget(
      child: Semantics(
        button: true,
        toggled: widget.toggled ?? widget.on,
        label: widget.shows ? null : widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onPressed,
            child: StateFade(
              on: _hovered,
              builder: (context, t, row) => Container(
                height: widget.height,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Color.lerp(ground, hover, t),
                  borderRadius: BorderRadius.circular(Radii.control),
                ),
                child: row,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  AnimatedSwitcher(
                    duration: Motion.of(context).short,
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.reverseCurve,
                    child: Glyph(
                      key: ValueKey(widget.glyph),
                      widget.glyph,
                      size: widget.glyphSize,
                      color: ink,
                    ),
                  ),
                  if (widget.shows)
                    Text(
                      widget.label,
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        fontWeight: FontWeight.w500,
                        height: 1,
                        color: ink,
                      ),
                    ),
                  if (count != null)
                    CountPill(
                      count,
                      across: 16,
                      side: 4,
                      decoration: BoxDecoration(
                        color: widget.you
                            ? palette.accent
                            : widget.on
                            ? palette.page
                            : palette.hoverRaised,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        height: 1,
                        color: widget.you ? palette.onAccent : palette.ink,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return widget.shows
        ? button
        : Tooltip(message: widget.label, child: button);
  }
}

/// The bar's parts, as [_BarLayout] places them.
enum _BarPart { title, changes, buttons }

/// Lays the bar out as a row [gap] apart: the buttons at its end, whole;
/// what changed before them, whole while it fits, cut short once the panel
/// is too narrow for it; and what the page is in the room left, cut first.
class _BarLayout extends MultiChildLayoutDelegate {
  _BarLayout({required this.gap});

  final double gap;

  @override
  void performLayout(Size size) {
    Offset centred(Size child, double left) =>
        Offset(left, (size.height - child.height) / 2);
    final loose = BoxConstraints(maxHeight: size.height);
    final buttons = layoutChild(
      _BarPart.buttons,
      loose.copyWith(maxWidth: size.width),
    );
    var end = math.max(0.0, size.width - buttons.width);
    positionChild(_BarPart.buttons, centred(buttons, end));
    if (hasChild(_BarPart.changes)) {
      final changes = layoutChild(
        _BarPart.changes,
        loose.copyWith(maxWidth: math.max(0.0, end - gap)),
      );
      end = math.max(0.0, end - gap - changes.width);
      positionChild(_BarPart.changes, centred(changes, end));
    }
    final title = layoutChild(
      _BarPart.title,
      BoxConstraints.tightFor(
        width: math.max(0.0, end - gap),
      ).copyWith(maxHeight: size.height),
    );
    positionChild(_BarPart.title, centred(title, 0));
  }

  @override
  bool shouldRelayout(_BarLayout oldDelegate) => oldDelegate.gap != gap;
}

/// What came for you, in a bar's changes' place: an accent dot, then
/// [words] in the second ink, as `3 changes since you looked`, or a
/// review's `A commit waits` while one is held (A196).
class BarNews extends StatelessWidget {
  const BarNews(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        WholePixelBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.accent,
          ),
          child: const SizedBox.square(dimension: 7),
        ),
        Flexible(
          child: Text(words, style: TextStyle(color: palette.ink2)),
        ),
      ],
    );
  }
}
