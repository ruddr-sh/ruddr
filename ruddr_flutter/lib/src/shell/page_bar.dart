part of 'page_pane.dart';

// The page's bar on the desktop and its app bar on the phone (design
// page 9's `.pbar`; page 61): its title, its version, what changed, Seen,
// Threads and Note.

/// The page's bar (design page 9's `.pbar`): what the page is, named once
/// ([_PageNamed]; page-bar/p1 A): its title (L259), the chat that holds it
/// and its file in its tip, a file of the project's path after it, and the
/// version it shows, its title cut at its end in a narrow panel;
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
    this.lensLeast = 0,
    this.waits,
    this.backTip = 'Back',
    this.listShown = false,
    this.onShownList,
    this.onGitHub,
    this.post,
    this.postWidth = 0,
    this.badges = const [],
    this.comes = false,
    this.state,
  });

  /// How a PR's review's PR stands on GitHub, right after its title (A787; page
  /// 156's `.stc`), which is cut before it: the last of the bar to go. Null for
  /// a bar of none.
  final PullChip? state;

  /// Opens a PR's review's PR on GitHub, in the browser (L753; github.md,
  /// *Pull requests*): GitHub's door, before Note; null for a bar with none.
  final VoidCallback? onGitHub;

  /// What stands whole after its title, which gives way to them, as the issues
  /// a PR's review closes (A770): as many as its room holds with its tools in
  /// ⋯, the first first, and the rest there, a row each.
  final List<BarBadge> badges;

  /// Whether it's a PR's review whose page isn't known yet (design page 138,
  /// *At the click*): its switch, Ask an agent and Note stand in their
  /// places, faded, and take no click until it is.
  final bool comes;

  /// Where its ‹ goes, as its tip says it.
  final String backTip;

  /// What stands last on it, as a PR's review's Post review (S258;
  /// review.md, *Its head*), and how wide it stands, or will, 0 for nothing;
  /// none for none.
  final Widget? post;
  final double postWidth;

  /// A review's list button at its start, after ‹, over the list it shows
  /// or hides (n54; round 4's rule 18), on while [listShown]; null for a
  /// page's bar, which has none.
  final VoidCallback? onShownList;
  final bool listShown;

  final AgentPage? page;

  /// What its title says: the page's own, as its view read it (L259), or a
  /// review's (A101); null for the title the server saved of it, else its
  /// topic.
  final List<LineRun>? title;

  /// What it says given the window after the chat, in the file's place: a
  /// review's head and commits; null for the page's file.
  final String? detail;

  /// What stands in the changes' place, before Seen: a review's Since your
  /// review; null for the changes since you looked. It's cut short before
  /// the start of the bar's title is, down to [lensLeast].
  final Widget? lens;
  final double lensLeast;

  /// What a review says waits, [CommitWaits]: after its [detail], given the
  /// window; docked, before its [lens]. Null while none does.
  final Widget? waits;

  /// The name of the chat that holds it, which its title's tip says; null
  /// while the window doesn't list that chat.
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

  /// Back to where it was opened from, leaving the page from any depth
  /// (L115); null for none. Its tip says where, [backTip].
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final page = this.page;
    final shown = this.shown;
    final onBack = this.onBack;
    final gap = expanded ? 10.0 : 8.0;
    final waits = expanded ? null : this.waits;
    final lens = this.lens;
    final button = IconButtonGhost.sideOf(small: true);
    // A review's ‹, its list's button and the start of its title
    // always stand (A513), what stands beside them giving way.
    final titleLeast = onShownList == null
        ? 0.0
        : (onBack == null ? 0 : button + gap) +
              button +
              gap +
              _PageNamed.leastOf(context, title) +
              switch (state) {
                final state? => gap + state.width,
                null => 0,
              };
    final changesLeast =
        (waits == null ? 0 : CommitWaits.least) +
        (waits == null || lens == null ? 0 : _ReviewNews.gap) +
        lensLeast;
    // How wide the first [count] of its badges stand, the room before each
    // with them.
    double badgesOf(int count) => count == 0
        ? 0
        : badges
              .take(count)
              .fold(
                gap - BarBadges.gap,
                (width, badge) => width + BarBadges.gap + badge.width,
              );
    int standing(double room) {
      final rest =
          room -
          titleLeast -
          gap -
          (changesLeast > 0 ? changesLeast + gap : 0) -
          (postWidth == 0 ? 0 : postWidth + FoldingRow.gap) -
          button;
      var count = badges.length;
      while (count > 0 && badgesOf(count) > rest) {
        count--;
      }
      return count;
    }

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
          child: _InRoom(
            // With no badge, nothing in it stands by its room.
            by: badges.isEmpty ? null : standing,
            builder: (context, stand) => CustomMultiChildLayout(
              delegate: BarLayout(
                gap: gap,
                titleLeast: titleLeast + badgesOf(stand),
                changesLeast: changesLeast,
              ),
              children: [
                // What the page is takes the room the rest leaves, its file
                // cut short first, then its title; its version whole.
                LayoutId(
                  id: BarPart.title,
                  child: CutRow(
                    spacing: gap,
                    children: [
                      // Its tip says where it goes (navigation.md, *‹ goes up
                      // one level*; A79, L115).
                      if (onBack != null)
                        BackButtonGhost(label: backTip, onPressed: onBack)
                      else if (onShownList == null)
                        Glyph(Glyphs.web, size: 14, color: palette.ink3),
                      if (onShownList case final onShownList?)
                        ListToggle(
                          label: 'The list: Files, Threads and Commits',
                          shown: listShown,
                          onPressed: onShownList,
                        ),
                      Flexible(
                        child: _PageNamed(
                          page: page,
                          title: title,
                          chatName: chatName,
                          chatFolder: chatFolder,
                          detail: detail,
                          waits: expanded ? this.waits : null,
                          state: state,
                          expanded: expanded,
                          shown: shown,
                          onTitle: onTitle,
                        ),
                      ),
                      if (stand > 0)
                        BarBadges([
                          for (final badge in badges.take(stand)) badge.badge,
                        ]),
                    ],
                  ),
                ),
                if (waits != null || lens != null)
                  LayoutId(
                    id: BarPart.changes,
                    child: _ReviewNews(waits: waits, lens: lens),
                  )
                else if (canSee && changes > 0)
                  LayoutId(
                    id: BarPart.changes,
                    child: BarNews(_sinceYouLooked(changes)),
                  ),
                LayoutId(
                  id: BarPart.buttons,
                  child: _PageButtons(
                    page: page,
                    expanded: expanded,
                    canSee: canSee,
                    onSeen: onSeen,
                    toSend: toSend,
                    threads: threads,
                    listOpen: listOpen,
                    onList: onList,
                    noting: noting,
                    onNoting: onNoting,
                    onGitHub: onGitHub,
                    post: post,
                    comes: comes,
                    headFolds: stand == badges.length
                        ? null
                        : (close) => [
                            for (final badge in badges.skip(stand))
                              badge.row(close),
                          ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What stands whole after a bar's title (A770): the [badge], how wide it is,
/// the row it is in the bar's ⋯ where there's no room for it, given what closes
/// the menu, and what a press on it [opens]; null for nothing.
typedef BarBadge = ({
  double width,
  Widget badge,
  Widget Function(VoidCallback close) row,
  VoidCallback? opens,
});

/// [badges] side by side after a bar's title ([BarBadge]).
class BarBadges extends StatelessWidget {
  const BarBadges(this.badges, {super.key});

  final List<Widget> badges;

  /// The room between them, as in a pull request's row.
  static const gap = 4.0;

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, spacing: gap, children: badges);
}

/// How many more there are than have room, "+2", after those that stand, as the
/// issues a review closes in the phone's head (A770), and an issue's pull requests
/// and agents on its row (A795): a click lists [rest], those that don't, in a menu,
/// in the phone's sheet, each a row, given what closes it. [what] each is names it
/// to a screen reader, as `more issue`.
///
/// Where none of them stands, it's their own chip, [glyph] and how many (A807); a
/// click on it opens the one there is, where [onOnly] does.
class MoreBadges extends StatelessWidget {
  const MoreBadges(
    this.rest, {
    super.key,
    required this.what,
    this.glyph,
    this.onOnly,
  });

  final List<Widget Function(VoidCallback close)> rest;
  final String what;
  final GlyphData? glyph;
  final VoidCallback? onOnly;

  /// How wide it stands with [count] more.
  static double widthOf(BuildContext context, int count) =>
      WorkChip.inLineWidthOf(context, _labelOf(count), glyph: false);

  static String _labelOf(int count) => '+$count';

  /// How many of [badges] stand in [room], with this after them where they
  /// don't all: none, this alone, where not even one does.
  static int standIn(BuildContext context, double room, List<BarBadge> badges) {
    double wide(int count) =>
        badges.take(count).fold(0.0, (wide, badge) => wide + badge.width) +
        (count - 1) * BarBadges.gap;
    if (wide(badges.length) <= room) return badges.length;
    var stand = badges.length - 1;
    while (stand > 0 &&
        wide(stand) + BarBadges.gap + widthOf(context, badges.length - stand) >
            room) {
      stand--;
    }
    return stand;
  }

  @override
  Widget build(BuildContext context) {
    Widget chip(VoidCallback onTap) => Control(
      least: _touch,
      label: countLabel(rest.length, what),
      words: ControlWords.apart,
      onTap: onTap,
      child: WorkChip(
        label: glyph == null ? _labelOf(rest.length) : '${rest.length}',
        glyph: glyph,
        outlined: true,
        inLine: true,
      ),
    );
    if (onOnly case final onOnly? when rest.length == 1) return chip(onOnly);
    return Popover(
      toEnd: true,
      anchor: (context, toggle) => chip(toggle),
      panel: (context, close) =>
          MenuPanel(children: [for (final row in rest) row(close)]),
    );
  }

  /// How much touch it takes, as a badge beside it does.
  static const _touch = 32.0;
}

/// Builds [builder] with what [by] says of the width it has; with 0, whatever
/// that is, where nothing is by it.
class _InRoom extends StatelessWidget {
  const _InRoom({required this.by, required this.builder});

  final int Function(double width)? by;
  final Widget Function(BuildContext context, int stand) builder;

  @override
  Widget build(BuildContext context) => switch (by) {
    final by? => LayoutBuilder(
      builder: (context, room) => builder(context, by(room.maxWidth)),
    ),
    null => builder(context, 0),
  };
}

/// What a page is, as its bar and the panel's head name it (design page
/// 9's `.pbar`; page 50's `.pgt`), once (pages.md, *A page's bar names it
/// once*; page-bar/p1 A, design page 61): its [title], or the one the server
/// saved of it, a link back to the message that brought it once [onTitle]
/// is given, the chat that holds it and its file in its tip ([_holderTip]);
/// then a file of the project's path ([_placeOf]); and the version it
/// [shown]. Its path gives way first, its folder before its name (L259),
/// each whole (A767), then its title, cut at its end; its version always
/// shows.
class _PageNamed extends StatelessWidget {
  const _PageNamed({
    required this.page,
    required this.title,
    required this.chatName,
    required this.chatFolder,
    required this.detail,
    required this.waits,
    required this.expanded,
    required this.shown,
    required this.onTitle,
    this.placed = true,
    this.state,
  });

  /// [PageBar.state].
  final PullChip? state;

  /// Whether its file's path may stand after its title: not while its head
  /// folds what leaves after it ([PageHeadTitle.placed]).
  final bool placed;

  final AgentPage? page;
  final List<LineRun>? title;
  final String? chatName;
  final String? chatFolder;
  final String? detail;

  /// What a review given the window says waits, after its [detail].
  final Widget? waits;
  final bool expanded;
  final int? shown;
  final VoidCallback? onTitle;

  /// How many letters of a review's title its bar always keeps, at its
  /// start ([leastOf]).
  static const _kept = 4;

  /// How wide the start of a review's [title] stands, cut at its end, or
  /// the whole of a shorter one: what its bar keeps for it.
  static double leastOf(BuildContext context, List<LineRun>? title) {
    final words = title?.map((run) => run.words).join().characters;
    if (words == null || words.isEmpty) return 0;
    return lineWidthOf(
      context,
      words.length <= _kept ? '$words' : '${words.take(_kept)}…',
      style: PageHeadTitle._titleType,
    ).ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final page = this.page;
    final shown = this.shown;
    final gap = expanded ? 10.0 : 8.0;
    return CutRow(
      spacing: gap,
      mainAxisSize: MainAxisSize.min,
      children: [
        // A PR's is named by its row before its page is known.
        if (page != null || title != null)
          Flexible(child: _titled(palette, page, gap: gap)),
        if (shown != null) Text('v$shown'),
      ],
    );
  }

  /// Its title, then its path, which takes what room the title leaves.
  Widget _titled(Palette palette, AgentPage? page, {required double gap}) {
    final runs = title ?? page!.titleRuns;
    Widget titled = _TitleLink(
      onPressed: onTitle,
      title: runs.map((run) => run.words).join(),
      child: Text.rich(
        TextSpan(
          children: titleSpansOf(
            runs,
            palette: palette,
            fontSize: PageHeadTitle._titleType.fontSize!,
          ),
        ),
        style: PageHeadTitle._titleType.copyWith(color: palette.ink),
      ),
    );
    if (page != null) {
      if (_holderTip(chatName: chatName, file: page.file) case final tip?) {
        titled = Tip.rich(tip, child: titled);
      }
    }
    final state = this.state;
    if (page == null && state == null) return titled;
    final place = placed && page != null
        ? _placeOf(
            page,
            detail: detail,
            expanded: expanded,
            chatFolder: chatFolder,
          )
        : null;
    final waits = this.waits;
    if (place == null && waits == null && state == null) return titled;
    // The room before each goes with it.
    final before = EdgeInsetsDirectional.only(start: gap);
    return WidthBuilder(
      builder: (context, room) => CutRow(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: switch (state) {
                final state? => math.max(0, room - gap - state.width),
                null => room,
              },
            ),
            child: titled,
          ),
          if (state != null) Padding(padding: before, child: state.chip),
          if (place != null) Flexible(child: place(before)),
          if (waits != null)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: room),
              child: Padding(padding: before, child: waits),
            ),
        ],
      ),
    );
  }
}

