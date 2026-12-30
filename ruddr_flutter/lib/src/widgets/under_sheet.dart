import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart' show Radii;

/// What a phone's sheet covers of the screen under it while it rests: told by
/// the sheet, for what's behind it to stand still (A647). While the sheet
/// rises, follows a finger or goes back down it covers nothing, from before
/// the frame that first moves it is built, so that whatever comes in sight
/// moves already. At rest it's told again after each frame drawn, as what's
/// behind can move under it or out, and asks for none itself.
class SheetCover extends ChangeNotifier {
  SheetRest? _rest;

  /// Where the sheet rests; null while none does.
  SheetRest? get rest => _rest;

  void tell(SheetRest? rest) {
    if (rest == null && _rest == null) return;
    _rest = rest;
    notifyListeners();
  }

  /// How far what moves may draw past its box, as a face does as it rises.
  static const _past = 3.0;

  /// Whether nothing of what stands [at] shows on the screen past the sheet's
  /// sides, its foot or its round top.
  bool hides(Rect at) {
    final rest = _rest;
    if (rest == null) return false;
    final (:sheet, :screen) = rest;
    final shown = at.inflate(_past).intersect(screen);
    if (shown.isEmpty) return true;
    final under = sheet.inflate(precisionErrorTolerance);
    if (shown.left < under.left ||
        shown.top < under.top ||
        shown.right > under.right ||
        shown.bottom > under.bottom) {
      return false;
    }
    return shown.top >= sheet.top + Radii.sheet ||
        shown.left >= sheet.left + Radii.sheet &&
            shown.right <= sheet.right - Radii.sheet;
  }
}

/// Where a [sheet] rests on its [screen].
typedef SheetRest = ({Rect sheet, Rect screen});

/// A route that stands over a phone's screen as a sheet, and tells what it
/// [cover]s of it.
abstract interface class CoversScreen {
  SheetCover get cover;
}

/// The [cover] of the phone's screen [child], whichever sheet stands over it.
class UnderSheets extends InheritedWidget {
  const UnderSheets({super.key, required this.cover, required super.child});

  final SheetCover cover;

  @override
  bool updateShouldNotify(UnderSheets oldWidget) => cover != oldWidget.cover;
}

/// [child], which moves by itself, as a row with its agent's working face, a
/// line with a clock that counts or a foot with its dot: still while a sheet
/// at rest covers all of it, as anything out of sight is ([TickerMode]), and
/// moving on where it would be by then from the first frame that can show it
/// (A647; motion.md). Just [child] where no sheet comes over the screen, as
/// on the desktop.
class StillUnderSheet extends StatefulWidget {
  const StillUnderSheet({super.key, required this.child});

  final Widget child;

  @override
  State<StillUnderSheet> createState() => _StillUnderSheetState();
}

class _StillUnderSheetState extends State<StillUnderSheet> {
  SheetCover? _cover;
  var _hidden = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final cover = context
        .dependOnInheritedWidgetOfExactType<UnderSheets>()
        ?.cover;
    if (identical(cover, _cover)) return;
    _cover?.removeListener(_look);
    _cover = cover?..addListener(_look);
    _hidden = false;
  }

  @override
  void dispose() {
    _cover?.removeListener(_look);
    super.dispose();
  }

  void _look() {
    // A sheet can go as the screens under it are built, where nothing else
    // may be: it's looked at again after that frame.
    final frames = SchedulerBinding.instance;
    if (frames.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      frames.addPostFrameCallback((_) {
        if (mounted) _look();
      });
      return;
    }
    final hidden = _isHidden();
    if (hidden != _hidden) setState(() => _hidden = hidden);
  }

  bool _isHidden() {
    final cover = _cover;
    if (cover?.rest == null) return false;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return _hidden;
    return cover!.hides(
      MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _cover == null
      ? widget.child
      : TickerMode(enabled: !_hidden, child: widget.child);
}
