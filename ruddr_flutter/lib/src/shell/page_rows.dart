import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/palette.dart';
import '../widgets/glide_list.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/zoom.dart';
import 'page_blocks.dart';
import 'page_pictures.dart';
import 'page_row.dart';
import 'review_code.dart' show CodeGutter;

// The list a Markdown page's rows stand in, where you read it and where you type
// in it (docs.md, *You type into the page*; A756): one frame for the two, so that
// no word moves as you go from one to the other. A review's rows stand among its
// code's own (`ReviewCode`), set by the same look ([PageLook]).

/// Draws [row] in its place, which is [across] wide and as tall as [look] says:
/// its words alone ([PageBody]), or with a caret over them. The same function for
/// as long as it draws the same, as each row is built again with another.
typedef PageRowBody =
    Widget Function(PageRowDrawn row, PageLook look, double across);

/// Where the rows of a page stand in its list ([PageRows]), and a way to any of
/// them: for what stands beside them, as a note's card, and for what types in
/// them. Everything it takes and tells is in the page's own pixels, from the top
/// left of the list's view. Kept as long as its page, it has a list built again
/// stand as the one before.
class PageRowPlaces {
  final _list = GlideRows();
  ScrollController? _scroll;
  var _rows = <Key, PageRowDrawn>{};
  var _left = 0.0;

  /// Those of its rows that became others where they stand since its list was last
  /// built; and how many times any did, by which each draws itself again.
  final _redrawn = <Key, PageRowDrawn>{};
  final _redraws = ValueNotifier(0);

  /// Has each of [rows] draw itself again where it stands, as a letter typed in one
  /// does: none of the page's comes or goes, so its list isn't built again for them.
  void redraws(Iterable<PageRowDrawn> rows) {
    for (final row in rows) {
      _rows[ValueKey(row.id)] = _redrawn[ValueKey(row.id)] = row;
    }
    _redraws.value++;
  }

  /// How its rows are set, and how wide they stand, as its list was last built;
  /// no look before that.
  PageLook? get look => _look;
  PageLook? _look;
  double get across => _across;
  var _across = 0.0;

  /// How tall the row [key] names stands; null for none.
  double? _tallOf(Key key) => switch ((_look, _rows[key])) {
    (final look?, final row?) => look.heightOf(row, _across),
    _ => null,
  };

  /// Where the row named [id] stands, on the screen or not; null for none of that
  /// name, or before its list is laid out.
  Rect? placeOf(Object id) {
    final key = ValueKey(id);
    return switch ((_list.offsetOf(key), _tallOf(key), _scroll)) {
      (
        final top?,
        final tall?,
        ScrollController(hasClients: true, :final offset),
      ) =>
        Rect.fromLTWH(_left, top - offset, _across, tall),
      _ => null,
    };
  }

  /// The names of the rows its list has built, down the page: those in sight, and a few
  /// past them.
  Iterable<Object> get built => [
    for (final (:id, top: _, height: _) in _list.laidOut) ?_rows[id]?.id,
  ];

  /// The row [at] is on, and where in it; over the first or under the last, that
  /// one, [at] past its edge, as beside a row's words. Null with no row.
  ({PageRowDrawn row, Offset at})? rowAt(Offset at) {
    ({PageRowDrawn row, Offset at})? found;
    for (final (:id, top: _, height: _) in _list.laidOut) {
      final row = _rows[id];
      final place = row == null ? null : placeOf(row.id);
      if (place == null) continue;
      if (found != null && at.dy < place.top) break;
      found = (row: row!, at: at - place.topLeft);
    }
    return found;
  }

  /// Takes the page to the row named [id], its top [under] down the view, as a
  /// landing goes.
  Future<void> goTo(Object id, {required double under}) =>
      _list.goTo(ValueKey(id), under: under);

  /// Takes the page there as [goTo] does, unless the whole row is in sight.
  Future<void> bring(Object id, {required double under}) =>
      _list.bring(ValueKey(id), under: under, whole: true);
}

/// A Markdown page's [rows] in one column down the middle of their pane, drawn at
/// the page's real size, whatever zoom the app is at, as a page of a chat's is
/// (pages.md, *A page at 100%*), or as many times that as you had it drawn
/// ([zoom]). It builds those on screen and a few past them, and what you read
/// stays where it stands as the page changes over it.
class PageRows extends HookWidget {
  const PageRows({
    super.key,
    required this.rows,
    required this.places,
    required this.scroll,
    required this.bodyOf,
    this.pictures,
    this.glides = true,
    this.scrollbar = true,
    this.foot = 0,
    this.zoom = 1,
    this.floats,
  });