/// What stands after a page's title in its bar: a review's [detail], its
/// head and commits, given the window; a file of the project's path
/// ([_projectFileOf]), docked too, an HTML page's as a Markdown page's
/// (pages.md, *A page's bar names it once*, *A Markdown file is a page*),
/// as a file's line names it, its name, then its folder, which leaves first,
/// whole, then the name (A767); none for a page in
/// Ruddr's own `.ruddr/pages/`. Each stands past the room before it, which
/// goes with it.
Widget Function(EdgeInsetsGeometry before)? _placeOf(
  AgentPage page, {
  required String? detail,
  required bool expanded,
  required String? chatFolder,
}) => switch ((detail, _projectFileOf(page))) {
  (final detail?, _) =>
    expanded
        ? (before) => Padding(padding: before, child: _BarCode(detail))
        : null,
  (null, final file?) => (before) {
    final (:name, :folder) = filePlaceOf(file, chatFolder: chatFolder);
    Widget whole({String? folder}) => Padding(
      padding: before,
      child: FileName(name: name, folder: folder, whole: true),
    );
    Widget orElse(Widget child, Widget instead) =>
        WholeOrElse(whole: child, instead: instead, between: false);
    final named = orElse(whole(), const SizedBox.shrink());
    return folder == null ? named : orElse(whole(folder: folder), named);
  },
  (null, null) => null,
};

/// A review's head and commits in its bar, given the window.
class _BarCode extends StatelessWidget {
  const _BarCode(this.words);

  final String words;

  @override
  Widget build(BuildContext context) => Text(
    words,
    style: const TextStyle(fontFamily: Fonts.mono, fontSize: 12.5),
  );
}

/// [page]'s file, by its path from its repository's root, while it's a file
/// of the project, which its bar names after its title; null for one in
/// Ruddr's own `.ruddr/pages/`, where `ruddr page new` writes a page's file
/// (S305) and no one opens it, and for a review, which has none.
String? _projectFileOf(AgentPage page) =>
    page.file.isEmpty || page.file.startsWith('.ruddr/pages/')
    ? null
    : page.file;

