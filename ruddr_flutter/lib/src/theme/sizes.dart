import 'package:flutter/widgets.dart';

import '../widgets/whole_pixels.dart' show onWholePixels;
import 'form_factor.dart';
import 'tokens.dart';

/// The sizes of the widgets the phone shares with the desktop, in one place:
/// the desktop's, as the shell page draws its window, and the phone's, from
/// app.css's `.phone` rules (its Phone block), which bring them to touch
/// size.
@immutable
class Sizes {
  const Sizes._({
    required this.base,
    required this.rowName,
    required this.rowText,
    required this.rowPadding,
    required this.roundRows,
    required this.rowSpacing,
    required this.rowsGap,
    required this.rowsOnPage,
    required this.avatar,
    required this.smallAvatar,
    required this.section,
    required this.divider,
    required this.threadPadding,
    required this.threadColumn,
    required this.threadGap,
    required this.bubbleWidth,
    required this.bubbleText,
    required this.cardWidth,
    required this.composerMargin,
    required this.viewLink,
    required this.viewLinksGap,
    required this.menuRow,
    required this.viewRowPadding,
    required this.viewRowSpacing,
    required this.projectRowPadding,
    required this.projectRowSpacing,
    required this.foldedCount,
  }) : sheetWidth = double.infinity;

  /// The phone's, its thread's column [threadColumn] and its sheets at most
  /// [sheetWidth].
  const Sizes._phone({this.threadColumn, this.sheetWidth = double.infinity})
    : base = 14,
      rowName = 15,
      rowText = 13.5,
      rowPadding = const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      roundRows = false,
      rowSpacing = 12,
      rowsGap = 0,
      rowsOnPage = true,
      avatar = 36,
      smallAvatar = 28,
      section = const EdgeInsets.fromLTRB(16, 12, 16, 6),
      divider = const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      threadPadding = const EdgeInsets.fromLTRB(12, 10, 12, 18),
      threadGap = 10,
      bubbleWidth = .86,
      bubbleText = 15,
      cardWidth = double.infinity,
      composerMargin = const EdgeInsets.fromLTRB(8, 0, 8, 8),
      viewLink = 20,
      viewLinksGap = 18,
      menuRow = 44,
      viewRowPadding = const EdgeInsets.symmetric(horizontal: 16),
      viewRowSpacing = 14,
      projectRowPadding = const EdgeInsets.only(left: 20, right: 16),
      projectRowSpacing = 16,
      foldedCount = 13;

  /// The window's: app.css's `.win`, `.rail`, `.lrow`, `.thread`, `.bubble`,
  /// `.card` and `.composer`.
  static const desktop = Sizes._(
    base: FontSizes.m,
    rowName: FontSizes.m,
    rowText: FontSizes.s,
    rowPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    roundRows: true,
    rowSpacing: 10,
    rowsGap: 2,
    rowsOnPage: false,
    avatar: 32,
    smallAvatar: 24,
    section: EdgeInsets.fromLTRB(8, 12, 8, 6),
    divider: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    threadPadding: EdgeInsets.fromLTRB(24, 14, 24, 20),
    threadColumn: 760,
    threadGap: 12,
    bubbleWidth: .78,
    bubbleText: FontSizes.m,
    cardWidth: 470,
    composerMargin: EdgeInsets.fromLTRB(24, 0, 24, 14),
    viewLink: FontSizes.m,
    viewLinksGap: 14,
    menuRow: 30,
    viewRowPadding: EdgeInsets.symmetric(horizontal: 8),
    viewRowSpacing: 10,
    projectRowPadding: EdgeInsets.only(left: 12, right: 8),
    projectRowSpacing: 12,
    foldedCount: FontSizes.s,
  );

  /// The phone's: app.css's `.phone` rules, which the phone's screen draws
  /// 15/14 times as large, as app.css's `.ph-screen` zooms them.
  static const phone = Sizes._phone();

