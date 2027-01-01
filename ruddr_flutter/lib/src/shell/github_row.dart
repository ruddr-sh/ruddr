import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/message_words.dart' show titleWordsOf;

import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/github_face.dart';
import '../widgets/glide_list.dart';
import '../widgets/popover.dart' show RightClickMenu, SheetTitle;
import '../widgets/state_fade.dart';
import '../widgets/wheel_glide.dart';
import 'github_reach.dart';
import 'list_groups.dart' show ListRowGround;
import 'list_spots.dart';
import 'message_text.dart' show gitHubTitleSpans;

// What a project's lists from GitHub draw alike, its PRs' lanes, its Issues'
// tabs and what you haven't posted (A381, A400, A398; design pages 98, 106
// and 122, and on the phone pages 116, 120 and 122's `.ppr`): the list, a
// row on the phone, and its title, its number with its author, and its time.

/// The measures the rows of every one of those lists keep.
abstract final class GitHubRows {
  /// The room at a row's sides.
  static const side = 8.0;

  /// The room between its columns, its author's face the first, and on the
  /// phone between that face and its lines.
  static const gap = 12.0;

  /// How big its author's face is, on the desktop and on the phone.
  static const face = 24.0;
  static const phoneFace = 28.0;
}

/// What [tab] of project [project]'s PRs or Issues lists, its [rows] under the
/// [names] of their columns, none on the phone, whose rows stand in lines.
/// With GitHub out of reach, a line over them says [since] when they stand
/// ([GitHubOutOfReach]; S672). It stands where you left it, for each
/// repository the project reads (A344, L713), but from its top while Find
/// narrows it.
class GitHubList extends ConsumerWidget {
  const GitHubList({
    super.key,
    required this.project,
    required this.tab,
    this.narrowed = false,
    required this.label,
    required this.names,
    this.namesOver = 0,
    required this.since,
    this.chosen,
    required this.rows,
  });

  final Project project;

  /// Its tab, which tells its place from [project]'s other lists'
  /// ([ListSpots]).
  final Object tab;

  /// Whether Find narrows it.
  final bool narrowed;

  /// What screen readers call it.
  final String label;
  final Widget? names;

  /// How much taller than a name [names] stand, over it and under it each, as
  /// with a button among them: the names stand where they do with none.
  final double namesOver;
  final DateTime? since;

  /// Whether a row is the one that shows beside it ([GlideList.chosen]).
  final bool Function(Widget row)? chosen;
  final List<Widget> rows;

  /// The room at its sides, which on the phone stands its rows' faces where
  /// every list there stands its own.
  static double _sidesOf(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone
      ? Sizes.phone.rowPadding.left - GitHubRows.side
      : 12;

  /// How far in from its edges its rows stand their faces, and its head its
  /// columns' names, as its view's tabs stand over them.
  static double rowsSideOf(BuildContext context) =>
      _sidesOf(context) + GitHubRows.side;

  /// The room around its rows, under its view's tabs, which on the phone keep
  /// their own.
  static EdgeInsets paddingOf(BuildContext context) => EdgeInsets.fromLTRB(
    _sidesOf(context),
    FormFactor.of(context) == FormFactor.phone ? 0 : 6,
    _sidesOf(context),
    24,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spots = ref.read(listSpotsProvider);
    final listed = (tab, project.gitHub);
    return Semantics(
      container: true,
      label: label,
      child: GlideScrollView.slivers(
        spot: narrowed ? null : spots.projectScrollOf(project.id, listed),
        padding: paddingOf(context),
        slivers: [
          if (names case final names?)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  GitHubRows.side,
                  10 - namesOver,
                  GitHubRows.side,
                  6 - namesOver,
                ),
                child: names,
              ),
            ),
          GlideList(
            rows: narrowed ? null : spots.projectRowsOf(project.id, listed),
            chosen: chosen,
            children: [
              if (since case final since?)
                GitHubOutOfReach(
                  key: const ValueKey(#outOfReach),
                  since: since,
                ),
              ...rows,
            ],
          ),
        ],
      ),
    );
  }
}