/// What a page's title's tip says (design page 61's `.tipb`): In, the chat
/// that holds it, by [chatName], in bold, then its [file], as code; either
/// alone while the other is unknown, a review having no file; null for
/// neither.
InlineSpan? _holderTip({required String? chatName, required String file}) {
  if (chatName == null && file.isEmpty) return null;
  return TextSpan(
    children: [
      if (chatName != null) ...[
        const TextSpan(text: 'In '),
        TextSpan(
          text: chatName,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        if (file.isNotEmpty) const TextSpan(text: ' · '),
      ],
      if (file.isNotEmpty)
        TextSpan(
          text: file,
          style: const TextStyle(fontFamily: Fonts.mono, fontSize: 11.5),
        ),
    ],
  );
}

/// How many changes the version shown outlines since the one you saw, as
/// [BarNews] says them in the page's bar and the panel's head.
String _sinceYouLooked(int count) =>
    '${countLabel(count, 'change')} since you looked';

/// A page's tools, in its bar and at the panel's head's end (page 50's rule
/// 25): Seen, while a version came since the one you saw; the notes'
/// switch, and Send notes after it while notes wait (S81), its words given
/// the window; Threads, the page's one, which counts its questions and
/// threads that wait on you, in the accent, and opens the margin and puts
/// it away, its icon alone docked; GitHub's door, on a PR's review (L753);
/// and Note, which turns note mode on and off; then [post], as a PR's
/// review's Post review. A bar with no [onList] has no Threads, one with no
/// [onGitHub] no door, and one with no [onNoting] no Note.
///
/// As the head's sites do in a narrow panel (live.md; page-bar/p1 A), past
/// the room for their words they stand as their icons, with their tips;
/// past the room for those, they fold into ⋯ at their end, as far as the
/// width needs, in one order: GitHub's door, Note, Send notes, Seen, the
/// notes' switch, then Threads, which you open most ([FoldingRow]). Each is its item
/// there by its name, the switch with its check while notes go together,
/// Threads with its count. ⋯ stands only while it holds one. Past them, its
/// head folds there a Markdown page's Discard, first in it, then its switch,
/// last ([edits]; A767). On a review no
/// chat holds, Ask an agent stands in Send notes' place, and folds there
/// too: its item opens its sheet under ⋯ (S567).
class _PageButtons extends HookConsumerWidget {
  const _PageButtons({
    required this.page,
    required this.expanded,
    required this.canSee,
    required this.onSeen,
    required this.toSend,
    required this.threads,
    required this.listOpen,
    required this.onList,
    required this.noting,
    required this.onNoting,
    this.onGitHub,
    this.post,
    this.comes = false,
    this.headFolds,
    this.edits,
    this.folds,
  });

  final AgentPage? page;
  final bool expanded;
  final bool canSee;
  final VoidCallback? onSeen;
  final int toSend;
  final int threads;
  final bool listOpen;
  final VoidCallback? onList;
  final bool noting;
  final VoidCallback? onNoting;

  /// [PageBar.onGitHub].
  final VoidCallback? onGitHub;
  final Widget? post;

  /// [PageBar.comes].
  final bool comes;

  /// What its head folded into ⋯ ([PageHeadButtons.headFolds]).
  final List<Widget> Function(VoidCallback close)? headFolds;

  /// What its head folded there of a Markdown page's own; null for none.
  final _FoldedEdits? edits;

  /// What its row folded and how wide it stood, as it last laid out
  /// ([PageHeadButtons.folds]); its own while none is given.
  final RowFolds? folds;

  /// Where each tool folds into ⋯, the first to fold first.
  static const _gitHubFolds = 1;
  static const _noteFolds = 2;
  static const _sendFolds = 3;
  static const _seenFolds = 4;
  static const _notesFolds = 5;
  static const _threadsFolds = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = this.page;
    final onSeen = this.onSeen;
    final onNoting = this.onNoting;
    final folds = this.folds ?? RowFolds();
    // With no agent in a PR's review, Ask an agent stands in Send notes'
    // place ([_SendNotes]); its item in ⋯ asks for its sheet there. An
    // issue's has Start in its head instead (A429).
    final asks = page != null && page.review && page.chat == null;
    // Ask an agent's sheet, asked for by its item in ⋯ or by Ctrl+Enter:
    // under ⋯ once the bar folded it, else under it in Send notes' place.
    final askedFor = useState(0);
    final askedInPlace = useState(0);
    if (page != null) {
      ref.listen(askAgentKeyProvider(page.id), (_, _) {
        if (folds.folded.contains(_sendFolds)) {
          askedFor.value++;
        } else {
          askedInPlace.value++;
        }
      });
    }
    // Send notes stands while notes wait to go together (S81).
    final sends =
        !asks && page != null && page.notes == PageNotes.together && toSend > 0;
    final headFolds = this.headFolds;
    final onGitHub = this.onGitHub;
    final door = onGitHub == null
        ? null
        : Folds(
            at: _gitHubFolds,
            child: MiddleClick(
              onPressed: onGitHub,
              child: GitHubDoor(onPressed: onGitHub),
            ),
          );
    final edits = this.edits;
    return FoldingRow(
      folds: folds,
      moreStands: headFolds != null || edits != null,
      children: [
        if (canSee)
          Folds(
            at: _seenFolds,
            child: WholeOrElse(
              whole: Button(label: 'Seen', small: true, onPressed: onSeen),
              instead: _BarButton(
                glyph: Glyphs.check,
                label: 'Seen',
                shows: false,
                on: false,
                ghost: true,
                onPressed: onSeen,
              ),
            ),
          ),
        if (page != null) ...[
          Folds(
            at: _notesFolds,
            child: _NotesSwitch(page: page),
          ),
          Folds(
            at: _sendFolds,
            joined: true,
            child: _SendNotes(
              page: page,
              count: toSend,
              shows: expanded,
              gap: 8,
              asked: askedInPlace.value,
            ),
          ),
        ],
        if (comes) ...[
          const Folds(
            at: _notesFolds,
            child: _BarButton(
              glyph: Glyphs.together,
              label: _NotesSwitch.together,
              shows: false,
              on: false,
              ghost: true,
              onPressed: null,
            ),
          ),
          Folds(
            at: _sendFolds,
            joined: true,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: _BarButton(
                glyph: Glyphs.agent,
                label: AskAgentSheet.title,
                shows: expanded,
                on: false,
                onPressed: null,
              ),
            ),
          ),
          ?door,
          const Folds(
            at: _noteFolds,
            child: _BarButton(
              glyph: Glyphs.notePlus,
              label: 'Note',
              on: false,
              folds: true,
              onPressed: null,
            ),
          ),
        ],
        if (onList case final onList?)
          Folds(
            at: _threadsFolds,
            child: ThreadsToggle(
              // Docked, its icon and its count alone.
              shows: expanded,
              count: threads,
              you: true,
              on: listOpen,
              onPressed: onList,
            ),
          ),
        if (!comes) ?door,
        if (onNoting != null)
          Folds(
            at: _noteFolds,
            child: _BarButton(
              glyph: Glyphs.notePlus,
              label: 'Note',
              on: noting,
              folds: true,
              onPressed: onNoting,
            ),
          ),
        ?post,
        Folds.more(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Ask an agent's sheet, once its item asked for it, under ⋯,
              // built as it's asked for (A318).
              if (asks)
                Positioned.fill(
                  child: AskedFor(
                    asked: askedFor.value,
                    builder: (context, asked) => AskAgentButton(
                      page: page.id,
                      project: page.project,
                      number: ref.watch(reviewPullNumberProvider(page.id)),
                      openOn: asked,
                      button: (_) =>
                          const IgnorePointer(child: SizedBox.expand()),
                    ),
                  ),
                ),
              Popover(
                toEnd: true,
                anchor: (context, toggle) => IconButtonGhost(
                  glyph: Glyphs.more,
                  label: 'More',
                  // What folded there takes no click yet.
                  onPressed: comes ? null : toggle,
                ),
                panel: (context, close) {
                  VoidCallback? then(VoidCallback? does) => does == null
                      ? null
                      : () {
                          close();
                          does();
                        };
                  final folded = folds.folded;
                  List<Widget> tools() => [
                    if (canSee && folded.contains(_seenFolds))
                      MenuItem(
                        glyph: Glyphs.check,
                        label: 'Seen',
                        onTap: then(onSeen),
                      ),
                    if (page != null && folded.contains(_notesFolds))
                      MenuItem(
                        label: 'Notes go together',
                        chosen: page.notes == PageNotes.together,
                        onTap: then(
                          () => ref
                              .read(pageActionsProvider)
                              .turnNotes(page.id, turnedNotes(page.notes)),
                        ),
                      ),
                    if (asks && folded.contains(_sendFolds))
                      MenuItem(
                        glyph: Glyphs.agent,
                        label: AskAgentSheet.title,
                        onTap: then(() => askedFor.value++),
                      ),
                    if (sends && folded.contains(_sendFolds))
                      MenuItem(
                        glyph: Glyphs.send,
                        label: sendNotesLabel,
                        keys: Keys.sendNotes,
                        gold: true,
                        onTap: then(
                          () =>
                              ref.read(pageActionsProvider).sendNotes(page.id),
                        ),
                      ),
                    if (onList != null && folded.contains(_threadsFolds))
                      MenuItem(
                        glyph: Glyphs.thread,
                        label: 'Threads',
                        trailing: threads == 0
                            ? null
                            : BarCount(threads, you: true, on: false),
                        onTap: then(onList),
                      ),
                    if (onGitHub != null && folded.contains(_gitHubFolds))
                      MenuItem(
                        glyph: Glyphs.external,
                        label: GitHubDoor.label,
                        onTap: then(onGitHub),
                      ),
                    if (onNoting != null && folded.contains(_noteFolds))
                      MenuItem(
                        glyph: Glyphs.notePlus,
                        label: 'Note',
                        chosen: noting,
                        onTap: then(onNoting),
                      ),
                  ];
                  return ListenableBuilder(
                    listenable: Listenable.merge([edits?.editing]),
                    builder: (context, _) => MenuPanel(
                      children: [
                        for (final (at, items) in [
                          if (edits != null && edits.discards)
                            PageEditsBar.discardRows(
                              edits.editing,
                              refusedOf: edits.refusedOf,
                              close: close,
                            ),
                          ?headFolds?.call(close),
                          tools(),
                          if (edits != null && edits.modes)
                            PageModeTabs.rowsOf(edits.editing, close: close),
                        ].where((items) => items.isNotEmpty).indexed) ...[
                          if (at > 0) const MenuDivider(),
                          ...items,
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What a page's head folded into its ⋯ of a Markdown page's own (A767):
/// whether its Discard, and whether its switch, both of its [editing], and
/// what it says of what the last save left out.
typedef _FoldedEdits = ({
  PageEditing editing,
  bool discards,
  bool modes,
  String Function(MarkdownEdits edits) refusedOf,
});

/// Builds [builder] with the life of the view a pane shows of [page] in
/// [owner]'s panel ([PageViews.shownOf]), null until a pane takes one, again
/// as the pane takes another and as the life moves: what the page's bar
/// read from its pane, the panel's head reads from it.
class _OfShownLife extends ConsumerWidget {
  const _OfShownLife({
    required this.owner,
    required this.page,
    required this.builder,
  });

  final Object? owner;
  final PageId page;
  final Widget Function(BuildContext context, AgentPageLife? life) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final views = ref.watch(pageViewsProvider);
    return ListenableBuilder(
      listenable: views.panes,
      builder: (context, _) => switch (views.shownOf(owner, page)) {
        final life? => ListenableBuilder(
          listenable: life,
          builder: (context, _) => builder(context, life),
        ),
        null => builder(context, null),
      },
    );
  }
}

/// The panel's ‹ with the page on screen, at the head's start (L370): back to
/// where the page was opened from, from any depth of it (L115); or first to
/// the page itself, where you left it, while its view shows another file in
/// its place ([AgentPageLife.aside]; A727).
class PageHeadBack extends ConsumerWidget {
  const PageHeadBack({super.key, required this.page, required this.owner});

  final PageId page;

  /// What the panel belongs to, whose pane of the page it reads.
  final Object? owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leaves = PanelBack(
      label: ref.backTipOf(owner, (PlaceKind.page, page)),
      onPressed: ref.read(sidePanelProvider.notifier).goBack,
    );
    final toPage = ref.watch(backToProvider((PlaceKind.page, page)));
    return _OfShownLife(
      owner: owner,
      page: page,
      builder: (context, life) => life != null && life.aside
          ? PanelBack(label: toPage, onPressed: life.comesBack)
          : leaves,
    );
  }
}

/// The page of Ruddr's at the panel's head's left (live.md, *Round 2: the
/// head beside the page*; design page 50's `.pgt`): what its bar named of
/// it ([_PageNamed]), whole, its title as its view read it (L259): as its
/// bar's title, on no ground, never as a tab, whichever is on screen (page
/// 50's rule 30, n42). While a site is open, it carries its own ×, shown
/// while the pointer rests on it as a tab's is (rule 24, n43), which closes
/// it alone and leaves the sites ([onClose]; web-nav/p2 D); its room kept
/// meanwhile, so that nothing moves under the pointer. A click on its title
/// goes back to the message that brought it while it shows; while a site
/// does, a click on it shows it ([onShow]).
class PageHeadTitle extends HookConsumerWidget {
  const PageHeadTitle({
    super.key,
    required this.page,
    required this.owner,
    required this.expanded,
    this.placed = true,
    this.onShow,
    this.onClose,
  });

  /// Whether its file's path may stand after it, in what room its words
  /// leave: not while its head folds Discard or its switch, which leave after
  /// it and come back before (A767).
  final bool placed;

  final PageId page;

  /// What the panel belongs to, whose pane of the page it reads.
  final Object? owner;
  final bool expanded;
  final VoidCallback? onShow;
  final VoidCallback? onClose;

  /// What its × says, and its tip.
  static const closeLabel = 'Close the page';

  /// The room before its words, and after them or before its ×, which
  /// stands [_closeGap] after them.
  static const _start = 8.0;
  static const _end = 8.0;
  static const _endAfterClose = 4.0;
  static const _closeGap = 7.0;

  /// How wide its words stand at the least, cut at their end, before what
  /// stands beside them folds into ⋯ (A767).
  static const _wordsLeast = 60.0;

  /// The least it takes in the panel's head ([LiveHead]) before the page's
  /// tools fold into ⋯: its [title] cut to [_wordsLeast], or to its first
  /// letter and its ellipsis in larger text, whole where it's shorter, and
  /// what stands [around] it. With neither a version nor its ×, none, so
  /// that it gives its room to the head's end first.
  static double least(
    BuildContext context, {
    required bool closes,
    required bool expanded,
    required int? shown,
    required String title,
  }) {
    if (!closes && shown == null) return 0;
    return around(context, closes: closes, expanded: expanded, shown: shown) +
        (title.isEmpty
            ? 0
            : math.min(
                _widthOf(context, title, _titleType),
                math.max(_wordsLeast, letterOf(context, title)),
              ));
  }

  /// How wide [title] stands cut to its first letter and its ellipsis, which
  /// it's never cut past while anything beside it can say less; 0 for none.
  static double letterOf(BuildContext context, String title) => title.isEmpty
      ? 0
      : _widthOf(context, '${title.characters.first}…', _titleType);

  /// What it takes in the panel's head with its [title] whole, at its
  /// size, beside what [least] keeps: what the head folds its sites, +,
  /// Reload and the page's tools for before it cuts the title
  /// (page-bar/p1 A; L452).
  static double whole(
    BuildContext context, {
    required bool closes,
    required bool expanded,
    required int? shown,
    required String title,
  }) =>
      around(context, closes: closes, expanded: expanded, shown: shown) +
      _widthOf(context, title, _titleType);

  /// The type its title stands in, over the head's, as its bar's
  /// ([_PageNamed]) sets it.
  static const _titleType = TextStyle(
    fontSize: FontSizes.m,
    fontWeight: FontWeight.w600,
  );

  /// What stands around its title: the room before it, the version
  /// [shown] whole after it, which always shows (page-bar/p1 A), and its ×
  /// while it [closes], or the room after it, each as [context]'s type sets
  /// it: what its head keeps of it past all it folds.
  static double around(
    BuildContext context, {
    required bool closes,
    required bool expanded,
    required int? shown,
  }) =>
      _start +
      (shown == null
          ? 0
          : (expanded ? 10 : 8) +
                _widthOf(
                  context,
                  'v$shown',
                  const TextStyle(fontSize: FontSizes.s),
                )) +
      (closes
          ? _closeGap +
                IconButtonGhost.sideOf(small: true, least: true) +
                _endAfterClose
          : _end);

  /// How wide [words] stand in [style] over its type, as its bar sets
  /// them, out to a whole point.
  static double _widthOf(BuildContext context, String words, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
        text: words,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final row = ref.watch(agentPageProvider(page));
    final holder = row?.chat;
    final (:chatName, :chatFolder) = holder == null
        ? (chatName: null, chatFolder: null)
        : ref.watch(
            chatsProvider.select((chats) {
              final chat = chats.value
                  ?.where((each) => each.id == holder)
                  .firstOrNull;
              return (chatName: chat?.name, chatFolder: chat?.folder);
            }),
          );
    final shows = DecisionShows.of(context, ref);
    final onShow = this.onShow;
    final onClose = this.onClose;
    final hovered = useState(false);
    return _OfShownLife(
      owner: owner,
      page: page,
      builder: (context, life) {
        final title = life == null || life.title.isEmpty ? null : life.title;
        final named = _PageNamed(
          page: row,
          title: title == null ? null : [LineRun(title)],
          chatName: chatName,
          chatFolder: chatFolder,
          detail: null,
          waits: null,
          expanded: expanded,
          placed: placed,
          shown: life?.shown,
          // Its title goes back to the message that brought it, its
          // newest card in the chat it belongs to, while it shows
          // (navigation.md, *A thing's head carries its links*).
          // A review no chat holds has no card to go back to (S567).
          onTitle: switch (row) {
            AgentPage(:final chat?, :final id) when onShow == null =>
              () => landOnCard(context, ref, chat, page: id, shows: shows),
            _ => null,
          },
        );
        Widget part = Container(
          height: 30,
          padding: EdgeInsets.fromLTRB(
            _start,
            0,
            onClose == null ? _end : _endAfterClose,
            0,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: _closeGap,
            children: [
              Flexible(child: named),
              if (onClose != null)
                Visibility.maintain(
                  visible: hovered.value,
                  child: IconButtonGhost(
                    glyph: Glyphs.x,
                    label: closeLabel,
                    least: true,
                    onPressed: onClose,
                  ),
                ),
            ],
          ),
        );
        if (onShow != null) {
          part = TouchTarget.heard(
            child: Semantics(
              button: true,
              label: 'Show the page',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onShow,
                  child: part,
                ),
              ),
            ),
          );
        }
        part = MouseRegion(
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: part,
        );
        return DefaultTextStyle.merge(
          style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          child: part,
        );
      },
    );
  }
}

/// How wide what the page of Ruddr's brings to the panel's head stands, each
/// as its type sets it, for the head to say what folds before any of it is
/// cut (L361; A767): its title cut to its first letter and its ellipsis, at its
/// least and whole, with what stands around it ([PageHeadTitle]), and that
/// alone; and your changes to it, 0 while none wait ([PageEditsBar.roomOf]).
typedef PageHeadRoom = ({
  double titleAround,
  double titleLetter,
  double titleLeast,
  double titleWhole,
  PageEditsRoom edits,
});

/// Builds [builder] with what the page of Ruddr's takes in the panel's head
/// ([PageHeadRoom]), for the version, the title and your changes the pane of
/// [page] in [owner]'s panel shows, none until a pane takes one; again only
/// as those change, as the pane takes another and as the life moves, not at
/// each of its other moves.
class PageHeadLeast extends HookConsumerWidget {
  const PageHeadLeast({
    super.key,
    required this.page,
    required this.owner,
    required this.closes,
    required this.expanded,
    required this.builder,
  });

  final PageId page;
  final Object? owner;

  /// Whether the title carries its own × ([PageHeadTitle.onClose]).
  final bool closes;
  final bool expanded;
  final Widget Function(BuildContext context, PageHeadRoom room) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final views = ref.watch(pageViewsProvider);
    final label = ref.watch(
      agentPageProvider(page).select((row) => row?.titleLabel),
    );
    final life = useListenableSelector(
      views.panes,
      () => views.shownOf(owner, page),
    );
    final shown = useListenableSelector(life, () => life?.shown);
    // Its title as [PageHeadTitle] names it: as its view read it, else as
    // the server saved it; none before its row comes.
    final read = useListenableSelector(life, () => life?.title);
    final title = label == null
        ? ''
        : (read == null || read.isEmpty ? label : read);
    final words = _editsWordsOf(ref, page);
    final editing = life?.editing;
    final edits = useListenableSelector(
      editing,
      () => switch ((editing, editing?.edits)) {
        (final editing?, final edits?) when edits.count > 0 => (
          says: PageEditsBar.saysOf(editing, edits, words.refusedOf),
          count: PageEditsBar.countOf(edits),
        ),
        _ => null,
      },
    );
    final around = PageHeadTitle.around(
      context,
      closes: closes,
      expanded: expanded,
      shown: shown,
    );
    final least = PageHeadTitle.least(
      context,
      closes: closes,
      expanded: expanded,
      shown: shown,
      title: title,
    );
    return builder(context, (
      titleAround: math.min(around, least),
      titleLetter: math.min(
        around + PageHeadTitle.letterOf(context, title),
        least,
      ),
      titleLeast: least,
      titleWhole: PageHeadTitle.whole(
        context,
        closes: closes,
        expanded: expanded,
        shown: shown,
        title: title,
      ),
      edits: edits == null
          ? PageEditsBar.noRoom
          : PageEditsBar.roomOf(
              context,
              says: edits.says,
              count: edits.count,
              save: words.save,
            ),
    ));
  }
}

/// How many changes the version the page of Ruddr's on screen shows
/// outlines since the one you saw, before its tools in the panel's head
/// (page 50's rule 25); nothing while none came.
class PageHeadChanges extends ConsumerWidget {
  const PageHeadChanges({super.key, required this.page, required this.owner});

  final PageId page;
  final Object? owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seen = ref.watch(
      agentPageProvider(page).select((row) => row?.seenVersion ?? 0),
    );
    final file = ref.watch(
      pageViewProvider(page).select((view) => view.value?.file),
    );
    return _OfShownLife(
      owner: owner,
      page: page,
      builder: (context, life) {
        final shown = life?.shown;
        if (shown == null || file == null || seen == 0 || seen >= shown) {
          return const SizedBox.shrink();
        }
        return Consumer(
          builder: (context, ref, _) {
            final count =
                ref
                    .watch(pageChangesProvider((page, seen, shown, file)))
                    .value
                    ?.count ??
                0;
            return count == 0
                ? const SizedBox.shrink()
                : DefaultTextStyle.merge(
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: Palette.of(context).ink3,
                    ),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    child: BarNews(_sinceYouLooked(count)),
                  );
          },
        );
      },
    );
  }
}

/// A Markdown page's switch at the panel's head, after its title and its +
/// (docs.md, *Read, Edit, Markdown*; design page 73's `.pmode`; A268):
/// [PageModeTabs], [iconed] in a narrow panel (A767). None for an HTML page,
/// a review, one its agent dropped, or before a pane shows it.
class PageHeadMode extends ConsumerWidget {
  const PageHeadMode({
    super.key,
    required this.page,
    required this.owner,
    this.iconed = false,
  });

  final PageId page;
  final Object? owner;

  /// Whether its three stand as their icons ([PageModeTabs.iconed]).
  final bool iconed;

  /// The room before it, from the + before it (`.pb .pmode`).
  static const before = 22.0;

  /// Whether page [page] takes the switch: a Markdown page's file, kept by
  /// its chat.
  static bool takes(AgentPage? page) =>
      page != null && page.markdown && !page.review && !page.dropped;

  /// How wide it stands in [context]'s type, the room before it with it.
  static double widthIn(BuildContext context, {bool iconed = false}) =>
      before + PageModeTabs.widthIn(context, iconed: iconed);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!takes(ref.watch(agentPageProvider(page)))) {
      return const SizedBox.shrink();
    }
    return _OfShownLife(
      owner: owner,
      page: page,
      builder: (context, life) => switch (life) {
        final life? => Padding(
          padding: const EdgeInsets.only(left: before),
          child: PageModeTabs(editing: life.editing, iconed: iconed),
        ),
        null => const SizedBox.shrink(),
      },
    );
  }
}

/// A Markdown file's switch (docs.md, *Read, Edit, Markdown*, and *A
/// Markdown file in Files*; design page 73's `.pmode`; A268, A269): Read,
/// Edit and Markdown, the rail's tabs, the one [editing] reads in raised,
/// which the pane showing it switches to; [iconed], as their icons, each with
/// its tip, where a page's head has no room for their words (A767).
class PageModeTabs extends StatelessWidget {
  const PageModeTabs({super.key, required this.editing, this.iconed = false});

  final PageEditing editing;
  final bool iconed;

  /// How wide it stands in [context]'s type.
  static double widthIn(BuildContext context, {bool iconed = false}) => _tabs(
    PageMode.read,
    iconed: iconed,
    onChosen: (_) {},
  ).wholeWidthIn(context);

  /// [mode]'s icon: Markdown's is the one its button has in a review's file
  /// ([ReviewPageSwitch]).
  static GlyphData _glyphOf(PageMode mode) => switch (mode) {
    PageMode.read => Glyphs.eye,
    PageMode.edit => Glyphs.edit,
    PageMode.markdown => Glyphs.code,
  };

  /// The three as the rows of a head's ⋯ that folded them, the one [editing]
  /// reads in marked, each closing the menu ([close]) as it's picked.
  static List<Widget> rowsOf(
    PageEditing editing, {
    required VoidCallback close,
  }) => [
    for (final mode in PageMode.values)
      MenuItem(
        label: mode.label,
        chosen: editing.mode == mode,
        onTap: () {
          close();
          editing.actions?.choose(mode);
        },
      ),
  ];

  /// Its tabs, [chosen] raised, a click on one [onChosen].
  static Tabs<PageMode> _tabs(
    PageMode chosen, {
    required bool iconed,
    required ValueChanged<PageMode> onChosen,
  }) => Tabs<PageMode>(
    values: PageMode.values,
    chosen: chosen,
    labelOf: (mode) => mode.label,
    glyphOf: iconed ? _glyphOf : null,
    iconed: iconed,
    onChosen: onChosen,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: editing,
    builder: (context, _) => _tabs(
      editing.mode,
      iconed: iconed,
      onChosen: (mode) => editing.actions?.choose(mode),
    ),
  );
}

/// What the panel's head says of your changes to [page]: what its Save
/// button says, *Save as v2* writing the page's next version, and what it
/// says of those the last save left out, the chat's agent named as having
/// changed them (docs.md, *Build notes*).
({String save, String Function(MarkdownEdits edits) refusedOf}) _editsWordsOf(
  WidgetRef ref,
  PageId page,
) {
  final (:holder, :version) = ref.watch(
    agentPageProvider(
      page,
    ).select((row) => (holder: row?.chat, version: row?.latestVersion ?? 0)),
  );
  final chatName = holder == null
      ? null
      : ref.watch(
          chatsProvider.select(
            (chats) => chats.value
                ?.where((each) => each.id == holder)
                .firstOrNull
                ?.name,
          ),
        );
  return (
    save: 'Save as v${version + 1}',
    refusedOf: PageEditsBar.refusedBy(chatName),
  );
}

/// Your changes to a Markdown page, at the panel's head before its tools
/// (design page 73's `#doc-b`; A268): [PageEditsBar], as [_editsWordsOf]
/// says them, its Discard in ⋯ once the head folds it ([discards]; A767).
class PageHeadEdits extends ConsumerWidget {
  const PageHeadEdits({
    super.key,
    required this.page,
    required this.owner,
    this.discards = true,
    this.stand = PageEditsStand.whole,
  });

  final PageId page;
  final Object? owner;

  /// Whether Discard stands in it, and how much it says
  /// ([PageEditsBar.stand]).
  final bool discards;
  final PageEditsStand stand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final known = ref.watch(
      agentPageProvider(page).select((row) => row != null),
    );
    final words = _editsWordsOf(ref, page);
    return _OfShownLife(
      owner: owner,
      page: page,
      builder: (context, life) => life != null && known
          ? PageEditsBar(
              editing: life.editing,
              save: words.save,
              refusedOf: words.refusedOf,
              discards: discards,
              stand: stand,
            )
          : const SizedBox.shrink(),
    );
  }
}