  /// The phone's on a screen as large as a tablet's or an unfolded phone's
  /// ([FormFactorScope.roomy]; A655): what you read and write in stands in the
  /// middle, no wider than the desktop's thread, and so does a sheet, no wider
  /// than a phone turned sideways.
  static const tablet = Sizes._phone(threadColumn: 760, sheetWidth: 854);

  /// The sizes of [context]'s form factor.
  static Sizes of(BuildContext context) => switch (FormFactor.of(context)) {
    FormFactor.phone => FormFactorScope.roomyOf(context) ? tablet : phone,
    FormFactor.desktop => desktop,
  };

  /// The type size of what sets none of its own.
  final double base;

  /// A list row's first line, such as a chat's name (`.lrow .ln`).
  final double rowName;

  /// A list row's second line, such as a chat's latest message (`.lrow .lp`).
  final double rowText;

  /// The room around a list row's content.
  final EdgeInsets rowPadding;

  /// Whether a list row's ground, as it is hovered or chosen, takes a
  /// control's corners, its height's (look.md, *Corners*): on the desktop;
  /// on the phone it runs square from edge to edge.
  final bool roundRows;

  /// A list row's ground in [color], as it is hovered or chosen, its
  /// corners as [roundRows] has them.
  BoxDecoration rowDecoration(Color? color) =>
      roundRows ? ControlDecoration(color: color) : BoxDecoration(color: color);

  /// The room between a list row's columns: its avatar, its words and its
  /// time.
  final double rowSpacing;

  /// The room between one row of a list and the next, and between the
  /// list's parts.
  final double rowsGap;

  /// Whether a list's rows sit on the page's ground, as the phone's do,
  /// rather than the rail's: their hover and their avatars' ring follow it.
  final bool rowsOnPage;

  /// A list row's avatar (`.lrow > .av`), and a small one (`.lrow > .av.sm`).
  final double avatar;
  final double smallAvatar;

  /// The room around a section's heading, such as Needs you (`.sec`).
  final EdgeInsets section;

  /// The room around the line between a list's parts (`hr`).
  final EdgeInsets divider;

  /// The room around the thread: its sides at least, when it has a
  /// [threadColumn], and over the box at its foot 8 px more than between
  /// its messages (L94).
  final EdgeInsets threadPadding;

  /// The width of the column the thread keeps to, centred, or null for the
  /// whole width.
  final double? threadColumn;

  /// How wide a sheet from the foot is at most, centred in a wider screen.
  final double sheetWidth;

  /// How far in from each side of a screen [across] wide a sheet from its
  /// foot stands ([sheetWidth]), on whole pixels of one that draws [ratio] a
  /// point.
  double besideSheet(double across, {required double ratio}) =>
      across <= sheetWidth
      ? 0
      : onWholePixels((across - sheetWidth) / 2, ratio);

  /// The room between two pieces of the thread.
  final double threadGap;

  /// A bubble's width at most, as a share of the thread's.
  final double bubbleWidth;

  /// A bubble's type size.
  final double bubbleText;

  /// A card's width at most.
  final double cardWidth;

  /// The room around the composer.
  final EdgeInsets composerMargin;

  /// The type size of the links to the rail's views, Chats and Projects, in
  /// the rail's header or the phone's app bar (`.rh-v a`, `.appbar .rh-v
  /// a`), and the room between them.
  final double viewLink;
  final double viewLinksGap;

  /// How tall a row of the open project's views, or of the projects at the
  /// foot of Projects, is (`.prow`, `.prj`).
  final double menuRow;

  /// The room around a row of the project's views, and between its icon,
  /// its name and its count (`.prow`).
  final EdgeInsets viewRowPadding;
  final double viewRowSpacing;

  /// The room around a project's row at the foot of Projects, and between
  /// its colour, its name and its dot (`.prj`).
  final EdgeInsets projectRowPadding;
  final double projectRowSpacing;

  /// The type size of the count of folded projects that need you, on the
  /// open project's row (`.prj .fn`).
  final double foldedCount;
}