/// A column's name over a list's rows: small and muted, ending in … as its
/// column narrows, as whose move does; in the ink while the list is narrowed by
/// it ([on]).
class ColumnName extends StatelessWidget {
  const ColumnName(this.words, {super.key, this.on = false});

  final String words;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return StateFade(
      on: on,
      builder: (context, t, _) => Text(
        words,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: FontSizes.xs,
          color: Color.lerp(palette.ink3, palette.ink, t),
        ),
      ),
    );
  }
}

/// What heads the sheet a long press on a row opens, asked for the
/// [openOn]th time: its number and its author, over its title.
typedef GitHubRowAsked = ({Object openOn, String title, TextSpan under});

/// What heads the menu of row [number], by [by], titled [title], asked for as
/// [openOn] changes.
GitHubRowAsked gitHubRowAsked(
  Object openOn, {
  required int number,
  required String? by,
  required String title,
  required Palette palette,
}) => (
  openOn: openOn,
  title: ['#$number', ?by].join(' · '),
  under: TextSpan(
    children: gitHubTitleSpans(
      title,
      palette: palette,
      fontSize: SheetTitle.underSize,
    ),
  ),
);

/// A row of a project's list from GitHub on the phone, in lines (design pages
/// 116, 120 and 122's `.ppr`): beside its author's face, its title, with
/// [time] at the line's end, over the [lines] that say the rest, which differ
/// by what the list holds. A tap opens it, [onOpen]; a long press, what the
/// desktop's row shows on a hover, in a sheet, [menu], which can outlast the
/// row: so what it does, it does by the [WidgetRef] it's given
/// ([RightClickMenu]).
class GitHubPhoneRow extends StatelessWidget {
  const GitHubPhoneRow({
    super.key,
    required this.number,
    required this.title,
    this.lighter = false,
    this.mark,
    required this.by,
    required this.login,
    required this.avatarUrl,
    required this.time,
    required this.lines,
    this.room = 9,
    required this.menu,
    required this.onOpen,
  });

  final int number;
  final String title;

  /// Whether its title is in the lighter ink ([GitHubRowTitle.lighter]).
  final bool lighter;

  /// What stands right after its title, whole, as a draft's state (A787); none
  /// for none.
  final Widget? mark;

  /// Its author as its words say them, you for yours; null for one not known.
  final String? by;

  /// Its author's face ([GitHubFace]).
  final String login;
  final String? avatarUrl;

  final Widget time;
  final List<Widget> lines;

  /// The room over its lines and under them: 9 as pages 120 and 122 draw
  /// theirs (`.ppr.is`), and a pull request's 10, as page 116 draws its
  /// three (`.ppr`).
  final double room;
  final Widget Function(WidgetRef ref, GitHubRowAsked asked) menu;
  final VoidCallback onOpen;