/// How much your changes say in a page's head as its room goes (A767).
enum PageEditsStand {
  /// How many there are, or what became of them, and Save as the next version.
  whole,

  /// Their dot in place of their words, which its ⋯ says whole.
  dot,

  /// Their dot, and Save alone.
  short,
}

/// How wide your changes stand in a page's head ([PageEditsBar.roomOf]), no
/// Discard in them: with what they say and Save as the next version [whole];
/// at the [least] that says how many there are; and with their [dot] alone, and
/// at their shortest ([PageEditsStand]). And what Discard takes beside them.
typedef PageEditsRoom = ({
  double whole,
  double least,
  double dot,
  double short,
  double discard,
});

extension PageEditsRoomAs on PageEditsRoom {
  /// The least they take as they [stand].
  double leastAs(PageEditsStand stand) => switch (stand) {
    PageEditsStand.whole => least,
    PageEditsStand.dot => dot,
    PageEditsStand.short => short,
  };
}

/// Your changes to a Markdown file at its bar (design page 73's `#doc-b`
/// and `#files-d`; A268, A269): how many wait for Save, *1 change*, or,
/// once the last save left some out, what [refusedOf] says of them, or
/// that the last save didn't save them, on which a click shows them in the page
/// itself, or goes back to typing in it (A758); Discard, which drops them,
/// while it stands there ([discards]); and [save], which writes them,
/// *Saving…* while its answer comes. Nothing while none waits. Short of room,
/// its words are cut at their end, its buttons whole; and past that it says
/// less ([stand]).
class PageEditsBar extends StatelessWidget {
  const PageEditsBar({
    super.key,
    required this.editing,
    required this.save,
    required this.refusedOf,
    this.discards = true,
    this.stand = PageEditsStand.whole,
  });