  final List<PageRowDrawn> rows;
  final PageRowPlaces places;
  final ScrollController scroll;
  final PageRowBody bodyOf;

  /// Where its pictures come from ([PageLook.pictures]).
  final PagePictures? pictures;

  /// Whether a row that comes, goes or moves glides, as where you read; not where
  /// you type ([GlideList.glides]).
  final bool glides;

  /// Whether it shows its own scrollbar, as where the app draws none beside it;
  /// and the room under its end for what stands over its foot, as a sheet, beside
  /// its own ([under]).
  final bool scrollbar;
  final double foot;

  /// How many times its real size it's drawn, its column's width and its room with
  /// its words, which wrap in what the pane has for them.
  final double zoom;

  /// What stands over its view, in the pixels [places] tells, as a control that
  /// belongs to a row and has no room in it; none for a page with nothing so.
  final Widget? floats;

  /// How wide the column stands at most, and the least room beside it; and the
  /// room over its first row and under its last (`markdownPageStyle`'s `.md`).
  static const widest = 704.0;
  static const beside = 28.0;
  static const over = 26.0;
  static const under = 48.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    // It remembers how tall each row stands.
    final look = useMemoized(
      () => PageLook(
        palette: palette,
        scaler: scaler,
        gutter: CodeGutter.none,
        zoom: 1,
        pictures: pictures,
      ),
      [palette, scaler, pictures],
    );
    final drawn = useRef(const <Object, _PageRow>{});
    return Zoom(
      factor: zoom / Zoom.factorOf(context),
      child: LayoutBuilder(
        builder: (context, room) {
          final across = math.min(
            widest,
            math.max(0.0, room.maxWidth - 2 * beside),
          );
          final left = ((room.maxWidth - across) / 2).floorToDouble();
          // A row that stands as it did isn't built again.
          final was = drawn.value;
          final now = drawn.value = {
            for (final row in rows)
              row.id: switch (was[row.id]) {
                final kept?
                    when identical(kept.row, row) &&
                        identical(kept.look, look) &&
                        kept.across == across &&
                        kept.bodyOf == bodyOf =>
                  kept,
                _ => _PageRow(
                  key: ValueKey(row.id),
                  places: places,
                  row: row,
                  look: look,
                  across: across,
                  bodyOf: bodyOf,
                ),
              },
          };
          places
            .._scroll = scroll
            .._redrawn.clear()
            .._rows = {for (final row in rows) ValueKey(row.id): row}
            .._look = look
            .._across = across
            .._left = left;
          final view = GlideScrollView.slivers(
            controller: scroll,
            scrollbar: scrollbar,
            padding: EdgeInsets.fromLTRB(
              left,
              over,
              math.max(0, room.maxWidth - left - across),
              under + foot,
            ),
            slivers: [
              GlideList(
                rows: places._list,
                glides: glides,
                oneStop: false,
                holdsSight: true,
                extentOf: places._tallOf,
                children: [for (final row in now.values) row],
              ),
            ],
          );
          // Always the first of a stack, so that it stays as what's over it comes.
          return Stack(
            fit: StackFit.passthrough,
            children: [
              view,
              if (floats case final floats?) Positioned.fill(child: floats),
            ],
          );
        },
      ),
    );
  }
}

/// A row of a page in its place, as tall as its look says: again as its pictures
/// come, and as it becomes another there ([PageRowPlaces.redraws]).
class _PageRow extends HookWidget {
  const _PageRow({
    required ValueKey<Object> super.key,
    required this.places,
    required this.row,
    required this.look,
    required this.across,
    required this.bodyOf,
  });

  final PageRowPlaces places;
  final PageRowDrawn row;
  final PageLook look;
  final double across;
  final PageRowBody bodyOf;

  @override
  Widget build(BuildContext context) {
    final row = useListenableSelector(
      places._redraws,
      () => places._redrawn[key] ?? this.row,
    );
    final pictures = look.pictures;
    useListenableSelector(pictures, () => pictures?.drawnFrom(row));
    return SizedBox(
      height: look.heightOf(row, across),
      child: bodyOf(row, look, across),
    );
  }
}