  /// The room between a line's words and what stands at its end.
  static const toEnd = 10.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return RightClickMenu(
      menu: (context, ref, asked) => menu(
        ref,
        gitHubRowAsked(
          asked,
          number: number,
          by: by,
          title: title,
          palette: palette,
        ),
      ),
      child: ListRowGround(
        padding: EdgeInsets.symmetric(
          horizontal: GitHubRows.side,
          vertical: room,
        ),
        onTap: onOpen,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: GitHubRows.gap,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: GitHubFace(
                login: login,
                url: avatarUrl,
                size: GitHubRows.phoneFace,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 5,
                children: [
                  Row(
                    spacing: toEnd,
                    children: [
                      Expanded(
                        child: MarkedTitle(
                          mark: mark,
                          title: GitHubRowTitle(title, lighter: lighter),
                        ),
                      ),
                      time,
                    ],
                  ),
                  ...lines,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What a row is, as a screen reader names it before its words: its [kind], as
/// `Pull request`, its number and its title's words, where it's known.
String gitHubRowLabel(String kind, int number, String title) => [
  '$kind #$number',
  if (titleWordsOf(title) case final words when words.isNotEmpty) words,
].join(', ');

/// A row's title, its code spans drawn as code, on one line.
class GitHubRowTitle extends StatelessWidget {
  const GitHubRowTitle(
    this.title, {
    super.key,
    this.lighter = false,
    this.height = 17 / 13.5,
  });

  final String title;

  /// Whether it's in the lighter weight and ink, as a draft's (the GitHub
  /// page's `.pr-t`) and that of a pull request you ignored (page 138's
  /// `.pl.ig`).
  final bool lighter;

  /// How tall its line stands on the desktop, for its type, as pages 106 and
  /// 122 draw it; null for the type's own, as a PR's lane has it, whose
  /// actions stand over that line alone. The type's own on the phone.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final size = phone ? Sizes.phone.rowName : FontSizes.m;
    return Text.rich(
      TextSpan(
        children: gitHubTitleSpans(title, palette: palette, fontSize: size),
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: size,
        height: phone ? null : height,
        fontWeight: lighter ? FontWeight.w400 : FontWeight.w500,
        color: lighter ? palette.ink2 : palette.ink,
      ),
    );
  }
}

/// A row's [title], cut short before its [mark], which stands right after it,
/// whole.
class MarkedTitle extends StatelessWidget {
  const MarkedTitle({super.key, required this.title, required this.mark});

  final Widget title;
  final Widget? mark;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) => switch (mark) {
    final mark? => Row(
      spacing: _gap,
      children: [
        Flexible(child: title),
        mark,
      ],
    ),
    null => title,
  };
}

/// A row's number, then its author, [by], where it's known, and where Find
/// matched it, [found], muted, on one line.
class GitHubRowByline extends StatelessWidget {
  const GitHubRowByline({
    super.key,
    required this.number,
    required this.by,
    this.found,
  });

  final int number;
  final String? by;
  final String? found;

  /// The type of a row's lines under its title, on the phone.
  static const phoneSize = 13.0;

  /// The type of a row's second line, on this device.
  static double sizeOn(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone ? phoneSize : 12.7;

  /// How tall that line stands, for its type; the type's own on the phone.
  static double? heightOn(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone ? null : 18 / 12.7;

  /// [number], in the code's type, as every row's second line starts.
  static TextSpan numberIn(BuildContext context, int number) => TextSpan(
    text: '#$number',
    style: TextStyle(
      fontFamily: Fonts.mono,
      fontSize: FormFactor.of(context) == FormFactor.phone ? 12.5 : 12,
      fontWeight: FontWeight.w500,
      color: Palette.of(context).ink2,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Text.rich(
      TextSpan(
        children: [
          numberIn(context, number),
          if (by case final by?) TextSpan(text: ' · $by'),
          if (found case final found?) TextSpan(text: ' · $found'),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: sizeOn(context),
        height: heightOn(context),
        color: palette.ink3,
      ),
    );
  }
}

/// Who wrote a comment of GitHub's, as its head says it in a review's thread,
/// in its Conversation and on an issue (L719): `You` for [yours], else
/// [login].
String commentWho(String login, {required bool yours}) => yours ? 'You' : login;

/// A row's time, [words], in the code's type.
class GitHubRowTime extends StatelessWidget {
  const GitHubRowTime(this.words, {super.key});

  /// How wide the desktop's column of it stands: its longest, `59 min`.
  static const width = 44.0;

  final String words;

  @override
  Widget build(BuildContext context) => Text(
    words,
    maxLines: 1,
    softWrap: false,
    style: TextStyle(
      fontFamily: Fonts.mono,
      fontFeatures: const [FontFeature.tabularFigures()],
      fontSize: FormFactor.of(context) == FormFactor.phone ? 12.5 : 12,
      color: Palette.of(context).ink3,
    ),
  );
}
