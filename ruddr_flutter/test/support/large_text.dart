import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageSheet;
import 'package:ruddr_flutter/src/widgets/touch_target.dart';
import 'package:ruddr_flutter/src/widgets/whole_or_none.dart';

import 'motion.dart' show motionLimit;
import 'phone.dart';

/// What of the screen the window shows can't be read or used with its text
/// this large, a line each, none while all of it can (A496): the errors its
/// layouts told, as a row's that runs over, then
///
/// - words cut in their height, by a box less tall than their lines;
/// - words cut short with no … of the app's own, or with nothing left of
///   them but it;
/// - words broken in their middle, for want of a line as wide as one;
/// - words over other words of the same list, or of the same screen, but for
///   a sheet's, which stand over the screen's under it;
/// - words and buttons past the window's sides.
///
/// Words the window doesn't show, as a list's past its fold or a kept
/// screen's, count for none, nor do those a list scrolls sideways.
List<String> unreadable(WidgetTester tester, {Finder? within}) {
  final window =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  final told = <String>[
    for (Object? error; (error = tester.takeException()) != null;)
      '$error'.split('\n').first,
  ];
  final words = _wordsShown(window, within: within);
  for (final (index, each) in words.indexed) {
    final paragraph = each.paragraph;
    if (paragraph.textSize.height > paragraph.size.height + _hair) {
      told.add('cut in its height: ${each.text}');
    }
    if (paragraph.overflow != TextOverflow.ellipsis &&
        (paragraph.didExceedMaxLines ||
            paragraph.textSize.width > paragraph.size.width + _hair)) {
      told.add('cut short: ${each.text}');
    }
    if (paragraph.overflow == TextOverflow.ellipsis &&
        paragraph.didExceedMaxLines &&
        paragraph.size.width < paragraph.textSize.height) {
      told.add('nothing left but its …: ${each.text}');
    }
    if (paragraph.maxLines == null &&
        paragraph.softWrap &&
        paragraph.getMinIntrinsicWidth(double.infinity) >
            paragraph.size.width + _hair) {
      told.add('broken in a word: ${each.text}');
    }
    if (!each.sideways &&
        (each.at.left < window.left - _hair ||
            each.at.right > window.right + _hair)) {
      told.add('past the side: ${each.text}');
    }
    for (final other in words.skip(index + 1)) {
      if (identical(each.list, other.list) &&
          identical(each.route, other.route) &&
          identical(each.sheet, other.sheet) &&
          !_holds(paragraph, other.paragraph) &&
          each.lines.any(
            (line) => other.lines.any((next) => _meet(line, next)),
          )) {
        told.add('over each other: ${each.text} | ${other.text}');
      }
    }
  }
  for (final target in _within(within, find.byType(TouchTarget)).evaluate()) {
    final box = target.renderObject! as RenderBox;
    if (!box.hasSize || _scrollsSideways(target)) continue;
    final at = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    if (_shows(_seen(box, at, window)) &&
        (at.left < window.left - _hair || at.right > window.right + _hair)) {
      final words = find
          .descendant(
            of: find.byElementPredicate((each) => each == target),
            matching: find.byType(RichText),
          )
          .evaluate()
          .map((each) => (each.widget as RichText).text.toPlainText());
      told.add('a button past the side: ${words.join(' ')}');
    }
  }
  return told;
}

/// Does [action], and leaves out what is told of a row that runs over outside
/// [T], as the desktop's rail and a chat's head with their text at twice its
/// size: a test of [T] alone fails for its own.
Future<void> heedingOnly<T extends Widget>(
  Future<void> Function() action,
) async {
  final report = FlutterError.onError;
  FlutterError.onError = (details) {
    if (_toldIn<T>(details)) report?.call(details);
  };
  try {
    await action();
  } finally {
    FlutterError.onError = report;
  }
}

/// Whether what [details] tells of is drawn in [T], or says nothing of where.
bool _toldIn<T extends Widget>(FlutterErrorDetails details) {
  for (final about in details.informationCollector?.call() ?? const []) {
    if (about case DiagnosticsNode(value: DebugCreator(:final element))) {
      var found = element.widget is T;
      element.visitAncestorElements((above) {
        found = found || above.widget is T;
        return !found;
      });
      return found;
    }
  }
  return true;
}

/// What meets another control or runs over the edge of a phone head.
/// A button's own text is part of the button.
List<String> crowdedHead(WidgetTester tester, Finder head) {
  final frame = tester.getRect(head);
  final words = _wordsShown(frame, within: head);
  final buttons = [
    for (final target in _within(head, find.byType(TouchTarget)).evaluate())
      if (target.renderObject case final RenderBox box when box.hasSize)
        if (_boundsOf(box) case final bounds
            when _shows(_seen(box, bounds, frame)))
          (box: box, bounds: bounds),
  ];

  bool overlaps(Rect a, Rect b) {
    final over = a.intersect(b);
    return over.width > _hair && over.height > _hair;
  }

  return [
    ...unreadable(tester, within: head),
    if (words.isEmpty) 'the head has no visible words',
    if (buttons.isEmpty) 'the head has no visible buttons',
    for (final (index, button) in buttons.indexed) ...[
      if (!frame.inflate(_hair).contains(button.bounds.topLeft) ||
          !frame.inflate(_hair).contains(button.bounds.bottomRight))
        'a button runs outside its head',
      for (final other in buttons.skip(index + 1))
        if (!_holds(button.box, other.box) &&
            !_holds(other.box, button.box) &&
            overlaps(button.bounds, other.bounds))
          'two buttons meet',
      for (final word in words)
        if (!_holds(button.box, word.paragraph) &&
            word.lines.any((line) => overlaps(line, button.bounds)))
          'a button meets ${word.text}',
    ],
  ];
}