  final PageEditing editing;

  /// What its Save button says.
  final String save;

  /// What it says of [edits], some of which the last save left out.
  final String Function(MarkdownEdits edits) refusedOf;

  /// What it says of a page's some of which the last save left out: that [chat], the
  /// one that holds it, changed them meanwhile (docs.md, *Build notes*).
  static String Function(MarkdownEdits edits) refusedBy(String? chat) =>
      (edits) =>
          '${chat ?? 'Its agent'} changed '
          '${edits.refused == 1 ? 'it' : 'them'} '
          'since v${edits.version}';

  /// Whether Discard stands in it, rather than in its head's ⋯
  /// ([discardRows]).
  final bool discards;

  /// How much it says, its words whole in its head's ⋯ ([discardRows]).
  final PageEditsStand stand;

  static const _discard = 'Discard';
  static const _save = 'Save';
  static const _saving = 'Saving…';

  /// The room between its parts, and on each side of its words.
  static const _gap = 6.0;

  /// What it takes while no change waits: nothing.
  static const PageEditsRoom noRoom = (
    whole: 0,
    least: 0,
    dot: 0,
    short: 0,
    discard: 0,
  );

  /// How wide it stands in [context]'s type, saying [says], or [count] at the
  /// least, its Save button [save], or *Saving…* where that's wider, so that
  /// nothing folds or comes back as you save.
  static PageEditsRoom roomOf(
    BuildContext context, {
    required String says,
    required String count,
    required String save,
  }) {
    double button(String label) =>
        Button.widthOf(context, label, small: true).ceilToDouble();
    double words(String words) => lineWidthOf(
      context,
      words,
      style: const TextStyle(fontSize: FontSizes.s),
    ).ceilToDouble();
    double beside(double words, String save) =>
        _gap +
        BarNews.dot +
        words +
        _gap +
        _gap +
        math.max(button(save), button(_saving));
    return (
      whole: beside(BarNews._gap + words(says), save),
      least: beside(BarNews._gap + math.min(words(says), words(count)), save),
      dot: beside(0, save),
      short: beside(0, _save),
      discard: _gap + button(_discard),
    );
  }

  /// Your changes as the items of a head's ⋯ that folded Discard: how many,
  /// or what became of them, whole ([saysRow]), then Discard, each closing the
  /// menu ([close]); none while none waits.
  static List<Widget> discardRows(
    PageEditing editing, {
    required String Function(MarkdownEdits edits) refusedOf,
    required VoidCallback close,
  }) => switch (editing.edits) {
    final edits? when edits.count > 0 => [
      saysRow(editing, edits, refusedOf, close: close),
      discardRow(editing, close: close),
    ],
    _ => const [],
  };

  /// The item of a head's ⋯ that says [edits] whole, their dot before it: a
  /// click shows them in the page, or goes back to typing in it, as one on
  /// their count in the bar does, and closes the menu ([close]). It's marked
  /// while they show.
  static Widget saysRow(
    PageEditing editing,
    MarkdownEdits edits,
    String Function(MarkdownEdits edits) refusedOf, {
    required VoidCallback close,
  }) => MenuItem(
    label: saysOf(editing, edits, refusedOf),
    lead: (size) => const Center(child: NewsDot()),
    chosen: editing.showsChanges.value,
    onTap: () {
      close();
      editing.actions?.showChanges();
    },
  );

  /// Discard as a row of a head's ⋯.
  static Widget discardRow(
    PageEditing editing, {
    required VoidCallback close,
  }) => MenuItem(
    label: _discard,
    onTap: editing.saving
        ? null
        : () {
            close();
            editing.actions?.discard();
          },
  );

  /// What it says of [edits] waiting in [editing]: how many, or, once the
  /// last save left some out, what [refusedOf] says of them, or that the
  /// last save didn't save them; as a head's ⋯ says it too, holding them.
  static String saysOf(
    PageEditing editing,
    MarkdownEdits edits,
    String Function(MarkdownEdits edits) refusedOf,
  ) => switch (edits.count) {
    _ when edits.refused > 0 => refusedOf(edits),
    final count when editing.failed =>
      "${countLabel(count, 'change')} didn't save",
    _ => countOf(edits),
  };

