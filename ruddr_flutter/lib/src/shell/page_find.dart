import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/find_words.dart';

import '../model/page_text.dart' show RowsChange;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/escape_order.dart';
import '../widgets/shown_fade.dart';
import '../widgets/whole_pixels.dart' show PixelBorder;
import '../widgets/zoom.dart';
import 'find_field.dart' show FindField, FindKeys;
import 'find_through.dart';
import 'on_show.dart' show OnShow;
import 'page_drawn.dart';
import 'page_reading.dart';

/// The Find of [page], one the app draws, over its top right (docs.md, *You type
/// into the page*; A756): Ctrl+F opens it once you last clicked in the page, and
/// it goes through what it finds there as a check's log's does ([FindThrough]).
/// One for all the views of its page, whose next version it looks in as that takes
/// the place of the one before.
class PageFindOver extends ConsumerStatefulWidget {
  const PageFindOver({super.key, required this.page, required this.zoom});

  final DrawnSurface page;

  /// How large the app is drawn, whose own it is, over a page at 100%.
  final double zoom;

  static const hint = 'Find in this page';

  @override
  ConsumerState<PageFindOver> createState() => _PageFindOverState();
}

class _PageFindOverState extends ConsumerState<PageFindOver> {
  late final VoidCallback _leaveFinds = FindKeys.opens(_open);
  late final VoidCallback _leaveEscapes = EscapeOrder.join(_escape);

  /// How far down you read as it opened, which it goes back to as it closes: none
  /// once another version has come, whose words stand elsewhere.
  double? _readFrom;

  /// The room round it, and round its field in it.
  static const _apart = 10.0;
  static const _room = 4.0;
  static const _tall = 30.0;

  DrawnSurface get _page => widget.page;
  NotifierProvider<PageFind, Finding> get _provider =>
      pageFindProvider(_page.reading);
  PageFind get _finds => ref.read(_provider.notifier);

  @override
  void initState() {
    super.initState();
    _leaveFinds;
    _leaveEscapes;
    _hears();
  }

  @override
  void didUpdateWidget(PageFindOver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.page, _page)) return;
    _leaves(oldWidget.page);
    _readFrom = null;
    _hears();
  }

  @override
  void dispose() {
    _leaveFinds();
    _leaveEscapes();
    _leaves(_page);
    super.dispose();
  }

  /// It looks in what its page says, once that's read, and as you type in it.
  void _hears() {
    _page
      ..moves.addListener(_looks)
      ..onTyped = _typed;
    _looks();
  }

  void _leaves(DrawnSurface page) {
    page.moves.removeListener(_looks);
    if (page.onTyped == _typed) page.onTyped = null;
  }

  /// Shut, it looks in nothing: as it opens, in what the page says then.
  void _looks() {
    if (!ref.read(_provider).open) return;
    _finds
      ..readsFrom = (() => _page.firstInSight)
      ..looksIn(_page.rows, _page.saysAt);
  }

  void _typed(List<int> rows, RowsChange? came) {
    if (ref.read(_provider).open) _finds.typed(_page.rows, rows, came);
  }

  /// Ctrl+F, the keys in its page: open, with the cursor in it.
  bool _open() {
    if (!mounted || !OnShow.now(context) || !_page.keys.hasFocus) return false;
    _finds.ask();
    return true;
  }

  bool _escape() {
    if (!mounted || !OnShow.now(context) || !ref.read(_provider).open) {
      return false;
    }
    _finds.close();
    return true;
  }

  void _turned(Finding? was, Finding now) {
    if (now.open != (was?.open ?? false)) {
      if (now.open) {
        _readFrom = _page.y;
        _looks();
      } else {
        final from = _readFrom;
        _readFrom = null;
        _finds.looksIn(null);
        _page.takesKeys();
        if (from != null && !_finds.stayed) _page.goBack(from);
      }
    }
    if (now.goes == (was?.goes ?? 0)) return;
    if (now.line case final line?) {
      _page.goToFound(
        line,
        FindWords.of(now.typed),
        covered:
            const Size(
              FindField.width + 2 * _apart,
              _tall + 2 * (_room + _apart),
            ) *
            (widget.zoom / _page.reading.zoom.value),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(_provider, _turned);
    final finding = ref.watch(_provider);
    final palette = Palette.of(context);
    final corner = Radii.around(Radii.control(_tall), _room);
    return Positioned.fill(
      child: Zoom(
        factor: widget.zoom,
        child: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.all(_apart),
            child: ShownFade(
              shown: finding.open,
              rest: const SizedBox.shrink(),
              child: Container(
                constraints: const BoxConstraints(maxWidth: FindField.width),
                padding: const EdgeInsets.all(_room),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(corner),
                  border: PixelBorder.allOf(context, color: palette.line2),
                  boxShadow: palette.shadow2,
                ),
                child: FindThroughField(
                  hint: PageFindOver.hint,
                  finding: finding,
                  finds: _finds,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