Finder _within(Finder? head, Finder piece) =>
    head == null ? piece : find.descendant(of: head, matching: piece);

Rect _boundsOf(RenderBox box) =>
    MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);

/// A letter or a figure: a separator alone, as " · ", says nothing.
final _words = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Less than this is a pixel's rounding.
const _hair = .6;

/// Whether two lines of letters stand over each other, by more than the room
/// their type keeps over and under its letters.
bool _meet(Rect line, Rect next) {
  final over = line.intersect(next);
  return over.width > 3 && over.height > 3;
}

/// Whether [inner] stands among [outer]'s own words, as a chip does.
bool _holds(RenderObject outer, RenderObject inner) {
  for (RenderObject? above = inner; above != null; above = above.parent) {
    if (identical(above, outer)) return true;
  }
  return false;
}

typedef _Words = ({
  RenderParagraph paragraph,
  String text,
  Rect at,
  List<Rect> lines,
  Object? list,
  Object? route,
  Object? sheet,
  bool sideways,
});

/// The words the window shows, each as the app draws it.
List<_Words> _wordsShown(Rect window, {Finder? within}) => [
  for (final element in _within(within, find.byType(RichText)).evaluate())
    if (element.renderObject case final RenderParagraph paragraph
        when paragraph.attached && paragraph.hasSize)
      if (_boundsOf(paragraph) case final at
          when _shows(_seen(paragraph, at, window)) &&
              _words.hasMatch(paragraph.text.toPlainText()))
        (
          paragraph: paragraph,
          text: paragraph.text.toPlainText(),
          at: at,
          lines: _linesOf(paragraph, _seen(paragraph, at, window)),
          list: Scrollable.maybeOf(element),
          route: ModalRoute.of(element),
          sheet: element.findAncestorWidgetOfExactType<PageSheet>(),
          sideways: _scrollsSideways(element),
        ),
];

/// Where each line of [paragraph]'s letters stands, in what shows of it,
/// [seen].
List<Rect> _linesOf(RenderParagraph paragraph, Rect seen) => [
  for (final box in paragraph.getBoxesForSelection(
    TextSelection(
      baseOffset: 0,
      extentOffset: paragraph.text.toPlainText().length,
    ),
  ))
    if (MatrixUtils.transformRect(
          paragraph.getTransformTo(null),
          box.toRect(),
        ).intersect(seen)
        case final line when _shows(line))
      line,
];

bool _shows(Rect seen) => seen.width > 1 && seen.height > 1;

/// What of [at], where [box] stands, shows in [window], out of what what's
/// around it clips.
Rect _seen(RenderObject box, Rect at, Rect window) {
  var seen = at.intersect(window);
  for (
    RenderObject child = box, parent = box.parent!;
    _shows(seen);
    child = parent, parent = parent.parent!
  ) {
    // Words with no room to stand whole, or faded out, which aren't drawn.
    if (parent is RenderWholeOrNone && parent.size.isEmpty) return Rect.zero;
    if (parent is RenderOpacity && parent.opacity == 0) return Rect.zero;
    if (parent.describeApproximatePaintClip(child) case final clip?) {
      seen = seen.intersect(
        MatrixUtils.transformRect(parent.getTransformTo(null), clip),
      );
    }
    if (parent.parent == null) break;
  }
  return seen;
}

/// Whether a list around [element] scrolls sideways.
bool _scrollsSideways(Element element) {
  var found = false;
  element.visitAncestorElements((above) {
    if (above.widget case Scrollable(
      :final axisDirection,
    ) when axisDirectionToAxis(axisDirection) == Axis.horizontal) {
      found = true;
    }
    return !found;
  });
  return found;
}

/// Opens a screen by [open] and answers what [unreadable] tells of it, by the
/// phone's width: as wide as the design's drawings, and 360 px, the phone
/// turned from one to the other as the screen stands. None for one that
/// can all be read and used.
Future<Map<double, List<String>>> unreadableByWidth(
  WidgetTester tester,
  Future<void> Function(WidgetTester tester) open,
) async {
  await open(tester);
  final told = <double, List<String>>{};
  for (final phone in const [phoneDrawing, Size(360, 800)]) {
    tester.view.physicalSize = phone * tester.view.devicePixelRatio;
    await tester.pump();
    await tester.pump(motionLimit);
    await tester.pump();
    if (unreadable(tester) case final lines when lines.isNotEmpty) {
      told[phone.width] = lines;
    }
  }
  return told;
}