  /// How many [edits] are, as it says them.
  static String countOf(MarkdownEdits edits) =>
      countLabel(edits.count, 'change');

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: editing,
    builder: (context, _) {
      final edits = editing.edits;
      if (edits == null || edits.count == 0) {
        return const SizedBox.shrink();
      }
      final palette = Palette.of(context);
      final says = stand == PageEditsStand.whole;
      return DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: _gap,
          children: [
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: _gap),
                child: ValueListenableBuilder(
                  valueListenable: editing.showsChanges,
                  builder: (context, shows, words) => Tip(
                    tip: [
                      shows ? 'Go back to typing' : 'Show your changes',
                      if (editing.staysHere)
                        'kept on this device alone, as the file is over 256 KB',
                    ].join(' · '),
                    // Its dot alone takes a click as wide around it as the
                    // head's icon buttons do.
                    child: TouchTarget(
                      apart: false,
                      near: says ? null : BarNews.aroundDot,
                      child: HeadLink(
                        label:
                            'Your changes, ${saysOf(editing, edits, refusedOf)}',
                        open: shows,
                        onPressed: () => editing.actions?.showChanges(),
                        child: words!,
                      ),
                    ),
                  ),
                  child: says
                      ? BarNews(saysOf(editing, edits, refusedOf))
                      : const NewsDot(),
                ),
              ),
            ),
            if (discards)
              Button(
                label: _discard,
                look: ButtonLook.ghost,
                small: true,
                onPressed: editing.saving
                    ? null
                    : () => editing.actions?.discard(),
              ),
            // While its answer comes, the page takes no typing, and the
            // button says why. Its tip names its key (L529).
            Tip(
              tip: 'Save what you wrote',
              keys: Keys.save,
              child: Button(
                label: editing.saving
                    ? _saving
                    : stand == PageEditsStand.short
                    ? _save
                    : save,
                look: ButtonLook.primary,
                small: true,
                onPressed: editing.saving
                    ? null
                    : () => editing.actions?.save(),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// What the page of Ruddr's on screen brings to the panel's head's end
/// (live.md, *Round 2: the head beside the page*; page 50's rule 25), its
/// bar's tools ([_PageButtons]): Seen, the notes' switch, Send notes while
/// any wait, Threads and Note; and in its ⋯, what the head folded into it
/// ([headFolds], [discards], [modes]).
class PageHeadButtons extends ConsumerWidget {
  const PageHeadButtons({
    super.key,
    required this.page,
    required this.owner,
    required this.expanded,
    this.headFolds,
    this.discards = false,
    this.modes = false,
    this.folds,
  });

  /// Whether the head folded a Markdown page's Discard into its ⋯, first in
  /// it, and its switch, last (A767).
  final bool discards;
  final bool modes;

  final PageId page;
  final Object? owner;
  final bool expanded;

  /// The items of what a narrow head folded into its ⋯, its + and its
  /// sites (L361), first in it, given what closes it; null while it folded
  /// none, ⋯ then standing only for what its tools fold.
  final List<Widget> Function(VoidCallback close)? headFolds;

  /// What its tools folded and how wide they stood, as they last laid out,
  /// for its head to read (L452).
  final RowFolds? folds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = ref.watch(agentPageProvider(page));
    final seen = row?.seenVersion ?? 0;
    // Threads counts what waits on you: the page's questions and threads
    // (navigation.md, *One door per kind*; A78).
    final standing = ref.watch(pageStandingProvider(page));
    final listOpen = ref.watch(
      sidePanelProvider.select((panel) => panel.pageThreads),
    );
    final toSend = ref.watch(pageNotesToSendProvider(page));
    final panel = ref.read(sidePanelProvider.notifier);
    final words = _editsWordsOf(ref, page);
    return _OfShownLife(
      owner: owner,
      page: page,
      builder: (context, life) {
        final shown = life?.shown;
        return _PageButtons(
          page: row,
          expanded: expanded,
          canSee: shown != null && seen > 0 && seen < shown,
          onSeen: shown == null
              ? null
              : () => quietly(
                  ref
                      .read(backendProvider)
                      .seeAgentPage(
                        page,
                        version: shown,
                        upTo:
                            ref.read(pageViewProvider(page)).value?.lastEntry ??
                            0,
                      ),
                  'while marking a page seen',
                ),
          toSend: toSend,
          threads: standing.questions + standing.threads,
          listOpen: listOpen,
          onList: listOpen ? panel.closePageThreads : panel.openPageThreads,
          noting: life?.noting ?? false,
          // A page its agent dropped takes no notes (S83).
          onNoting: life == null || (row?.dropped ?? false)
              ? null
              : () =>
                    quietly(life.setNoting(!life.noting), 'while turning Note'),
          headFolds: headFolds,
          edits: switch (life?.editing) {
            final editing? when discards || modes => (
              editing: editing,
              discards: discards,
              modes: modes,
              refusedOf: words.refusedOf,
            ),
            _ => null,
          },
          folds: folds,
        );
      },
    );
  }
}

/// A page's title in its bar, [child], a link back to the message that
/// brought the page once [onPressed] is given (navigation.md, *A thing's
/// head carries its links*), as a decision's head links back to its card.
class _TitleLink extends StatelessWidget {
  const _TitleLink({
    required this.onPressed,
    required this.title,
    required this.child,
    this.heading = false,
  });

  final VoidCallback? onPressed;
  final String title;
  final Widget child;
  final bool heading;

  @override
  Widget build(BuildContext context) => switch (onPressed) {
    final onPressed? => HeadLink(
      label: 'The message that brought it',
      title: title.isEmpty ? null : title,
      headingLevel: heading ? 1 : null,
      onPressed: onPressed,
      child: child,
    ),
    null => heading ? ScreenHeading(child: child) : child,
  };
}

/// The page's bar on the phone (design page 9 v3, *Phone*): the phone's app
/// bar, with ←, which goes Back; the page's title over the version it
/// shows, muted, a file of the project's path before it, cut first, none
/// for one in Ruddr's own `.ruddr/pages/`, and no chat, as a page's bar
/// names it once (pages.md; page-bar/p1 A), the chat and the file in the
/// title's tip where a mouse rests on it, as in a desktop's window narrow
/// enough for the phone's layout; and Threads, its icon and how many of
/// the page's questions and threads wait on you, as docked, which brings
/// them up in the sheet and puts them away. A review's (A103) is its own [title] over
/// its [detail], its project, and has Note before Threads, its icon with
/// its tip, which writes a note on the review itself (A159); a PR's, ⋮ at its
/// end, whose menu opens it on GitHub (L753).
///
/// Once a version came since the one you saw, Seen stands first, its icon
/// with its tip, as the desktop's bar has Seen (L262). While your notes on
/// it wait to go together, Send notes stands before Threads, its icon and
/// how many wait (L608).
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
    this.titleLead,
    this.detail,
    this.kept,
    this.waits,
    this.onBack,
    this.stays = false,
    this.badges = const [],
    this.actions = const [],
    this.noting = false,
    this.onNoting,
    this.onSeen,
    this.onGitHub,
    this.editing,
    this.state,
  });

  /// How a PR's review's PR stands on GitHub, after what's under its title, as
  /// its project (A787; page 156's *On the phone*), which is cut before it;
  /// null for a bar of none.
  final PullChip? state;

  /// Your edit of the Markdown it's of (design page 151; A762), a page's or a file's
  /// of Files' (A769): a pen before Threads begins it, lit until you read again; and
  /// while your changes wait, what the head holds is theirs ([_PhoneEdits]). Null for
  /// what you can't edit.
  final PhoneEditing? editing;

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

  /// Opens a PR's review's PR on GitHub, from the menu of a ⋮ at its end, as
  /// a decision's bar has one (L753); null for a bar with no ⋮.
  final VoidCallback? onGitHub;

  /// What it holds before Threads, as a file's Wrap (review-speed/p4 n3).
  final List<Widget> actions;

  /// What stands under its title, last on that line, as the issues a PR's review
  /// closes (A770): the first of them that fit beside the rest of it, whole, then
  /// how many more there are, which lists them ([MoreBadges]; A807).
  final List<BarBadge> badges;

  /// What its title does: go back to the chat, at the message that brought
  /// the page.
  final VoidCallback? onTitle;

  /// What stands before its [title]: a file's mark (review.md, *File
  /// icons*).
  final Widget? titleLead;

  /// What it says in the page's title's place, and under it in place of
  /// its version and its chat.
  final List<LineRun>? title;
  final String? detail;

  /// What a review says waits, [CommitWaits], after its [detail], which is
  /// cut short before it, and its [kept]: short of room for both whole, it's
  /// its dot alone. Null while none does.
  final Widget? waits;

  /// What its ← does: null where it leaves the page's screen.
  final VoidCallback? onBack;

  /// Whether [onBack] goes back a step in the screen ([PhoneAppBar.stays]).
  final bool stays;

  /// What its [detail] ends with, whole, the detail cut short before it
  /// where both don't fit, as a closed review's close (S291).
  final String? kept;

  /// The type size of the title (`.ab-t b`).
  static const _titleSize = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (editing) {
    (:final editing, save: _, refusedOf: _, without: _) => ListenableBuilder(
      listenable: editing,
      builder: (context, _) => _built(context, ref),
    ),
    null => _built(context, ref),
  };

  Widget _built(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final page = this.page;
    final shown = this.shown;
    final chat = page?.chat;
    // The chat that holds it, for its title's tip, which a desktop's window
    // narrow enough for the phone's layout shows as the panel's head does;
    // the phone shows none (page-bar/p1 A).
    final chatName = chat == null || ref.watch(onPhoneProvider)
        ? null
        : ref.watch(
            chatsProvider.select(
              (chats) => chats.value
                  ?.where((each) => each.id == chat)
                  .firstOrNull
                  ?.name,
            ),
          );
    // A file of the project's path before its version, none in Ruddr's own
    // `.ruddr/pages/`, and no chat: a page's bar names it once (pages.md;
    // page-bar/p1 A). Its path gives way, cut at its end; its version
    // always shows.
    final path = page == null ? null : _projectFileOf(page);
    final underStyle = TextStyle(
      fontSize: FontSizes.s,
      height: 1.25,
      color: palette.ink3,
    );
    final detail = this.detail;
    final keptAfter = switch (kept) {
      final kept? when detail != null && detail.isNotEmpty => ' · $kept',
      final kept => kept,
    };
    final waits = this.waits;
    const waitsGap = 8.0;
    final Widget? under = switch (detail) {
      final detail? when waits != null => WidthBuilder(
        builder: (context, room) => CutRow(
          mainAxisSize: MainAxisSize.min,
          spacing: waitsGap,
          children: [
            if (keptAfter != null)
              Flexible(
                child: EndCut(detail, kept: keptAfter, style: underStyle),
              )
            else if (detail.isNotEmpty)
              Flexible(child: Text(detail, style: underStyle)),
            ConstrainedBox(
              // What's left beside what's kept, whole: its words, else its
              // dot alone.
              constraints: BoxConstraints(
                maxWidth: keptAfter == null
                    ? room
                    : math.max(
                        CommitWaits.least,
                        room -
                            waitsGap -
                            lineWidthOf(
                              context,
                              detail.isEmpty ? keptAfter : '…$keptAfter',
                              style: underStyle,
                            ).ceilToDouble(),
                      ),
              ),
              child: DefaultTextStyle.merge(style: underStyle, child: waits),
            ),
          ],
        ),
      ),
      final detail? when keptAfter != null => EndCut(
        detail,
        kept: keptAfter,
        style: underStyle,
      ),
      final detail? when detail.isNotEmpty => Text(detail, style: underStyle),
      final _? => null,
      null when path == null && shown == null => null,
      null => DefaultTextStyle.merge(
        style: underStyle,
        child: CutRow(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (path != null) Flexible(child: Text(path)),
            if (path != null && shown != null) const Text(' · '),
            if (shown != null) Text('v$shown'),
          ],
        ),
      ),
    };
    final runs = title ?? page?.titleRuns ?? const <LineRun>[];
    Widget titled = _TitleLink(
      onPressed: onTitle,
      title: runs.map((run) => run.words).join(),
      heading: true,
      child: Text.rich(
        TextSpan(
          children: titleSpansOf(runs, palette: palette, fontSize: _titleSize),
        ),
        style: TextStyle(
          fontSize: _titleSize,
          fontWeight: FontWeight.w600,
          height: 1.25,
          color: palette.ink,
        ),
      ),
    );
    if (page != null) {
      if (_holderTip(chatName: chatName, file: page.file) case final tip?) {
        titled = Tip.rich(tip, child: titled);
      }
    }
    if (titleLead case final lead?) {
      titled = Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          lead,
          Flexible(child: titled),
        ],
      );
    }
    final state = this.state;
    Widget? second = state == null
        ? under
        : PullUnderTitle(what: under, state: state);
    if (badges.isNotEmpty) {
      final before = second;
      // What stands before them keeps its room, whole: what it's of, a dot of
      // what waits, and its state.
      final whole = [
        if ('${detail ?? ''}${keptAfter ?? ''}' case final words
            when words.isNotEmpty)
          lineWidthOf(context, words, style: underStyle).ceilToDouble(),
        if (waits != null) CommitWaits.least,
        ?state?.width,
      ].fold(0.0, (wide, part) => wide + part + PullUnderTitle.gap);
      second = WidthBuilder(
        builder: (context, room) {
          final stand = MoreBadges.standIn(context, room - whole, badges);
          return Row(
            mainAxisSize: MainAxisSize.min,
            spacing: PullUnderTitle.gap,
            children: [
              if (before != null) Flexible(child: before),
              BarBadges([
                for (final badge in badges.take(stand)) badge.badge,
                if (stand < badges.length)
                  MoreBadges(
                    [for (final badge in badges.skip(stand)) badge.row],
                    what: stand == 0 ? 'issue' : 'more issue',
                    glyph: stand == 0 ? Glyphs.issue : null,
                    onOnly: badges.length == 1 ? badges.single.opens : null,
                  ),
              ]),
            ],
          );
        },
      );
    }
    final tools = [
      if (onSeen case final onSeen?)
        _BarButton(
          // Its own as Seen or another comes before it, which would else turn into it.
          key: const ValueKey('seen'),
          glyph: Glyphs.check,
          label: 'Seen',
          shows: false,
          on: false,
          ghost: true,
          height: 32,
          onPressed: onSeen,
        ),
      ...actions,
      if (editing?.editing case final editing?)
        _BarButton(
          key: const ValueKey('edit'),
          glyph: Glyphs.rename,
          label: 'Edit',
          shows: false,
          on: editing.mode == PageMode.edit,
          ghost: true,
          height: 32,
          onPressed: () => editing.actions?.choose(
            editing.mode == PageMode.edit ? PageMode.read : PageMode.edit,
          ),
        ),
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
      // One action with the bar's gap before it, so that Send notes'
      // comes and goes with it.
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Send notes while your notes wait, as the desktop's bar has it
          // (S81; L608); the sheet's list alone has Ask an agent.
          if (page != null && page.chat != null)
            _SendNotes(
              page: page,
              count: ref.watch(pageNotesToSendProvider(page.id)),
              shows: false,
              height: 32,
              after: PhoneAppBar.gap,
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
      ),
      if (onGitHub case final onGitHub?)
        Popover(
          toEnd: true,
          anchor: (context, toggle) => IconButtonGhost(
            glyph: Glyphs.more,
            label: 'More',
            small: false,
            onPressed: toggle,
          ),
          panel: (context, close) => MenuPanel(
            sheetTitle: SheetTitle(
              title: Text(runs.map((run) => run.words).join()),
            ),
            children: [
              MenuItem(
                glyph: Glyphs.external,
                label: GitHubDoor.label,
                onTap: () {
                  close();
                  onGitHub();
                },
              ),
            ],
          ),
        ),
    ];
    return PhoneAppBar(
      // ← leaves the page from any depth, where the system's Back goes up
      // the sheet's levels first, as Escape does (L115).
      onBack: onBack ?? () => PhoneRoute.of(context).leave(),
      stays: stays,
      title: DefaultTextStyle.merge(
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        child: ScreenHeadLines(title: titled, under: second),
      ),
      actions: switch (editing) {
        // Its tools and your changes' take each other's place as a small change of
        // state does (motion.md).
        final edit? => [
          CrossFade(
            alignment: Alignment.centerRight,
            child: KeyedSubtree(
              key: ValueKey(edit.editing.holds),
              child: edit.editing.holds
                  ? _PhoneEdits(edit: edit, threads: threads, onList: onList)
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: PhoneAppBar.gap,
                      children: tools,
                    ),
            ),
          ),
        ],
        null => tools,
      },
    );
  }
}

/// Your edit of a page, or of a file of Files', as the phone's head has it
/// ([PagePhoneBar.editing]): what its Save says, what its count says of the changes
/// the last save left out, as [PageEditsBar] does, and what there is [without] them,
/// as *the page reads as v1 has it*.
typedef PhoneEditing = ({
  PageEditing editing,
  String save,
  String Function(MarkdownEdits edits) refusedOf,
  String Function(MarkdownEdits edits) without,
});

/// Your changes to a page, at the end of the phone's head while they wait (design
/// page 151's `type`): how many, which a tap shows in the page, or goes back to
/// typing from; Save, which writes the page's next version; and ⋯, with Discard,
/// which asks first, and the Threads that stood in its place.
class _PhoneEdits extends HookWidget {
  const _PhoneEdits({
    required this.edit,
    required this.threads,
    required this.onList,
  });

  final PhoneEditing edit;
  final int threads;
  final VoidCallback onList;

  /// How much of the screen's width the count takes at the most, so that the title
  /// is still told, and what the last save left out is cut at its end; and what stands
  /// beside them all, ← and the least of the title, which the largest text leaves.
  static const _share = .32;
  static const _beside = 84.0;

  @override
  Widget build(BuildContext context) {
    final asked = useState(0);
    final (:editing, :save, :refusedOf, :without) = edit;
    final edits = editing.edits;
    if (edits == null) return const SizedBox.shrink();
    final palette = Palette.of(context);
    final says = PageEditsBar.saysOf(editing, edits, refusedOf);
    final count = countLabel(edits.count, 'change');
    final across = MediaQuery.sizeOf(context).width;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: across - _beside),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The title's end keeps clear of the count's ground.
          const SizedBox(width: PhoneAppBar.gap),
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: across * _share),
              child: ValueListenableBuilder(
                valueListenable: editing.showsChanges,
                builder: (context, shows, says) => _CountPill(
                  label: 'Your changes, $count',
                  on: shows,
                  onPressed: () => editing.actions?.showChanges(),
                  child: says!,
                ),
                child: DefaultTextStyle.merge(
                  style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  child: BarNews(says),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Button(
            label: editing.saving ? 'Saving…' : save,
            look: ButtonLook.primary,
            onPressed: editing.saving ? null : () => editing.actions?.save(),
          ),
          const SizedBox(width: PhoneAppBar.gap),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Popover(
                toEnd: true,
                anchor: (context, toggle) => IconButtonGhost(
                  glyph: Glyphs.more,
                  label: 'More',
                  small: false,
                  onPressed: toggle,
                ),
                panel: (context, close) => MenuPanel(
                  children: [
                    MenuItem(
                      glyph: Glyphs.trash,
                      label: 'Discard…',
                      negative: true,
                      onTap: editing.saving
                          ? null
                          : () {
                              close();
                              asked.value++;
                            },
                    ),
                    MenuItem(
                      glyph: Glyphs.thread,
                      label: 'Threads',
                      trailing: threads == 0
                          ? null
                          : BarCount(threads, you: true, on: false),
                      onTap: () {
                        close();
                        onList();
                      },
                    ),
                  ],
                ),
              ),
              AskedFor(
                asked: asked.value,
                builder: (context, asked) => AskOnce(
                  title: 'Discard $count?',
                  words: 'What you typed goes, and ${without(edits)}.',
                  yes: 'Discard',
                  openOn: asked,
                  onYes: () {
                    editing.actions?.discard();
                    return null;
                  },
                  anchor: (context, ask) => const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The count of your changes on the phone's head ([child]), a toggle on the raised
/// ground while the page shows them (design page 151's `.cnt`).
class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.label,
    required this.on,
    required this.onPressed,
    required this.child,
  });

  final String label;
  final bool on;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Control(
      label: label,
      toggled: on,
      on: on,
      onTap: onPressed,
      opaque: true,
      child: child,
      builder: (context, look, child) => Container(
        height: Button.height,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: palette.hoverRaised.withValues(
            alpha: palette.hoverRaised.a * look.lit,
          ),
          borderRadius: BorderRadius.circular(Radii.control(Button.height)),
        ),
        child: child,
      ),
    );
  }
}

/// A button of the page's bar (design page 9's `.tbtn`): its icon, its
/// words while it [shows] them, with its tip while it doesn't, and its
/// [count], when it has one; on the raised ground, or on none until
/// hovered as a [ghost] one, in the ink while [on], as a toggle, and on
/// the accent's gold while [gold], its count in its words' ink (design
/// page 51's `.sendgold`); 28 points tall, unless given its [height]. A
/// count of what waits on [you] is in the accent, as a chat's door's is
/// (design page 14's `.n.you`). A toggle whose look stays is [toggled] for screen
/// readers alone. A new icon crosses into the old one, as a small change
/// of state does (motion.md).
class _BarButton extends StatefulWidget {
  const _BarButton({
    super.key,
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
    this.folds = false,
    this.gold = false,
    this.tipped = true,
    this.onLongPress,
  });

  /// Whether it has its tip: not where a card says what it does as you rest on
  /// it ([ToSendRest]).
  final bool tipped;

  /// What a long press on it does, as it lists what it sends on the phone.
  final VoidCallback? onLongPress;

  /// Whether it stands on the accent, as Send notes does while notes wait
  /// to go (small/p1 A; A205).
  final bool gold;

  /// Whether its words fold past the room it's given, its icon alone with
  /// its tip, as it stands [Flexible] in a row of tools (page-bar/p1 A).
  final bool folds;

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

  /// What a click on it does; while it's null, it fades, as an off button
  /// does, and does nothing.
  final VoidCallback? onPressed;

  /// Whether it is toggled on, as screen readers tell it, when its look
  /// doesn't: [on] otherwise.
  final bool? toggled;

  @override
  State<_BarButton> createState() => _BarButtonState();
}

class _BarButtonState extends State<_BarButton> {
  var _hovered = false;

  /// Whether its words show, where it [_BarButton.shows] them: past the
  /// room it's given, they fold, its icon alone (page-bar/p1 A).
  var _worded = true;

  void _wordsShow(bool shows) {
    if (mounted && shows != _worded) setState(() => _worded = shows);
  }

  /// The room between its icon, its words and its count.
  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (ground, hover, ink) = switch (widget) {
      // As a primary button's: 12% of the ink mixed in on hover.
      _BarButton(gold: true) => (
        palette.accent,
        Color.lerp(palette.accent, palette.ink, .12)!,
        palette.onAccent,
      ),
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
    // Its words, while they show, else its tip says them.
    final named = widget.shows && (_worded || !widget.folds);
    final wordsStyle = TextStyle(
      fontSize: FontSizes.s,
      fontWeight: FontWeight.w500,
      height: 1,
      color: ink,
    );
    final words = Padding(
      padding: const EdgeInsetsDirectional.only(start: _gap),
      child: Text(
        widget.label,
        maxLines: 1,
        softWrap: false,
        style: wordsStyle,
      ),
    );
    final off = widget.onPressed == null;
    final whole = Semantics(
      button: true,
      enabled: !off,
      toggled: widget.toggled ?? widget.on,
      label: named ? null : widget.label,
      child: MouseRegion(
        cursor: off ? MouseCursor.defer : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          onLongPress: widget.onLongPress,
          child: StateFade(
            on: _hovered && !off,
            builder: (context, t, row) => Container(
              height: widget.height,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Color.lerp(ground, hover, t),
                borderRadius: BorderRadius.circular(
                  Radii.control(widget.height),
                ),
              ),
              child: row,
            ),
            // Given less than its icon, as while the panel widens or
            // narrows past it, it's cut at its end.
            child: CutRow(
              mainAxisSize: MainAxisSize.min,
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
                if (widget.shows && widget.folds)
                  Flexible(
                    child: WholeOrNone(onShows: _wordsShow, child: words),
                  )
                else if (widget.shows)
                  words,
                if (count != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: _gap),
                    // On gold, as its words are (design page 51's
                    // `.sendgold b`).
                    child: widget.gold
                        ? Text('$count', style: wordsStyle)
                        : BarCount(count, you: widget.you, on: widget.on),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    final face = StateFade(
      on: off,
      builder: (context, t, child) =>
          Opacity(opacity: 1 - .55 * t, child: child),
      child: whole,
    );
    // Its tip inside its touch room, which a touch beside it reaches, as
    // its press is (A250).
    return TouchTarget(
      child: !widget.tipped || named
          ? face
          : Tip(
              tip: widget.label,
              onPhone: true,
              excludeFromSemantics: true,
              child: face,
            ),
    );
  }
}

/// A bar button's count (design page 14's `.n`): in the accent while they
/// wait on you ([you]), else on the page's ground while its button is [on];
/// and in ⋯'s item of the tool that folded there.
class BarCount extends StatelessWidget {
  const BarCount(this.count, {super.key, required this.you, required this.on});

  final int count;
  final bool you;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return CountPill(
      count,
      across: 16,
      side: 4,
      decoration: BoxDecoration(
        color: you
            ? palette.accent
            : on
            ? palette.page
            : palette.hoverRaised,
        borderRadius: BorderRadius.circular(Radii.round),
      ),
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        height: 1,
        color: you ? palette.onAccent : palette.ink,
      ),
    );
  }
}

/// Threads in a page's bar (design page 73's `.tb`), and in Files' head
/// over a Markdown file and its margin (A301): its icon, its words while
/// [shows] and they fit, folding past its room to leave its icon, with its
/// tip (page-bar/p1 A), and its [count], in the accent where [you] is
/// what waits on you; raised while the margin it opens and puts away
/// stands ([on]).
class ThreadsToggle extends StatelessWidget {
  const ThreadsToggle({
    super.key,
    required this.count,
    required this.on,
    required this.onPressed,
    this.shows = true,
    this.you = false,
  });

  final int count;
  final bool on;
  final VoidCallback? onPressed;
  final bool shows;
  final bool you;

  @override
  Widget build(BuildContext context) => _BarButton(
    glyph: Glyphs.thread,
    label: 'Threads',
    shows: shows,
    count: count == 0 ? null : count,
    you: you,
    on: on,
    ghost: true,
    folds: true,
    onPressed: onPressed,
  );
}

/// The bar's parts, as [BarLayout] places them.
enum BarPart { title, changes, buttons }

/// Lays the bar out as a row [gap] apart: the buttons at its end, whole;
/// what changed before them, whole while it fits, cut short once the panel
/// is too narrow for it; and what the page is in the room left, cut first.
/// A page's bar, and Files' head over a Markdown file and its margin, as
/// its page's bar (A301).
///
/// Given its title's least, [titleLeast], as what names a file, or a
/// review's ‹, its list's button and the start of its title (A513), what
/// changed has the room that leaves it, down to [changesLeast], and then
/// the buttons, folding into it, as the side panel's head keeps its title's
/// version (L361); never less than [buttonsLeast], as its ⋯ alone, past
/// which the title is cut at its end.
class BarLayout extends MultiChildLayoutDelegate {
  BarLayout({
    required this.gap,
    this.titleLeast = 0,
    this.changesLeast = 0,
    this.buttonsLeast = 0,
  });

  final double gap;
  final double titleLeast;
  final double changesLeast;
  final double buttonsLeast;

  @override
  void performLayout(Size size) {
    Offset centred(Size child, double left) =>
        Offset(left, (size.height - child.height) / 2);
    final loose = BoxConstraints(maxHeight: size.height);
    final kept = titleLeast > 0 ? titleLeast + gap : 0.0;
    final buttons = layoutChild(
      BarPart.buttons,
      loose.copyWith(
        maxWidth: titleLeast > 0
            ? math.min(
                size.width,
                math.max(
                  buttonsLeast,
                  size.width -
                      kept -
                      (changesLeast > 0 ? changesLeast + gap : 0),
                ),
              )
            : size.width,
      ),
    );
    var end = math.max(0.0, size.width - buttons.width);
    positionChild(BarPart.buttons, centred(buttons, end));
    if (hasChild(BarPart.changes)) {
      final changes = layoutChild(
        BarPart.changes,
        loose.copyWith(maxWidth: math.max(0.0, end - gap - kept)),
      );
      end = math.max(0.0, end - gap - changes.width);
      positionChild(BarPart.changes, centred(changes, end));
    }
    final title = layoutChild(
      BarPart.title,
      BoxConstraints.tightFor(
        width: math.max(0.0, end - gap),
      ).copyWith(maxHeight: size.height),
    );
    positionChild(BarPart.title, centred(title, 0));
  }

  @override
  bool shouldRelayout(BarLayout oldDelegate) =>
      oldDelegate.gap != gap ||
      oldDelegate.titleLeast != titleLeast ||
      oldDelegate.changesLeast != changesLeast ||
      oldDelegate.buttonsLeast != buttonsLeast;
}

/// What came for you, in a bar's changes' place: an accent dot, then
/// [words] in the second ink, as `3 changes since you looked`, or a
/// review's `A commit waits` while one is held (A196), whose words stand
/// whole or not at all, [onShows] told as they come to or don't.
class BarNews extends StatelessWidget {
  const BarNews(this.words, {super.key, this.onShows});

  final String words;
  final ValueChanged<bool>? onShows;

  /// How wide its dot stands, and the room between it and its words.
  static const dot = 7.0;
  static const _gap = 6.0;

  /// How far past its dot a click on the dot alone reaches: as wide as a
  /// small icon button's.
  static final aroundDot = (IconButtonGhost.sideOf(small: true) - dot) / 2;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final said = Padding(
      padding: const EdgeInsetsDirectional.only(start: _gap),
      child: Text(words, style: TextStyle(color: palette.ink2)),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const NewsDot(),
        Flexible(
          child: switch (onShows) {
            final onShows? => WholeOrNone(onShows: onShows, child: said),
            null => said,
          },
        ),
      ],
    );
  }
}

/// The accent dot of what came for you or waits ([BarNews]), as a head's ⋯
/// carries it too, for your changes that wait in it.
class NewsDot extends StatelessWidget {
  const NewsDot({super.key});

  @override
  Widget build(BuildContext context) => WholePixelBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Palette.of(context).accent,
    ),
    child: const SizedBox.square(dimension: BarNews.dot),
  );
}

/// A commit waits, held while the review's card open is on screen
/// (review.md, *The thread you're in holds still*; A213): its dot and its
/// words on the review's bar, docked, given the window and on the phone; a
/// click or a tap lets it in, the card still open ([onLetIn]; A513). Short
/// of room for its words, its dot alone, its words in its tip.
class CommitWaits extends HookWidget {
  const CommitWaits({super.key, required this.onLetIn});

  final VoidCallback onLetIn;

  static const words = 'A commit waits';

  /// How wide it stands at the least, its dot alone.
  static const least = BarNews.dot;

  @override
  Widget build(BuildContext context) {
    final said = useState(true);
    final link = TouchTarget(
      // The link in it is a screen reader's by itself.
      apart: false,
      // Its dot alone takes a click as wide around it as the bar's icon
      // buttons do.
      near: said.value ? null : BarNews.aroundDot,
      child: HeadLink(
        label: words,
        onPressed: onLetIn,
        child: BarNews(words, onShows: (shows) => said.value = shows),
      ),
    );
    if (said.value) return link;
    return Tip(tip: words, excludeFromSemantics: true, child: link);
  }
}

/// What a review's docked bar holds before Seen: what [waits], then its
/// [lens]. Short of room for both, what waits gives way first, then the
/// lens is cut short.
class _ReviewNews extends StatelessWidget {
  const _ReviewNews({required this.waits, required this.lens});

  final Widget? waits;
  final Widget? lens;

  static const gap = 6.0;

  @override
  Widget build(BuildContext context) {
    final waits = this.waits;
    final lens = this.lens;
    if (waits == null || lens == null) return waits ?? lens!;
    return WidthBuilder(
      builder: (context, room) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: gap,
        children: [
          Flexible(child: waits),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.max(0, room - CommitWaits.least - gap),
            ),
            child: lens,
          ),
        ],
      ),
    );
  }
}
